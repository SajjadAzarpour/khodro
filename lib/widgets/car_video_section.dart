import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../models/car.dart';
import '../models/video.dart';
import '../services/video_crawler.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// The "ویدیوها" block in the detail sheet.
///
/// Searches Iranian video sites (Aparat) for Persian review/analysis videos
/// of the model and lists them with poster, title, channel and duration.
/// Tapping a clip opens the full-screen in-app player — playback happens
/// inside the app via the native HLS engine, never a browser.
///
/// By design the whole section is invisible until a search actually returns
/// clips: no header, no skeleton, no empty-state card. Nothing to say about
/// a model means the sheet simply doesn't mention video.
class CarVideoSection extends StatefulWidget {
  const CarVideoSection({super.key, required this.car, this.crawler});

  final Car car;

  /// Injectable for tests; defaults to a shared instance.
  final VideoCrawler? crawler;

  @override
  State<CarVideoSection> createState() => _CarVideoSectionState();
}

class _CarVideoSectionState extends State<CarVideoSection> {
  static final VideoCrawler _defaultCrawler = VideoCrawler();

  VideoResult? _result;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> _fetch() async {
    final crawler = widget.crawler ?? _defaultCrawler;
    try {
      final result = await crawler.fetch(widget.car);
      if (!mounted) return;
      setState(() {
        _result = result;
        _done = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _done = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final clips = _result?.clips ?? const <VideoClip>[];

    // Invisible while searching and when nothing was found — per product
    // requirement, an empty result must not show a section at all.
    if (!_done || clips.isEmpty) return const SizedBox.shrink();

    return EntranceFadeSlide(
      duration: MotionDurations.standard,
      slide: 0.035,
      child: Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 3,
                  height: 14,
                  decoration: BoxDecoration(
                    color: AppColors.accentBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 8),
                Text('ویدیوها', style: AppText.h2.copyWith(fontSize: 15)),
                const SizedBox(width: 7),
                Text(
                  'آپارات',
                  style: AppText.label.copyWith(
                    fontSize: 11,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < clips.length; i++) ...[
              if (i > 0) const SizedBox(height: 9),
              _VideoTile(clip: clips[i]),
            ],
          ],
        ),
      ),
    );
  }
}

/// One result row: poster thumbnail with a duration badge, title, and
/// channel/views meta line.
class _VideoTile extends StatelessWidget {
  const _VideoTile({required this.clip});

  final VideoClip clip;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: 0.98,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          CarVideoPlayerScreen.open(context, clip);
        },
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.divider),
          ),
          padding: const EdgeInsets.all(9),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Poster(clip: clip),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      clip.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(
                        fontSize: 13.5,
                        height: 1.55,
                        fontWeight: FontWeight.w600,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      [
                        if (clip.channel.isNotEmpty) clip.channel,
                        if (clip.views.isNotEmpty) '${clip.views} بازدید',
                        if (clip.published.isNotEmpty) clip.published,
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.meta.copyWith(fontSize: 11),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Padding(
                padding: EdgeInsets.only(top: 22),
                child: Icon(
                  Icons.play_circle_fill_rounded,
                  size: 26,
                  color: AppColors.accentBorder,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.clip});

  final VideoClip clip;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: 108,
        height: 64,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (clip.posterUrl.isNotEmpty)
              Image.network(
                clip.posterUrl,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) =>
                    const ColoredBox(color: AppColors.chip),
                loadingBuilder: (_, child, progress) => progress == null
                    ? child
                    : const ColoredBox(color: AppColors.chip),
              )
            else
              const ColoredBox(color: AppColors.chip),
            if (clip.durationLabel.isNotEmpty)
              Positioned(
                bottom: 4,
                left: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    clip.durationLabel,
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 10,
                      height: 1.3,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen in-app player for one Aparat clip.
///
/// Plays the clip's HLS manifest through the platform video engine (ExoPlayer
/// on Android) — the whole video opens and plays here, without a browser or
/// the Aparat app.
class CarVideoPlayerScreen extends StatefulWidget {
  const CarVideoPlayerScreen({super.key, required this.clip, this.controller});

  final VideoClip clip;
  final VideoPlayerController? controller;

  static Future<void> open(BuildContext context, VideoClip clip) {
    final reduced = motionDisabled(context);
    final transitionDuration = motionDuration(
      context,
      MotionDurations.standard,
    );
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        transitionDuration: transitionDuration,
        reverseTransitionDuration: transitionDuration,
        transitionsBuilder: (_, animation, __, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: MotionCurves.standard,
            reverseCurve: Curves.easeIn,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(
                begin: reduced ? 1 : 0.985,
                end: 1,
              ).animate(curved),
              child: child,
            ),
          );
        },
        pageBuilder: (_, __, ___) => CarVideoPlayerScreen(clip: clip),
      ),
    );
  }

  @override
  State<CarVideoPlayerScreen> createState() => _CarVideoPlayerScreenState();
}

class _CarVideoPlayerScreenState extends State<CarVideoPlayerScreen> {
  late VideoPlayerController _controller;
  bool _initializing = true;
  String? _error;

  /// Auto-hide overlay chrome; re-shown on tap while playing.
  bool _chromeVisible = true;
  int _toggleCounter = 0;
  Timer? _chromeTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _controller =
        widget.controller ??
        VideoPlayerController.networkUrl(Uri.parse(widget.clip.hlsUrl));
    _controller
        .initialize()
        .then((_) {
          if (!mounted) return;
          setState(() {
            _initializing = false;
            _controller.play();
          });
          _scheduleChromeHide();
        })
        .catchError((Object e) {
          if (!mounted) return;
          setState(() {
            _initializing = false;
            _error = 'پخش این ویدیو ممکن نشد. ممکن است لینک عوض شده باشد.';
          });
        });
    _controller.addListener(_onTick);
  }

  void _onTick() {
    if (!mounted) return;
    if (_controller.value.hasError) {
      if (_error == null) {
        setState(() {
          _initializing = false;
          _error = 'پخش این ویدیو ممکن نشد. ممکن است لینک عوض شده باشد.';
          _chromeVisible = true;
          _toggleCounter++;
        });
      }
      return;
    }
    if (_chromeVisible) setState(() {});
  }

  void _scheduleChromeHide() {
    _chromeTimer?.cancel();
    final token = ++_toggleCounter;
    _chromeTimer = Timer(const Duration(seconds: 4), () {
      _chromeTimer = null;
      if (!mounted || token != _toggleCounter) return;
      if (_controller.value.isPlaying) {
        setState(() => _chromeVisible = false);
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
    });
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    if (_chromeVisible) _scheduleChromeHide();
  }

  @override
  void dispose() {
    _chromeTimer?.cancel();
    _controller.removeListener(_onTick);
    _controller.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Center(child: _buildVideoArea()),
          Positioned(top: 0, left: 0, right: 0, child: _buildTopBar()),
          if (!_initializing && _error == null)
            Positioned(left: 0, right: 0, bottom: 0, child: _buildControls()),
        ],
      ),
    );
  }

  Widget _buildVideoArea() {
    if (_error != null) {
      return Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 34,
              color: AppColors.textFaint,
            ),
            const SizedBox(height: 12),
            Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppText.body.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      );
    }
    if (_initializing || !_controller.value.isInitialized) {
      return const Center(
        child: SizedBox(
          width: 30,
          height: 30,
          child: MotionProgressIndicator(
            size: 30,
            strokeWidth: 2.4,
            color: AppColors.accentBorder,
            semanticsLabel: 'در حال آماده‌سازی ویدیو',
          ),
        ),
      );
    }

    final rawAspect = _controller.value.aspectRatio;
    // Some platform decoders briefly report 0 or NaN while the first video
    // frame is being prepared. AspectRatio asserts for those values, so keep a
    // stable widescreen fallback until the decoder publishes a valid size.
    final aspect = rawAspect > 0 && rawAspect.isFinite ? rawAspect : 16 / 9;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleChrome,
      child: Center(
        child: AspectRatio(
          aspectRatio: aspect,
          child: VideoPlayer(_controller),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return MotionChrome(
      visible: _chromeVisible,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 14, 0),
          child: Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(
                  Icons.arrow_forward_rounded,
                  color: Colors.white,
                  size: 24,
                ),
                tooltip: 'بستن',
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.clip.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    if (widget.clip.channel.isNotEmpty)
                      Text(
                        widget.clip.channel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Vazirmatn',
                          fontSize: 11.5,
                          color: Colors.white.withValues(alpha: 0.65),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildControls() {
    final value = _controller.value;
    final position = value.position;
    final total = value.duration;
    final progress = total.inMilliseconds == 0
        ? 0.0
        : position.inMilliseconds / total.inMilliseconds;

    return MotionChrome(
      visible: _chromeVisible,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [Colors.black.withValues(alpha: 0.75), Colors.transparent],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 20, 14, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          value.isPlaying
                              ? _controller.pause()
                              : _controller.play();
                        });
                        _scheduleChromeHide();
                      },
                      icon: Icon(
                        value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    Expanded(
                      child: SliderTheme(
                        data: const SliderThemeData(
                          trackHeight: 3,
                          thumbShape: RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: RoundSliderOverlayShape(
                            overlayRadius: 14,
                          ),
                        ),
                        child: Slider(
                          value: progress.clamp(0.0, 1.0),
                          activeColor: AppColors.accentBorder,
                          inactiveColor: Colors.white24,
                          onChanged: (v) {
                            final ms = (total.inMilliseconds * v).round();
                            _controller.seekTo(Duration(milliseconds: ms));
                            setState(() {});
                            _scheduleChromeHide();
                          },
                        ),
                      ),
                    ),
                    Text(
                      '${_fmt(position)} / ${_fmt(total)}',
                      style: const TextStyle(
                        fontFamily: 'Vazirmatn',
                        fontSize: 11.5,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _fmt(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$m:$ss';
  }
}
