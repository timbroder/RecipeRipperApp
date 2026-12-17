import 'dart:math';

import 'cooking_vocabulary.dart';

/// A piece of a transcript with its time in the audio: usually one word, with
/// any punctuation and spacing around it.
class SpokenWord {
  final String text;
  final double start;
  final double end;

  /// How sure the recognizer is, from 0 to 1.
  final double confidence;

  const SpokenWord(this.text, this.start, this.end, this.confidence);

  factory SpokenWord.fromMap(Map<dynamic, dynamic> map) => SpokenWord(
        map['text'] as String,
        (map['start'] as num).toDouble(),
        (map['end'] as num).toDouble(),
        (map['confidence'] as num).toDouble(),
      );

  /// This piece split into words, sharing its time by length. A recognizer
  /// returns a phrase it was given as a hint as one piece ("ranch seasoning").
  List<SpokenWord> get words {
    final parts = RegExp(r'\S+\s*').allMatches(text).map((m) => m[0]!).toList();
    if (parts.length < 2) return [this];
    final perChar = (end - start) / parts.fold(0, (n, p) => n + p.length);
    var at = start;
    return [
      for (final part in parts)
        SpokenWord(part, at, at += part.length * perChar, confidence),
    ];
  }
}

/// Fixes misheard cooking words in a transcript using a second recognizer's
/// transcript of the same audio.
///
/// A word changes only when the first recognizer was unsure of it and the
/// second heard a cooking word starting with the same letter at that moment:
/// "a packet of ram seasoning" becomes "ranch seasoning".
class TranscriptCorrector {
  static const _sureEnough = 0.75;

  /// The recognizers' times for the same word can be this many seconds apart.
  static const _nearby = 1.0;

  /// Returns the corrected transcript, and each change as "ram → ranch".
  static ({String text, List<String> corrections}) correct(
    List<SpokenWord> words,
    List<SpokenWord> secondPass,
  ) {
    final corrections = <String>[];
    final text = words.map((word) {
      final heard = _bareWord(word.text);
      if (heard == null ||
          word.confidence >= _sureEnough ||
          CookingVocabulary.isCookingWord(heard)) {
        return word.text;
      }
      final other = _heardAt(word, [for (final w in secondPass) ...w.words]);
      if (other == null ||
          !CookingVocabulary.isCookingWord(other) ||
          other[0].toLowerCase() != heard[0].toLowerCase() ||
          _alsoHeard(heard, word, [for (final w in secondPass) ...w.words])) {
        return word.text;
      }
      final corrected = _matchCase(other, heard);
      corrections.add('$heard → $corrected');
      return word.text.replaceFirst(heard, corrected);
    }).join();
    return (text: text.trim(), corrections: corrections);
  }

  /// Whether [words] has [heard] too, close to when [word] was said.
  static bool _alsoHeard(
          String heard, SpokenWord word, List<SpokenWord> words) =>
      words.any((w) =>
          (w.start - word.start).abs() <= _nearby &&
          _bareWord(w.text)?.toLowerCase() == heard.toLowerCase());

  /// The word in [words] that shares the most time with [word].
  static String? _heardAt(SpokenWord word, List<SpokenWord> words) {
    SpokenWord? best;
    var bestOverlap = 0.0;
    for (final w in words) {
      final overlap = min(w.end, word.end) - max(w.start, word.start);
      if (overlap > bestOverlap && _bareWord(w.text) != null) {
        best = w;
        bestOverlap = overlap;
      }
    }
    return best == null ? null : _bareWord(best.text);
  }

  /// The word without punctuation or spaces, or null if [text] isn't exactly
  /// one word.
  static String? _bareWord(String text) {
    final words = RegExp(r"[\p{L}\p{N}]+(?:['’][\p{L}]+)*", unicode: true)
        .allMatches(text);
    return words.length == 1 ? words.single.group(0) : null;
  }

  static String _matchCase(String word, String like) {
    final capitalized = like[0] != like[0].toLowerCase();
    return capitalized
        ? word[0].toUpperCase() + word.substring(1)
        : word[0].toLowerCase() + word.substring(1);
  }
}
