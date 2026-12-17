import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_ripper/services/llm/apple_llm_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.reciperipperapp/foundation_models');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  void answerWith(Object? Function() answer) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer();
    });
  }

  tearDown(() {
    calls.clear();
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('asks the bridge for a recipe and reads the JSON it returns', () async {
    // Key order as Foundation Models returns it.
    answerWith(() => '{"ingredients": ["2 pounds chicken breast", '
        '"25 g jalapeño"], "title": "Chicken Bacon Fried Rice", '
        '"directions": ["Cook the chicken.", "Mix the sauce."]}');

    final result = await AppleLlmService().extractRecipe('take 2 pounds...');

    expect(calls.single.method, 'generateRecipe');
    final args = calls.single.arguments as Map;
    expect(args['prompt'], contains('take 2 pounds...'));
    expect(args['instructions'], isNot(contains('JSON')));

    expect(result.success, isTrue);
    expect(result.title, 'Chicken Bacon Fried Rice');
    expect(result.ingredients.map((i) => i.item),
        ['2 pounds chicken breast', '25 g jalapeño']);
    expect(result.directions, ['Cook the chicken.', 'Mix the sauce.']);
  });

  test('a description with no recipe is a result that fails the quality bar',
      () async {
    answerWith(() => '{"ingredients": [], "directions": []}');

    final result =
        await AppleLlmService().extractRecipeFromDescription('Follow me!');

    expect(result.success, isTrue);
    expect(result.title, isNull);
    expect(result.meetsMinimumQuality, isFalse);
  });

  test('reports a context overflow so the caller can retry shorter', () async {
    answerWith(() => throw PlatformException(code: 'CONTEXT_OVERFLOW'));

    final result = await AppleLlmService().extractRecipe('long text');

    expect(result.success, isFalse);
    expect(result.error, 'context_overflow');
  });
}
