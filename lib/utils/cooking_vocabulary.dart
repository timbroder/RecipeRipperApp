/// Cooking words for speech recognition.
class CookingVocabulary {
  /// Phrases to listen for in a cooking video.
  ///
  /// Foods and seasonings that are easy to mishear: names that also sound like
  /// something else ("ranch" came out as "Ramm") and words from other
  /// languages. Everyday words the recognizer already knows don't need to be
  /// here. Apple asks for at most 100 phrases of one or two words.
  static const List<String> speechHints = [
    // Seasonings and spices
    'ranch',
    'ranch seasoning',
    'buffalo ranch',
    'buffalo seasoning',
    'taco seasoning',
    'Cajun seasoning',
    'Old Bay',
    'smoked paprika',
    'garlic powder',
    'onion powder',
    'chili powder',
    'chili flakes',
    'cayenne',
    'cumin',
    'coriander',
    'turmeric',
    'cardamom',
    'garam masala',
    'curry powder',
    'five spice',
    "za'atar",
    'sumac',
    'MSG',
    'bouillon',
    'bay leaf',
    'thyme',
    'oregano',
    'dill',
    'kosher salt',
    // Peppers, produce and herbs
    'jalapeño',
    'habanero',
    'serrano',
    'poblano',
    'chipotle',
    'cilantro',
    'scallions',
    'green onion',
    'shallot',
    'leek',
    'bok choy',
    'arugula',
    'edamame',
    'daikon',
    'lemongrass',
    // Sauces and condiments
    'hot honey',
    'sriracha',
    'gochujang',
    'gochugaru',
    'sambal',
    'harissa',
    'hoisin',
    'oyster sauce',
    'fish sauce',
    'soy sauce',
    'tamari',
    'mirin',
    'miso',
    'ponzu',
    'teriyaki',
    'tahini',
    'pesto',
    'chimichurri',
    'aioli',
    'light mayo',
    'Dijon',
    'Worcestershire',
    'rice vinegar',
    'balsamic',
    'marinara',
    // Dairy
    'Greek yogurt',
    'cottage cheese',
    'mozzarella',
    'parmesan',
    'Pecorino',
    'feta',
    'ricotta',
    'mascarpone',
    'gruyère',
    'queso fresco',
    'ghee',
    // Proteins
    'beef bacon',
    'turkey bacon',
    'egg whites',
    'prosciutto',
    'pancetta',
    'chorizo',
    'tofu',
    'tempeh',
    'seitan',
    // Grains, beans and the rest
    'orzo',
    'gnocchi',
    'quinoa',
    'couscous',
    'panko',
    'chickpeas',
    'naan',
    'chia seeds',
    'cornstarch',
    'xanthan gum',
  ];

  /// Kitchen words that get misheard too ("five bulls" for "five bowls").
  static const _kitchenWords = {
    'bowl',
    'pan',
    'pot',
    'skillet',
    'oven',
    'whisk',
    'simmer',
    'saute',
    'teaspoon',
    'tablespoon',
  };

  // Hint words that mean little on their own ("five spice", "Old Bay").
  static const _notOnTheirOwn = {'five', 'old', 'bay', 'hot', 'light', 'green'};

  static final Set<String> _words = {
    ..._kitchenWords,
    for (final hint in speechHints)
      for (final word in hint.split(' ')) _normalize(word),
  }.difference(_notOnTheirOwn);

  /// Whether [word] is one of these words, ignoring case, accents and a
  /// plural "s".
  static bool isCookingWord(String word) {
    final normalized = _normalize(word);
    return _words.contains(normalized) ||
        _words.contains('${normalized}s') ||
        (normalized.endsWith('s') &&
            _words.contains(normalized.substring(0, normalized.length - 1)));
  }

  static String _normalize(String word) => word
      .toLowerCase()
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp('[èéê]'), 'e')
      .replaceAll(RegExp('[’\']'), '');
}
