import 'dart:typed_data';

/// Platform-agnostic P2P transport. Android uses NearbyTransport;
/// an iOS implementation (e.g. MultipeerConnectivity) can implement this
/// same interface without touching RoomSession or any feature code.
sealed class TransportEvent {}

class EndpointFound extends TransportEvent {
  EndpointFound(this.id, this.name);
  final String id, name;
}

class EndpointLost extends TransportEvent {
  EndpointLost(this.id);
  final String id;
}

class PeerConnected extends TransportEvent {
  PeerConnected(this.id);
  final String id;
}

class PeerDisconnected extends TransportEvent {
  PeerDisconnected(this.id);
  final String id;
}

class DataReceived extends TransportEvent {
  DataReceived(this.id, this.data);
  final String id;
  final Uint8List data;
}

abstract class Transport {
  Stream<TransportEvent> get events;
  Future<void> startHosting(String advertisedName);
  Future<void> startDiscovery(String myName);
  Future<void> stopDiscovery();
  Future<void> connect(String endpointId, String myName);
  Future<void> send(String endpointId, Uint8List data);
  Future<void> disconnect(String endpointId);
  Future<void> stopAll();
}
