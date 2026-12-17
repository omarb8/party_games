import 'package:flutter_test/flutter_test.dart';
import 'package:party_games/core/network/message.dart';

void main() {
  test('NetMessage encode/decode roundtrip', () {
    final m = NetMessage.now(MsgType.gameStart, 'p1', {'game': 'bant_walad', 'letter': 'M'});
    final d = NetMessage.decode(m.encode());
    expect(d.type, MsgType.gameStart);
    expect(d.from, 'p1');
    expect(d.payload['letter'], 'M');
    expect(d.ts, m.ts);
  });

  test('wire names', () {
    expect(MsgType.gameState.wire, 'game_state');
    expect(MsgType.fromWire('vote'), MsgType.vote);
    expect(() => MsgType.fromWire('nope'), throwsFormatException);
  });
}
