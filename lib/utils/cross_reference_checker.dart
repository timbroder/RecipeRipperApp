import '../models/ingredient.dart';
import '../models/direction.dart';
import 'ingredient_classifier.dart';

/// Result of cross-reference checking between ingredients and directions.
class CrossReferenceResult {
  final List<String> unusedIngredients;
  final List<String> missingIngredients;
  final List<String> warnings;
  final List<Ingredient> autoAddedIngredients;

  /// Ingredients whose name was missing the kind of meat, and their full
  /// name: "bacon" → "beef bacon". Keyed by the item as it was.
  final Map<String, String> fullNames;

  CrossReferenceResult({
    required this.unusedIngredients,
    required this.missingIngredients,
    required this.warnings,
    required this.autoAddedIngredients,
    this.fullNames = const {},
  });

  /// The ingredients with their full names, plus the ones that were missing.
  List<Ingredient> applyTo(List<Ingredient> ingredients) => [
        for (final i in ingredients)
          fullNames.containsKey(i.item)
              ? i.copyWith(item: fullNames[i.item])
              : i,
        ...autoAddedIngredients,
      ];
}

/// Checks cross-references between ingredients and directions to find
/// unused ingredients and missing ingredients mentioned in directions.
class CrossReferenceChecker {
  // Multi-word food items that should be matched as a unit
  static const _multiWordItems = {
    'olive oil',
    'vegetable oil',
    'canola oil',
    'sesame oil',
    'coconut oil',
    'soy sauce',
    'fish sauce',
    'hot sauce',
    'tomato paste',
    'tomato sauce',
    'cream cheese',
    'sour cream',
    'heavy cream',
    'whipping cream',
    'ice cream',
    'baking powder',
    'baking soda',
    'brown sugar',
    'powdered sugar',
    'confectioners sugar',
    'maple syrup',
    'corn starch',
    'cornstarch',
    'bell pepper',
    'black pepper',
    'white pepper',
    'cayenne pepper',
    'chili powder',
    'garlic powder',
    'onion powder',
    'vanilla extract',
    'almond extract',
    'lemon juice',
    'lime juice',
    'orange juice',
    'apple cider',
    'red wine',
    'white wine',
    'rice vinegar',
    'balsamic vinegar',
    'green onion',
    'spring onion',
    'peanut butter',
    'almond butter',
    'coconut milk',
    'all purpose flour',
    'bread flour',
    'whole wheat flour',
    'edamame pasta',
    'nutritional yeast',
    'green beans',
  };

  // Meats that also name the kind of another food ("beef bacon").
  static const _meats = {'beef', 'pork', 'chicken', 'turkey', 'lamb'};

  // Foods that come in different meats.
  static const _meatFoods = {
    'bacon',
    'sausage',
    'broth',
    'stock',
    'bouillon',
    'jerky',
    'meatball',
  };

  /// Normalize a word to its singular form for matching.
  static String _singularize(String word) {
    final lower = word.toLowerCase();

    // Irregular plurals
    const irregulars = {
      'leaves': 'leaf',
      'halves': 'half',
      'knives': 'knife',
      'loaves': 'loaf',
      'potatoes': 'potato',
      'tomatoes': 'tomato',
    };
    if (irregulars.containsKey(lower)) return irregulars[lower]!;

    // -ies → -y (berries → berry)
    if (lower.endsWith('ies') && lower.length > 4) {
      return '${lower.substring(0, lower.length - 3)}y';
    }

    // -es → (dishes → dish, sauces → sauce)
    if (lower.endsWith('es') && lower.length > 3) {
      final stem = lower.substring(0, lower.length - 2);
      if (lower.endsWith('shes') ||
          lower.endsWith('ches') ||
          lower.endsWith('xes') ||
          lower.endsWith('sses') ||
          lower.endsWith('zzes')) {
        return stem;
      }
      // sauces → sauce, juices → juice
      if (lower.endsWith('ces') || lower.endsWith('ges')) {
        return lower.substring(0, lower.length - 1);
      }
    }

    // -s → (carrots → carrot)
    if (lower.endsWith('s') && !lower.endsWith('ss') && lower.length > 2) {
      return lower.substring(0, lower.length - 1);
    }

    return lower;
  }

  /// Extract food words from a text string.
  static Set<String> _extractFoodWords(String text) {
    final lower = text.toLowerCase();
    final foodWords = <String>{};

    // Check multi-word items first
    for (final item in _multiWordItems) {
      if (lower.contains(item)) {
        foodWords.add(item);
      }
    }

    // Check single-word ingredient keywords
    final words = lower.split(RegExp(r'[\s,;.!?()\[\]]+'));
    for (final word in words) {
      if (word.isEmpty) continue;
      final singular = _singularize(word);
      if (IngredientClassifier.ingredientKeywords.contains(word) ||
          IngredientClassifier.ingredientKeywords.contains(singular)) {
        foodWords.add(singular);
      }
    }

    return foodWords;
  }

  /// Extract the food word from an ingredient's item name.
  static Set<String> _ingredientFoodWords(Ingredient ingredient) {
    final words = <String>{};
    final lower = ingredient.item.toLowerCase();

    // Check multi-word matches first
    for (final item in _multiWordItems) {
      if (lower.contains(item)) {
        words.add(item);
      }
    }

    // Check each word
    final parts = lower.split(RegExp(r'[\s,;.!?()\[\]]+'));
    for (final part in parts) {
      if (part.isEmpty) continue;
      final singular = _singularize(part);
      if (IngredientClassifier.ingredientKeywords.contains(part) ||
          IngredientClassifier.ingredientKeywords.contains(singular)) {
        words.add(singular);
      }
    }

    // If no recognized food words, use the whole item name (singularized)
    if (words.isEmpty && ingredient.item.isNotEmpty) {
      words.add(_singularize(ingredient.item.toLowerCase().trim()));
    }

    return words;
  }

  /// Check cross-references between ingredients and directions.
  ///
  /// Optionally accepts:
  /// - [title] to extract food words from the recipe title
  /// - [sourceText] raw transcript/description text to find food words
  ///   the LLM may have mentioned but not included in directions
  static CrossReferenceResult check({
    required List<Ingredient> ingredients,
    required List<Direction> directions,
    String? title,
    String? sourceText,
  }) {
    if (ingredients.isEmpty || directions.isEmpty) {
      return CrossReferenceResult(
        unusedIngredients: [],
        missingIngredients: [],
        warnings: [],
        autoAddedIngredients: [],
      );
    }

    final warnings = <String>[];
    final unusedIngredients = <String>[];
    final missingIngredients = <String>[];
    final autoAddedIngredients = <Ingredient>[];
    final fullNames = <String, String>{};

    // Combine all direction text
    final directionsText = directions.map((d) => d.text).join(' ');
    final allFoodWords = _extractFoodWords(directionsText);

    // Also extract food words from the title
    if (title != null && title.isNotEmpty) {
      allFoodWords.addAll(_extractFoodWords(title));
    }

    // Also extract food words from raw source text (transcript/description)
    // This catches ingredients the LLM mentioned but didn't put in directions
    if (sourceText != null && sourceText.isNotEmpty) {
      allFoodWords.addAll(_extractFoodWords(sourceText));
    }

    // Build a set of all ingredient food words
    final allIngredientFoodWords = <String>{};
    final ingredientWordMap = <String, Set<String>>{};

    for (final ingredient in ingredients) {
      final words = _ingredientFoodWords(ingredient);
      ingredientWordMap[ingredient.item] = words;
      allIngredientFoodWords.addAll(words);
    }

    // Find unused ingredients (in ingredient list but not in directions)
    for (final ingredient in ingredients) {
      final words = ingredientWordMap[ingredient.item] ?? {};
      final isUsed = words.any((w) => allFoodWords.contains(w)) ||
          _textMentionsItem(directionsText, ingredient.item);
      if (!isUsed) {
        unusedIngredients.add(ingredient.item);
        warnings.add('Unused ingredient: ${ingredient.item}');
      }
    }

    // Build full ingredient text for substring matching
    final allIngredientText =
        ingredients.map((i) => i.item.toLowerCase()).join(' | ');

    // Find missing ingredients (mentioned in text but not in ingredients)
    for (final word in allFoodWords) {
      // Skip if any ingredient already covers this word
      if (allIngredientFoodWords.contains(word)) continue;

      // Skip if this word appears in any existing ingredient's item text
      if (_wordAppearsInIngredientText(word, allIngredientText)) continue;

      // Skip multi-word items if all their component words are covered
      if (word.contains(' ')) {
        final parts = word.split(' ');
        if (parts
            .every((p) => allIngredientFoodWords.contains(_singularize(p)))) {
          continue;
        }
        // Also skip if any keyword component appears in ingredient text
        // (e.g., "lemon juice" when ingredient is "Juice of 1 lemon")
        final keywordParts = parts.where(
          (p) =>
              IngredientClassifier.ingredientKeywords.contains(p) ||
              IngredientClassifier.ingredientKeywords.contains(_singularize(p)),
        );
        if (keywordParts.isNotEmpty &&
            keywordParts.any(
              (p) => _wordAppearsInIngredientText(
                  _singularize(p), allIngredientText),
            )) {
          continue;
        }
      }

      // "beef" in "beef bacon" isn't a missing ingredient; it's the kind of
      // bacon.
      final named = _nameMeatKind(
        word,
        text: [directionsText, if (sourceText != null) sourceText].join(' '),
        title: title,
        ingredients: ingredients,
      );
      if (named != null) {
        if (named.fullName != named.item) {
          fullNames.putIfAbsent(named.item, () => named.fullName);
        }
        continue;
      }

      missingIngredients.add(word);
      warnings.add('Missing ingredient: $word');

      // Auto-add as ingredient without quantity/unit
      autoAddedIngredients.add(
        Ingredient(
          item: word,
          order: ingredients.length + autoAddedIngredients.length,
        ),
      );
    }

    // Deduplicate: remove single-word items that are part of an auto-added
    // multi-word item (e.g., remove "pasta" if "edamame pasta" was added)
    final multiWordAdded =
        autoAddedIngredients.where((i) => i.item.contains(' ')).toList();
    if (multiWordAdded.isNotEmpty) {
      autoAddedIngredients.removeWhere((ingredient) {
        if (ingredient.item.contains(' ')) return false; // keep multi-word
        return multiWordAdded
            .any((mw) => mw.item.split(' ').contains(ingredient.item));
      });
      missingIngredients.removeWhere((word) {
        if (word.contains(' ')) return false;
        return multiWordAdded.any((mw) => mw.item.split(' ').contains(word));
      });
    }

    return CrossReferenceResult(
      unusedIngredients: unusedIngredients,
      missingIngredients: missingIngredients,
      warnings: warnings,
      autoAddedIngredients: autoAddedIngredients,
      fullNames: fullNames,
    );
  }

  /// If [meat] mostly appears in [text] right before one of the ingredients
  /// ("beef bacon"), returns that ingredient's item and its full name. An
  /// ingredient that already names its meat ("turkey bacon") keeps its name.
  static ({String item, String fullName})? _nameMeatKind(
    String meat, {
    required String text,
    required String? title,
    required List<Ingredient> ingredients,
  }) {
    if (!_meats.contains(meat)) return null;

    // A dish name lists its foods: in "Chicken Bacon Fried Rice", the chicken
    // isn't a kind of bacon.
    var lower = text.toLowerCase();
    if (title != null && title.isNotEmpty) {
      lower = lower.replaceAll(title.toLowerCase(), ' ');
    }

    final mentions = RegExp('\\b$meat\\b').allMatches(lower).length;
    for (final ingredient in ingredients) {
      final words = ingredient.item.toLowerCase().split(RegExp(r'\s+'));
      for (final food in words) {
        if (!_meatFoods.contains(_singularize(food))) continue;
        final together = RegExp(
          '\\b$meat\\s+${RegExp.escape(_singularize(food))}',
        ).allMatches(lower).length;
        if (together * 2 <= mentions) continue;

        final at = ingredient.item.toLowerCase().indexOf(food);
        return (
          item: ingredient.item,
          fullName: words.any(_meats.contains)
              ? ingredient.item
              : ingredient.item.replaceRange(at, at, '$meat '),
        );
      }
    }
    return null;
  }

  /// Check if a food word (or its component words) appears in any existing
  /// ingredient's item text. Catches cases like "lemon" appearing in
  /// "Juice of 1 lemon".
  static bool _wordAppearsInIngredientText(
    String word,
    String allIngredientText,
  ) {
    // For single words, check direct or singular match
    if (!word.contains(' ')) {
      if (allIngredientText.contains(word)) return true;
      final singular = _singularize(word);
      if (allIngredientText.contains(singular)) return true;
      return false;
    }

    // For multi-word items, check if the whole phrase appears
    if (allIngredientText.contains(word)) return true;
    return false;
  }

  /// Check if directions text mentions an ingredient item directly.
  static bool _textMentionsItem(String text, String item) {
    final lower = text.toLowerCase();
    final itemLower = item.toLowerCase().trim();

    // Direct mention
    if (lower.contains(itemLower)) return true;

    // Singular form
    final singular = _singularize(itemLower);
    if (lower.contains(singular)) return true;

    return false;
  }
}
