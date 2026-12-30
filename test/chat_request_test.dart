import 'dart:io';
import 'package:chutki_beti/chat_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one connection retry, cancellation and unique request IDs', () async {
    var calls = 0;
    Future<int> connect() async {
      calls++;
      if (calls.isOdd) throw const SocketException('offline');
      return calls;
    }

    expect(await openChat(connect, () => true), 2);
    await expectLater(openChat(connect, () => calls < 3), throwsStateError);
    expect(calls, 3);
    expect(requestId(), matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(requestId(), isNot(requestId()));
  });
}
