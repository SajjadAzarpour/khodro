/// A Persian car-analysis video found on an Iranian video site.
///
/// The primary source is Aparat, which exposes the HLS stream URL in its
/// public search API — enough to play the video fully inside the app without
/// leaving for a browser.
class VideoClip {
  const VideoClip({
    required this.title,
    required this.channel,
    required this.uid,
    required this.watchUrl,
    required this.hlsUrl,
    required this.posterUrl,
    required this.durationSeconds,
    required this.views,
    required this.published,
    required this.sourceName,
    this.analysisScore = 0,
  });

  /// Video title as published, e.g. "بررسی کامل تارا اتوماتیک".
  final String title;

  /// Uploading channel's display name.
  final String channel;

  /// Aparat video hash (the `uid`), e.g. "q1756tp".
  final String uid;

  /// Canonical watch page on the source site.
  final String watchUrl;

  /// Direct HLS manifest; playable by a video engine without any browser.
  final String hlsUrl;

  /// Thumbnail poster.
  final String posterUrl;

  /// Runtime in seconds; 0 when the source didn't publish it.
  final int durationSeconds;

  /// View count as published by the site, e.g. "242 هزار".
  final String views;

  /// Relative publishing text, e.g. "۵ سال پیش".
  final String published;

  /// Persian display name of the site the clip came from.
  final String sourceName;

  /// How strongly the title reads as a car analysis/review (0 = generic).
  /// Assigned by the crawler from keyword matching; off-topic titles
  /// (install/repair/sale) are dropped before a clip ever carries this.
  final int analysisScore;

  /// "۲۰:۵۰" style runtime for the list row.
  String get durationLabel {
    if (durationSeconds <= 0) return '';
    final h = durationSeconds ~/ 3600;
    final m = (durationSeconds % 3600) ~/ 60;
    final s = durationSeconds % 60;
    final ss = s.toString().padLeft(2, '0');
    if (h > 0) return '$h:${m.toString().padLeft(2, '0')}:$ss';
    return '$m:$ss';
  }

  /// Copy with a different source attribution (tests, future aggregators).
  VideoClip copyWithSource(String source) => VideoClip(
        title: title,
        channel: channel,
        uid: uid,
        watchUrl: watchUrl,
        hlsUrl: hlsUrl,
        posterUrl: posterUrl,
        durationSeconds: durationSeconds,
        views: views,
        published: published,
        sourceName: source,
        analysisScore: analysisScore,
      );

  /// Copy with a different analysis weight (set by the crawler's title scan).
  VideoClip copyWithScore(int score) => VideoClip(
        title: title,
        channel: channel,
        uid: uid,
        watchUrl: watchUrl,
        hlsUrl: hlsUrl,
        posterUrl: posterUrl,
        durationSeconds: durationSeconds,
        views: views,
        published: published,
        sourceName: sourceName,
        analysisScore: score,
      );

  factory VideoClip.fromAparatJson(Map<String, dynamic> json) {
    final uid = (json['uid'] as String?)?.trim() ?? '';
    final hls = (json['hls_link'] as String?)?.trim() ?? '';
    // The API's hls_link may carry a short-lived key param; the manifest
    // resolves without it and the key would only expire.
    final cleanHls = hls.split('?').first;

    return VideoClip(
      title: (json['title'] as String?)?.trim() ?? '',
      channel: (json['sender_name'] as String?)?.trim().isNotEmpty == true
          ? (json['sender_name'] as String).trim()
          : (json['username'] as String?)?.trim() ?? '',
      uid: uid,
      watchUrl: uid.isEmpty ? '' : 'https://www.aparat.com/v/$uid',
      hlsUrl: cleanHls,
      posterUrl: (json['medium_poster'] as String?)?.trim() ??
          (json['small_poster'] as String?)?.trim() ??
          '',
      durationSeconds: int.tryParse('${json['duration']}') ?? 0,
      views: (json['visit_cnt'] as String?)?.trim() ?? '',
      published: (json['sdate'] as String?)?.trim() ?? '',
      sourceName: 'آپارات',
    );
  }
}
