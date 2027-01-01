import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/chat_turn.dart';

void main() {
  test('context restricted to reviewed account and general chat', () {
    const turn = ChatTurn('A', 'hello', 'hi');
    expect(turn.review('B'), isNull);
    expect(turn.review('A'), ['hello', 'hi']);
    expect(const ChatTurn('A', 'हिसाब', 'hi').review('A'), isNull);
    expect(const ChatTurn('A', 'hello', 'my password').review('A'), isNull);
  });
  test('IST rollover blanks stale balances', () {
    final now = DateTime.utc(2026, 1, 1, 18, 29);
    final data = {'remainingPaise': 401, 'day': '2026-01-01'};
    expect(allowance(data, now), contains('₹4.01'));
    expect(allowance(data, now.add(const Duration(minutes: 1))), isNull);
  });
}
