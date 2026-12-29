import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/voice.dart';

void main() {
  test('foreground wake word requires a boundary', () {
    expect(wakeCommand('चुटकी बेटी, रुक जाओ', 'Chutki Beti'), 'रुक जाओ');
    expect(wakeCommand('Hey Chutki Beti, time', 'Mira'), 'time');
    expect(wakeCommand('मेरी प्यारी चुटकी जाग जाओ', 'Mira'), 'जाग जाओ');
    expect(wakeCommand('Chutki Beti', 'Chutki'), '');
    expect(wakeCommand('Mira open Maps', 'Mira'), 'open Maps');
    expect(wakeCommand('Chutkiness', 'Mira'), isNull);
    expect(wakeCommand('call Chutki', 'Mira'), isNull);
    expect(wakeCommand('Chutki', 'Mira'), '');
    expect(wakeCommand('हे चुटकी सुनो', 'Mira'), 'सुनो');
  });
  test('synthetic vectors reject duplicates, unrelated and empty inputs', () {
    final a = {
      'model': speakerVersion,
      'digest': 'one',
      'vector': List.filled(256, 1.0),
    };
    expect(voiceMatches([a], a), isFalse);
    expect(
      voiceMatches([a], {...a, 'digest': 'other', 'model': 'untrusted'}),
      isFalse,
    );
    expect(voiceMatches([a], {...a, 'digest': 'two'}), isTrue);
    for (final v in [
      <double>[],
      List.filled(256, -1.0),
      List.filled(256, 0.0),
    ]) {
      expect(
        voiceMatches(
          [a],
          {'model': speakerVersion, 'digest': 'two', 'vector': v},
        ),
        isFalse,
      );
    }
  });
}
