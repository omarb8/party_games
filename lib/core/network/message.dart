import 'dart:convert';
import 'dart:typed_data';

/// Wire protocol: {type, from, payload, ts}.
///
/// Conventions:
/// - join   client->host: payload = Player json.
///          host->all:    payload = {members: [Player json, ...]} (roster sync).
/// - leave  payload = {id, reason?}. Host broadcasts it when a player drops.
/// - chat   client->host, host re-broadcasts to everyone (incl. sender).
/// - game_start / game_state / scores: host -> all only.
/// - answers / vote: client -> host only; host game logic reacts and
///   re-broadcasts through game_state.
enum MsgType {
  join('join'),
  leave('leave'),
  chat('chat'),
  gameStart('game_start'),
  gameState('game_state'),
  answers('answers'),
  vote('vote'),
  scores('scores');

  const MsgType(this.wire);
  final String wire;

  static MsgType fromWire(String s) => MsgType.values.firstWhere(
        (t) => t.wire == s,
        orElse: () => throw FormatException('Unknown message type: $s'),
      );

  /// Types only the host may originate.
  static const hostOnly = {gameStart, gameState, scores};
}

class NetMessage {
  const NetMessage({
    required this.type,
    required this.from,
    this.payload = const {},
    required this.ts,
  });

  factory NetMessage.now(MsgType type, String from, [Map<String, dynamic> payload = const {}]) =>
      NetMessage(type: type, from: from, payload: payload, ts: DateTime.now().millisecondsSinceEpoch);

  final MsgType type;
  final String from;
  final Map<String, dynamic> payload;
  final int ts;

  Map<String, dynamic> toJson() =>
      {'type': type.wire, 'from': from, 'payload': payload, 'ts': ts};

  factory NetMessage.fromJson(Map<String, dynamic> j) => NetMessage(
        type: MsgType.fromWire(j['type'] as String),
        from: j['from'] as String,
        payload: Map<String, dynamic>.from(j['payload'] as Map? ?? {}),
        ts: j['ts'] as int,
      );

  /// Nearby BYTES payloads are limited to ~32 KB: keep messages small.
  Uint8List encode() => Uint8List.fromList(utf8.encode(jsonEncode(toJson())));

  static NetMessage decode(Uint8List data) =>
      NetMessage.fromJson(jsonDecode(utf8.decode(data)) as Map<String, dynamic>);
}
