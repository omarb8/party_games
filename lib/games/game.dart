import 'package:flutter/widgets.dart';

import '../core/models/player.dart';
import '../core/network/message.dart';
import '../core/network/room_session.dart';

/// Everything a game needs from the room; games never touch the transport.
class GameContext {
  GameContext(this.session, this.settings);
  final RoomSession session;
  final Map<String, dynamic> settings; // chosen by host in buildSettings()

  bool get isHost => session.isHost;
  Player get me => session.me;
  List<Player> get players => session.members;

  /// Host only: broadcast a message to everyone (and deliver locally).
  void broadcast(MsgType t, Map<String, dynamic> payload) =>
      session.broadcast(NetMessage.now(t, me.id, payload));

  /// Anyone: send to the host (host handles it locally).
  void send(MsgType t, Map<String, dynamic> payload) => session.send(t, payload);
}

abstract class Game {
  String get id;
  String get title; // Arabic title (move to l10n later)
  int get minPlayers;
  int get maxPlayers;

  /// Host-side settings UI. Writes into [settings].
  Widget buildSettings(BuildContext context, Map<String, dynamic> settings);

  /// The in-game screen (every device).
  Widget buildScreen(BuildContext context, GameContext ctx);

  /// Called for every game-related message (answers, vote, game_state, leave...).
  /// Host-side logic runs only when ctx.isHost.
  void onMessage(GameContext ctx, NetMessage msg);

  /// Pure function: final game state -> points per playerId for this round.
  Map<String, int> computeScores(Map<String, dynamic> finalState);
}
