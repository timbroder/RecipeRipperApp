import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_ripper/utils/transcript_corrector.dart';

void main() {
  group('TranscriptCorrector', () {
    // Words, times and confidences an iPhone reported for the harness's test
    // Short.
    test('fixes unsure words that the second pass heard as cooking words', () {
      final result = TranscriptCorrector.correct(const [
        SpokenWord(' packet', 10.0, 10.1, 1.0),
        SpokenWord(' of', 10.1, 10.3, 1.0),
        SpokenWord(' ram', 10.3, 10.4, 0.70),
        SpokenWord(' seasoning,', 10.4, 10.9, 0.93),
        SpokenWord(' 5', 47.8, 48.1, 0.81),
        SpokenWord(' bulls,', 48.1, 48.5, 0.66),
        SpokenWord(' chicken', 48.5, 48.9, 0.74),
      ], const [
        SpokenWord('packet ', 9.9, 10.1, 0.59),
        SpokenWord('of ', 10.1, 10.2, 0.76),
        SpokenWord('ranch ', 10.2, 10.4, 0.48),
        SpokenWord('seasoning ', 10.4, 11.0, 0.75),
        SpokenWord('five ', 48.0, 48.2, 0.85),
        SpokenWord('bowls ', 48.2, 48.8, 0.55),
        SpokenWord('chicken ', 48.8, 49.1, 0.82),
      ]);

      expect(result.text, 'packet of ranch seasoning, 5 bowls, chicken');
      expect(result.corrections, ['ram → ranch', 'bulls → bowls']);
    });

    // Times an iPhone reported: the hinted phrase came back as one piece.
    test('matches a word inside a phrase the second pass returned whole', () {
      final result = TranscriptCorrector.correct(const [
        SpokenWord(' of', 10.14, 10.26, 1.0),
        SpokenWord(' ram', 10.26, 10.44, 0.70),
        SpokenWord(' seasoning,', 10.44, 10.92, 0.94),
      ], const [
        SpokenWord('of ', 10.14, 10.23, 0.77),
        SpokenWord('ranch seasoning ', 10.23, 10.86, 0.57),
      ]);
      expect(result.text, 'of ranch seasoning,');
      expect(result.corrections, ['ram → ranch']);
    });

    test('splits a piece into words that share its time by length', () {
      final words = const SpokenWord('ranch seasoning ', 10, 11.6, 0.5).words;
      expect(words.map((w) => w.text), ['ranch ', 'seasoning ']);
      expect(words.first.end, closeTo(10.6, 0.001));
      expect(words.last.start, closeTo(10.6, 0.001));
      expect(words.last.end, closeTo(11.6, 0.001));
    });

    test('keeps a word the first recognizer is sure of', () {
      final result = TranscriptCorrector.correct(
        const [SpokenWord('ram', 1, 2, 0.95)],
        const [SpokenWord('ranch', 1, 2, 0.9)],
      );
      expect(result.text, 'ram');
      expect(result.corrections, isEmpty);
    });

    test('keeps an unsure word when the second pass heard no cooking word', () {
      // The second pass heard "grab a boat" where the first was right.
      final result = TranscriptCorrector.correct(
        const [SpokenWord('bout', 1, 2, 0.4)],
        const [SpokenWord('boat', 1, 2, 0.5)],
      );
      expect(result.text, 'bout');
    });

    test('keeps an unsure word that is already a cooking word', () {
      final result = TranscriptCorrector.correct(
        const [SpokenWord(' jalapeno,', 1, 2, 0.6)],
        const [SpokenWord('habanero', 1, 2, 0.6)],
      );
      expect(result.text, 'jalapeno,');
    });

    test('keeps a word both recognizers heard, at slightly different times',
        () {
      final result = TranscriptCorrector.correct(const [
        SpokenWord(' bits', 48.5, 48.9, 0.6),
      ], const [
        SpokenWord('bowls ', 48.2, 48.8, 0.6),
        SpokenWord('bits ', 48.8, 49.1, 0.8),
      ]);
      expect(result.text, 'bits');
    });

    test("doesn't swap in a word that starts with another letter", () {
      final result = TranscriptCorrector.correct(
        const [SpokenWord('checking', 1, 2, 0.5)],
        const [SpokenWord('bowls', 1, 2, 0.9)],
      );
      expect(result.text, 'checking');
    });

    test('only uses what the second pass heard at the same moment', () {
      final result = TranscriptCorrector.correct(
        const [SpokenWord('ram', 1, 2, 0.5)],
        const [SpokenWord('ranch', 5, 6, 0.9)],
      );
      expect(result.text, 'ram');
    });

    test("keeps the first word's capital letter and punctuation", () {
      final result = TranscriptCorrector.correct(
        const [SpokenWord('Ram,', 1, 2, 0.5)],
        const [SpokenWord('ranch ', 1, 2, 0.9)],
      );
      expect(result.text, 'Ranch,');
    });

    test('returns the transcript as is without a second pass', () {
      final result = TranscriptCorrector.correct(
        const [SpokenWord('Take', 0, 1, 0.5), SpokenWord(' ram.', 1, 2, 0.5)],
        const [],
      );
      expect(result.text, 'Take ram.');
    });
  });
}
