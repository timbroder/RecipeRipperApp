import 'dart:math';

import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// Picks the streams to download when YouTube offers a video only as separate
/// video and audio, with no combined ("muxed") stream.
class YouTubeStreamPicker {
  /// Same ceiling as the muxed streams YouTube offers, which don't go above
  /// 720p. Plenty for OCR, and it keeps downloads small.
  static const maxShortSide = 720;

  /// The best H.264 video up to 720p with the best AAC audio, or null if
  /// either is missing. Those two codecs go into an MP4 without re-encoding.
  static ({VideoOnlyStreamInfo video, AudioOnlyStreamInfo audio})? separate(
    StreamManifest manifest,
  ) {
    final videos = manifest.videoOnly
        .where((s) =>
            s.videoCodec.startsWith('avc1') && _shortSide(s) <= maxShortSide)
        .toList()
      ..sort((a, b) {
        final bySize = _shortSide(b).compareTo(_shortSide(a));
        return bySize != 0 ? bySize : b.bitrate.compareTo(a.bitrate);
      });

    final aac =
        manifest.audioOnly.where((s) => s.audioCodec.startsWith('mp4a'));
    // YouTube adds dubbed tracks in other languages, often at a slightly
    // higher bitrate than the original, so prefer the default track.
    final defaults = aac.where((s) => s.audioTrack?.audioIsDefault ?? true);
    final audios = (defaults.isNotEmpty ? defaults : aac).toList()
      ..sort((a, b) => b.bitrate.compareTo(a.bitrate));

    if (videos.isEmpty || audios.isEmpty) return null;
    return (video: videos.first, audio: audios.first);
  }

  // Portrait videos (Shorts) are 720x1280 at "720p", so compare short sides.
  static int _shortSide(VideoOnlyStreamInfo s) =>
      min(s.videoResolution.width, s.videoResolution.height);
}
