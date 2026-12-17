import 'dart:async';
import 'dart:typed_data';

import 'package:nearby_connections/nearby_connections.dart';

import 'transport.dart';

class NearbyTransport implements Transport {
  static const _serviceId = 'com.example.party_games';
  static const _strategy = Strategy.P2P_STAR;

  final _nearby = Nearby();
  final _ctrl = StreamController<TransportEvent>.broadcast();

  @override
  Stream<TransportEvent> get events => _ctrl.stream;

  // Auto-accept: access control is done by the room code at discovery time
  // and by the host's player limit at join time.
  void _accept(String id) {
    _nearby.acceptConnection(
      id,
      onPayLoadRecieved: (endpointId, payload) {
        if (payload.type == PayloadType.BYTES && payload.bytes != null) {
          _ctrl.add(DataReceived(endpointId, payload.bytes!));
        }
      },
      onPayloadTransferUpdate: (_, __) {},
    );
  }

  void _onResult(String id, Status status) {
    if (status == Status.CONNECTED) _ctrl.add(PeerConnected(id));
  }

  @override
  Future<void> startHosting(String advertisedName) async {
    await _nearby.startAdvertising(
      advertisedName,
      _strategy,
      onConnectionInitiated: (id, info) => _accept(id),
      onConnectionResult: _onResult,
      onDisconnected: (id) => _ctrl.add(PeerDisconnected(id)),
      serviceId: _serviceId,
    );
  }

  @override
  Future<void> startDiscovery(String myName) async {
    await _nearby.startDiscovery(
      myName,
      _strategy,
      onEndpointFound: (id, name, serviceId) => _ctrl.add(EndpointFound(id, name)),
      onEndpointLost: (id) {
        if (id != null) _ctrl.add(EndpointLost(id));
      },
      serviceId: _serviceId,
    );
  }

  @override
  Future<void> stopDiscovery() => _nearby.stopDiscovery();

  @override
  Future<void> connect(String endpointId, String myName) async {
    await _nearby.requestConnection(
      myName,
      endpointId,
      onConnectionInitiated: (id, info) => _accept(id),
      onConnectionResult: _onResult,
      onDisconnected: (id) => _ctrl.add(PeerDisconnected(id)),
    );
  }

  @override
  Future<void> send(String endpointId, Uint8List data) =>
      _nearby.sendBytesPayload(endpointId, data);

  @override
  Future<void> disconnect(String endpointId) async =>
      _nearby.disconnectFromEndpoint(endpointId);

  @override
  Future<void> stopAll() async {
    await _nearby.stopAdvertising();
    await _nearby.stopDiscovery();
    await _nearby.stopAllEndpoints();
  }
}
