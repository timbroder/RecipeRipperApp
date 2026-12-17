import 'dart:convert';

import 'package:dio/dio.dart' show DioMediaType;
import 'package:flutter_test/flutter_test.dart';
import 'package:recipe_ripper/utils/youtube_stream_picker.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

final _id = VideoId('dQw4w9WgXcQ');
final _url = Uri.parse('https://example.com/stream');

VideoOnlyStreamInfo _video(int tag, String codec, int width, int height,
        {int bitrate = 1000}) =>
    VideoOnlyStreamInfo(
      _id,
      tag,
      _url,
      StreamContainer.mp4,
      const FileSize(1000),
      Bitrate(bitrate),
      codec,
      '',
      VideoQuality.unknown,
      VideoResolution(width, height),
      const Framerate(30),
      const [],
      DioMediaType('video', 'mp4'),
    );

AudioOnlyStreamInfo _audio(
  int tag,
  String codec,
  int bitrate, {
  String? track,
  bool isDefault = false,
}) {
  final info = AudioOnlyStreamInfo(
    _id,
    tag,
    _url,
    StreamContainer.mp4,
    const FileSize(1000),
    Bitrate(bitrate),
    codec,
    '',
    const [],
    DioMediaType('audio', 'mp4'),
    null,
  );
  if (track == null) return info;

  // The package doesn't export AudioTrack, so set it through JSON.
  final json = jsonDecode(jsonEncode(info)) as Map<String, dynamic>;
  json['audioTrack'] = {
    'displayName': track,
    'id': track,
    'audioIsDefault': isDefault,
  };
  return AudioOnlyStreamInfo.fromJson(json);
}

void main() {
  group('YouTubeStreamPicker.separate', () {
    final aac = _audio(140, 'mp4a.40.2', 130000);

    test('picks 720p H.264 for a portrait Short, not 1080p or other codecs',
        () {
      final picked = YouTubeStreamPicker.separate(StreamManifest([
        _video(137, 'avc1.640028', 1080, 1920),
        _video(698, 'av01.0.05m.10', 720, 1280, bitrate: 9000),
        _video(247, 'vp9', 720, 1280, bitrate: 9000),
        _video(135, 'avc1.4d401f', 480, 854),
        _video(136, 'avc1.64001f', 720, 1280),
        aac,
      ]));
      expect(picked!.video.tag, 136);
      expect(picked.audio.tag, 140);
    });

    test('picks 720p for a landscape video', () {
      final picked = YouTubeStreamPicker.separate(StreamManifest([
        _video(137, 'avc1.640028', 1920, 1080),
        _video(136, 'avc1.4d401f', 1280, 720),
        _video(135, 'avc1.4d401e', 854, 480),
        aac,
      ]));
      expect(picked!.video.tag, 136);
    });

    test('keeps the default audio track when a dub has a higher bitrate', () {
      // Bitrates YouTube reported for -xQJKP3mne8.
      final picked = YouTubeStreamPicker.separate(StreamManifest([
        _video(136, 'avc1.64001f', 720, 1280),
        _audio(140, 'mp4a.40.2', 130361, track: 'de-DE.10'),
        _audio(140, 'mp4a.40.2', 130408, track: 'it.10'),
        _audio(139, 'mp4a.40.5', 49783, track: 'en-US.4', isDefault: true),
        _audio(140, 'mp4a.40.2', 130376, track: 'en-US.4', isDefault: true),
      ]));
      expect(picked!.audio.audioTrack!.id, 'en-US.4');
      expect(picked.audio.tag, 140);
    });

    test('uses any AAC track when none is marked default', () {
      final picked = YouTubeStreamPicker.separate(StreamManifest([
        _video(136, 'avc1.64001f', 720, 1280),
        _audio(140, 'mp4a.40.2', 130361, track: 'de-DE.10'),
      ]));
      expect(picked!.audio.audioTrack!.id, 'de-DE.10');
    });

    test('returns null without H.264 video or without AAC audio', () {
      expect(
        YouTubeStreamPicker.separate(
            StreamManifest([_video(247, 'vp9', 720, 1280), aac])),
        isNull,
      );
      expect(
        YouTubeStreamPicker.separate(StreamManifest([
          _video(136, 'avc1.64001f', 720, 1280),
          _audio(251, 'opus', 133000),
        ])),
        isNull,
      );
    });
  });
}
