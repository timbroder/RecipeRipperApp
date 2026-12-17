import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_ripper/services/speech_transcription_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.reciperipperapp/speech_recognition');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory dir;
  late String audioPath;
  MethodCall? lastCall;

  void answerWith(Map<String, Object?> answer) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      lastCall = call;
      return answer;
    });
  }

  setUp(() {
    dir = Directory.systemTemp.createTempSync('speech_test');
    audioPath = '${dir.path}/audio.wav';
    File(audioPath).writeAsStringSync('');
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    dir.deleteSync(recursive: true);
  });

  Map<String, Object?> word(String text, double start, double confidence) => {
        'text': text,
        'start': start,
        'end': start + 1,
        'confidence': confidence,
      };

  test('corrects timed words with the second pass', () async {
    answerWith({
      'words': [word('ram', 0, 0.5), word(' seasoning.', 1, 0.9)],
      'secondPassWords': [word('ranch ', 0, 0.5), word('seasoning ', 1, 0.8)],
    });

    final result =
        await SpeechTranscriptionService().transcribeAudio(audioPath);

    expect(result.text, 'ranch seasoning.');
    expect(result.confidence, closeTo(0.7, 0.001));
    expect((lastCall!.arguments as Map)['contextualStrings'],
        contains('ranch seasoning'));
  });

  test('a video without speech gives an empty transcript', () async {
    answerWith({'words': <Object>[], 'secondPassWords': <Object>[]});

    final result =
        await SpeechTranscriptionService().transcribeAudio(audioPath);

    expect(result.text, isEmpty);
    expect(result.confidence, 0);
  });

  test('still reads plain text from the other recognizers', () async {
    answerWith({'text': 'mix it up', 'confidence': 0.9});

    final result =
        await SpeechTranscriptionService().transcribeAudio(audioPath);

    expect(result.text, 'mix it up');
    expect(result.confidence, 0.9);
  });
}
