import 'chat_consent.dart';

class ChatTurn {
  final String scope, question, answer;
  const ChatTurn(this.scope, this.question, this.answer);

  List<String>? review(String? activeScope) {
    if (scope != activeScope) return null;
    for (final value in [question, answer]) {
      if (value.trim().isEmpty ||
          value.length > 1500 ||
          localOnlyText(value) ||
          RegExp(r'[\x00-\x1f]|://|www\.|[a-zA-Z]+:').hasMatch(value)) {
        return null;
      }
    }
    return [question, answer];
  }
}

String? allowance(dynamic value, DateTime now) {
  if (value is! Map) return null;
  final day = now
      .toUtc()
      .add(const Duration(minutes: 330))
      .toIso8601String()
      .substring(0, 10);
  final paise = value['remainingPaise'];
  if (value['day'] != day || paise is! int || paise < 0 || paise > 1000) {
    return null;
  }
  return 'आज अनुमानित शेष ₹${(paise / 100).toStringAsFixed(2)}${value['canReserve'] == false ? ' · सीमा पूरी' : ''}';
}
