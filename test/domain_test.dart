import 'package:chutki_beti/domain.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('manual actions exclude all send and call routes', () {
    for (final key in [
      'dial',
      'sms',
      'whatsapp',
      'email',
      'research',
      'unknown',
    ]) {
      expect(manualTools.contains(key), false);
    }
    for (final text in [
      'maps Phone Pe',
      'ＵＰＩ',
      'गूगल पे',
      'ଟଙ୍କା ପଠା',
      'ডাক টাকা পাঠাও',
      'பணம் அனுப்பு',
      'డబ్బు పంపు',
      'music U.P.I',
      'paytm://test',
      'बैंक खोलो',
      'maps google pay',
      'maps https://example.org',
    ]) {
      expect(blockedRequest(text), isTrue);
    }
    expect(blockedRequest('maps Delhi'), isFalse);
  });
  test('draft punctuation and localized commands', () {
    expect(parse("navigate Delhi", "Mira"), ("navigate", "Delhi"));
    expect(parse("research Spotify", "Mira"), ("research", "Spotify"));
    expect(parse('Chutki, SMS Hello!', 'Mira'), ('sms', 'Hello!'));
    for (final s in [
      'मैप खोलो',
      'মানচিত্র খোলো',
      'ମାନଚିତ୍ର ଖୋଲ',
      'మ్యాప్స్ తెరువు',
      'வரைபடம் திற',
    ]) {
      expect(parse(s, 'Mira'), ('maps', ''));
    }
  });
  test("offline drafts", () {
    expect(
      ledgerDraft(
        normalize(
          "Chutki, today I gave Ramesh 500 rupees. Remember it.",
          "Chutki Beti",
        ),
      )?["Amount"],
      "500",
    );
    expect(ledgerDraft("आज मैंने रमेश को 500 रुपये दिए")?["type"], "Given");
    expect(ledgerDraft("pay 500"), isNull);
  });
  test('stop takes precedence', () {
    for (final s in [
      'Chutki, sleep!',
      'रुको',
      'থামো',
      'ରୁହ',
      'ఆపు',
      'நிறுத்து',
    ]) {
      expect(isStop(normalize(s, 'Mira')), true);
    }
  });
  test('no arbitrary app dispatch', () {
    for (final s in [
      'open bank',
      'upi://pay',
      'open com.example',
      'pay 500',
      'open camera',
    ]) {
      expect(parse(s, 'Chutki'), isNull);
    }
    expect(parse('Chutki, maps Delhi', 'Chutki'), ('maps', 'Delhi'));
  });
  test('INR and tax rounding', () {
    expect(money(Bill(3, paise('19.99'), 1800).total), '70.76');
    expect(Bill(1, 1, 5000).tax, 1);
    expect(() => paise('1.001'), throwsFormatException);
    expect(() => paise('-10'), throwsFormatException);
    expect(validGstin('27AAPFU0939F1ZV'), true);
    expect(validGstin('27AAPFU0939F1ZW'), false);
  });
}
