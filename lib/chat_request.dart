import 'dart:io';
import 'dart:math';

String requestId() {
  final rng = Random.secure();
  return List.generate(
    16,
    (_) => rng.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
}

// Retry only socket setup. Never repeat a write or an ambiguous paid call.
Future<T> openChat<T>(
  Future<T> Function() connect,
  bool Function() active,
) async {
  if (!active()) throw StateError('Cancelled');
  try {
    return await connect();
  } on SocketException {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!active()) throw StateError('Cancelled');
    return connect();
  }
}
