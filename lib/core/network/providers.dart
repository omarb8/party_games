import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/player.dart';
import 'nearby_transport.dart';
import 'room_session.dart';
import 'transport.dart';

/// Overridden in main() after the profile is loaded from SQLite.
final localPlayerProvider = Provider<Player>(
  (_) => throw UnimplementedError('Override localPlayerProvider in ProviderScope'),
);

final transportProvider = Provider<Transport>((_) => NearbyTransport());

final sessionProvider = Provider<RoomSession>((ref) {
  final s = RoomSession(ref.watch(transportProvider), ref.watch(localPlayerProvider));
  ref.onDispose(s.dispose);
  return s;
});

final rosterProvider = StreamProvider<List<Player>>((ref) async* {
  final s = ref.watch(sessionProvider);
  yield s.members;
  yield* s.roster;
});

final discoveredRoomsProvider = StreamProvider<List<DiscoveredRoom>>((ref) async* {
  final s = ref.watch(sessionProvider);
  yield s.rooms;
  yield* s.roomsStream;
});
