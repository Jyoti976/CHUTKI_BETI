import 'package:flutter_test/flutter_test.dart';
import 'package:chutki_beti/voice.dart';

void main() {
  Map<String, dynamic> sample(String id) => {
    'model': speakerVersion,
    'digest': id,
    'vector': List.filled(256, 1.0),
  };
  final set = [sample('a'), sample('b'), sample('c')];
  test('all three distinct current samples required per command', () {
    expect(commandMatches(set, sample('d')), isTrue);
    expect(commandMatches(set.take(2).toList(), sample('d')), isFalse);
    expect(
      commandMatches([set.first, set.first, set.last], sample('d')),
      isFalse,
    );
    expect(commandMatches(set, sample('a')), isFalse);
    expect(
      commandMatches(set, {...sample('d'), 'audio': 'not allowed'}),
      isFalse,
    );
  });
  test('transcript cannot replace a matching speaker', () {
    for (final other in [
      List.filled(256, 0.0),
      List.filled(256, -1.0),
      List.filled(256, double.nan),
      [1.0],
    ]) {
      expect(
        commandMatches(set, {
          ...sample('d'),
          'vector': other,
          'transcript': 'मेरी आवाज़ पहचानो',
        }),
        isFalse,
      );
    }
    expect(commandMatches(set, {...sample('d'), 'model': 'old'}), isFalse);
    expect(commandMatches(set, {}), isFalse);
  });
}
