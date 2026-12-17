import 'dart:async';
import 'dart:math';

import '../models/player.dart';
import 'message.dart';
import 'transport.dart';

class DiscoveredRoom {
  const DiscoveredRoom(this.endpointId, this.code, this.hostName);
  final String endpointId, code, hostName;
}

/// One class for both roles. The host is the source of truth:
/// every message goes through the host, which validates and relays it.
///
/// App code only listens to [messages], [roster], [closed] and calls
/// [send] (anyone) / [broadcast] (host only).
class RoomSession {
  RoomSession(this._t, this.me) {
    _sub = _t.events.listen(_onEvent);
  }

  static const maxPlayers = 8;

  final Transport _t;
  final Player me;
  late final StreamSubscription<TransportEvent> _sub;

  bool _isHost = false;
  String? code;
  String? _hostEndpoint;

  final _members = <String, Player>{}; // playerId -> Player
  final _endpointToPlayer = <String, String>{}; // host only
  final _rooms = <String, DiscoveredRoom>{};

  final _incoming = StreamController<NetMessage>.broadcast();
  final _rosterCtrl = StreamController<List<Player>>.broadcast();
  final _roomsCtrl = StreamController<List<DiscoveredRoom>>.broadcast();
  final _closedCtrl = StreamController<String>.broadcast();

  bool get isHost => _isHost;
  List<Player> get members => _members.values.toList(growable: false);
  List<DiscoveredRoom> get rooms => _rooms.values.toList(growable: false);

  /// Messages for the app layer. On the host this includes messages from
  /// clients and its own; on a client, everything the host relays.
  Stream<NetMessage> get messages => _incoming.stream;
  Stream<List<Player>> get roster => _rosterCtrl.stream;
  Stream<List<DiscoveredRoom>> get roomsStream => _roomsCtrl.stream;

  /// Emits a reason ('host_lost', 'full', 'host_closed') when the room ends for us.
  Stream<String> get closed => _closedCtrl.stream;

  // ---------------------------------------------------------------- host

  Future<String> createRoom() async {
    _isHost = true;
    code = Random.secure().nextInt(10000).toString().padLeft(4, '0');
    _members[me.id] = me;
    _emitRoster();
    await _t.startHosting('$code|${me.name}');
    return code!;
  }

  /// Host only: send to every client and deliver locally.
  void broadcast(NetMessage m) {
    assert(_isHost);
    for (final ep in _endpointToPlayer.keys) {
      _sendRaw(ep, m);
    }
    _incoming.add(m);
  }

  // -------------------------------------------------------------- client

  Future<void> startSearching() async {
    _rooms.clear();
    await _t.startDiscovery(me.name);
  }

  Future<void> stopSearching() => _t.stopDiscovery();

  Future<void> joinRoom(DiscoveredRoom r) async {
    await _t.stopDiscovery();
    code = r.code;
    _hostEndpoint = r.endpointId;
    await _t.connect(r.endpointId, me.name);
  }

  /// Throws TimeoutException if no room with [roomCode] is found.
  Future<void> joinByCode(String roomCode,
      {Duration timeout = const Duration(seconds: 20)}) async {
    await startSearching();
    DiscoveredRoom? match() {
      for (final r in _rooms.values) {
        if (r.code == roomCode) return r;
      }
      return null;
    }

    final room = match() ??
        await _roomsCtrl.stream.map((_) => match()).firstWhere((r) => r != null).timeout(timeout)
            as DiscoveredRoom;
    await joinRoom(room);
  }

  // ---------------------------------------------------------------- both

  /// Send a message as this player. Clients -> host; host handles it locally.
  void send(MsgType type, [Map<String, dynamic> payload = const {}]) {
    final m = NetMessage.now(type, me.id, payload);
    if (_isHost) {
      _hostHandle(m);
    } else if (_hostEndpoint != null) {
      _sendRaw(_hostEndpoint!, m);
    }
  }

  Future<void> leave() async {
    if (_isHost) {
      broadcast(NetMessage.now(MsgType.leave, me.id, {'id': me.id, 'reason': 'host_closed'}));
    } else if (_hostEndpoint != null) {
      _sendRaw(_hostEndpoint!, NetMessage.now(MsgType.leave, me.id, {'id': me.id}));
    }
    await Future<void>.delayed(const Duration(milliseconds: 150)); // let it flush
    await _t.stopAll();
    _reset();
  }

  Future<void> dispose() async {
    await _sub.cancel();
    await _t.stopAll();
    for (final c in [_incoming, _rosterCtrl, _roomsCtrl, _closedCtrl]) {
      await c.close();
    }
  }

  // ------------------------------------------------------------ internals

  void _reset() {
    _isHost = false;
    code = null;
    _hostEndpoint = null;
    _members.clear();
    _endpointToPlayer.clear();
    _rooms.clear();
    _emitRoster();
  }

  void _sendRaw(String endpoint, NetMessage m) {
    _t.send(endpoint, m.encode());
  }

  void _emitRoster() => _rosterCtrl.add(members);

  void _onEvent(TransportEvent e) {
    switch (e) {
      case EndpointFound(:final id, :final name):
        final i = name.indexOf('|');
        if (i == 4) {
          _rooms[id] = DiscoveredRoom(id, name.substring(0, 4), name.substring(5));
          _roomsCtrl.add(rooms);
        }
      case EndpointLost(:final id):
        if (_rooms.remove(id) != null) _roomsCtrl.add(rooms);
      case PeerConnected(:final id):
        if (!_isHost) {
          _hostEndpoint = id;
          _sendRaw(id, NetMessage.now(MsgType.join, me.id, me.toJson()));
        }
      case PeerDisconnected(:final id):
        if (_isHost) {
          _dropEndpoint(id);
        } else if (id == _hostEndpoint) {
          _closedCtrl.add('host_lost');
          _reset();
        }
      case DataReceived(:final id, :final data):
        NetMessage m;
        try {
          m = NetMessage.decode(data);
        } catch (_) {
          return; // ignore malformed
        }
        _isHost ? _hostReceive(id, m) : _clientReceive(m);
    }
  }

  // Host: message from a remote endpoint.
  void _hostReceive(String endpoint, NetMessage m) {
    if (m.type == MsgType.join) {
      final p = Player.fromJson(m.payload);
      if (_members.length >= maxPlayers && !_members.containsKey(p.id)) {
        _sendRaw(endpoint, NetMessage.now(MsgType.leave, me.id, {'id': p.id, 'reason': 'full'}));
        Future<void>.delayed(const Duration(milliseconds: 200), () => _t.disconnect(endpoint));
        return;
      }
      _members[p.id] = p;
      _endpointToPlayer[endpoint] = p.id;
      _broadcastRoster();
      return;
    }
    final pid = _endpointToPlayer[endpoint];
    if (pid == null || pid != m.from) return; // unknown or spoofed sender
    if (m.type == MsgType.leave) {
      _dropEndpoint(endpoint);
      return;
    }
    if (MsgType.hostOnly.contains(m.type)) return; // clients may not send these
    _hostHandle(m);
  }

  // Host: a validated message (from a client or from the host itself).
  void _hostHandle(NetMessage m) {
    if (m.type == MsgType.chat) {
      broadcast(m); // relay to all, deliver locally
    } else {
      _incoming.add(m); // game logic on the host decides what to broadcast
    }
  }

  void _broadcastRoster() {
    final m = NetMessage.now(MsgType.join, me.id, {
      'members': members.map((p) => p.toJson()).toList(),
    });
    for (final ep in _endpointToPlayer.keys) {
      _sendRaw(ep, m);
    }
    _emitRoster();
  }

  void _dropEndpoint(String endpoint) {
    final pid = _endpointToPlayer.remove(endpoint);
    if (pid == null) return;
    _members.remove(pid);
    // Game logic sees this and ignores the player in votes.
    broadcast(NetMessage.now(MsgType.leave, me.id, {'id': pid}));
    _broadcastRoster();
  }

  // Client: message relayed by host.
  void _clientReceive(NetMessage m) {
    switch (m.type) {
      case MsgType.join:
        final list = (m.payload['members'] as List? ?? []);
        _members
          ..clear()
          ..addEntries(list.map((j) {
            final p = Player.fromJson(Map<String, dynamic>.from(j as Map));
            return MapEntry(p.id, p);
          }));
        _emitRoster();
      case MsgType.leave:
        final id = m.payload['id'] as String?;
        if (id == me.id) {
          _closedCtrl.add(m.payload['reason'] as String? ?? 'removed');
          _reset();
          return;
        }
        if (id == m.from) {
          // host itself left
          _closedCtrl.add('host_closed');
          _reset();
          return;
        }
        _members.remove(id);
        _emitRoster();
        _incoming.add(m);
      default:
        _incoming.add(m);
    }
  }
}
