import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_ripper/utils/cooking_vocabulary.dart';

void main() {
  // The limits Apple documents for contextual strings.
  test('speech hints stay within what Apple accepts', () {
    const hints = CookingVocabulary.speechHints;
    expect(hints.length, lessThanOrEqualTo(100));
    expect(hints.toSet().length, hints.length, reason: 'no duplicates');
    for (final hint in hints) {
      expect(hint.split(' ').length, lessThanOrEqualTo(2), reason: hint);
    }
  });

  test('isCookingWord ignores case, accents and plurals', () {
    for (final word in ['ranch', 'Ranch', 'jalapeno', 'jalapeños', 'bowls']) {
      expect(CookingVocabulary.isCookingWord(word), isTrue, reason: word);
    }
  });

  test('isCookingWord leaves out everyday words that are in hints', () {
    for (final word in ['ram', 'boat', 'five', 'light', 'hot', 'a']) {
      expect(CookingVocabulary.isCookingWord(word), isFalse, reason: word);
    }
  });
}
