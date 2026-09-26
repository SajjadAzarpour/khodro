import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/car.dart';
import '../services/gallery_crawler.dart';
import '../theme/app_theme.dart';
import 'motion.dart';

/// The "گالری تصاویر" block in the detail sheet.
///
/// Collects extra real-world photos of the model from Wikimedia Commons
/// (plus the catalog's own studio shot) and shows them as a compact strip.
/// Tapping any tile opens a full-screen animated viewer that pages through
/// the whole set.
///
/// Like the video section, nothing renders until the crawl actually returns
/// photos — a model without usable images simply has no gallery block.
class CarGallerySection extends StatefulWidget {
  const CarGallerySection({super.key, required this.car, this.crawler});

  final Car car;

  /// Injectable for tests; defaults to a shared instance.
  final GalleryCrawler? crawler;

  @override
  State<CarGallerySection> createState() => _CarGallerySectionState();
}

class _CarGallerySectionState extends State<CarGallerySection> {
  static final GalleryCrawler _defaultCrawler = GalleryCrawler();

  List<GalleryImage> _images = const [];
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
        _images = result.images;
        _done = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _done = true);
    }
  }

  /// The catalog photo leads the strip when present, then the fetched ones.
  List<GalleryShot> get _shots {
    final out = <GalleryShot>[
      if (widget.car.image != null)
        GalleryShot(asset: widget.car.image!, caption: widget.car.name),
      for (final img in _images)
        GalleryShot(url: img.thumbUrl, caption: img.title),
    ];
    return out;
  }

  @override
  Widget build(BuildContext context) {
    // Invisible until the crawl completes with at least one photo.
    if (!_done || _images.isEmpty) return const SizedBox.shrink();

    final shots = _shots;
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
                Text('گالری تصاویر', style: AppText.h2.copyWith(fontSize: 15)),
                const SizedBox(width: 7),
                Text(
                  '${shots.length} تصویر',
                  style: AppText.label.copyWith(
                    fontSize: 11,
                    color: AppColors.textFaint,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: shots.length,
                separatorBuilder: (_, __) => const SizedBox(width: 9),
                itemBuilder: (context, i) => _Thumb(
                  carId: widget.car.id,
                  shot: shots[i],
                  index: i,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    CarGalleryViewer.open(
                      context,
                      carId: widget.car.id,
                      shots: shots,
                      initialIndex: i,
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One photo of the gallery — a bundled asset or a remote URL.
class GalleryShot {
  const GalleryShot({this.asset, this.url = '', this.caption = ''});

  final String? asset;
  final String url;
  final String caption;

  bool get isAsset => asset != null;
}

class _Thumb extends StatelessWidget {
  const _Thumb({
    required this.carId,
    required this.shot,
    required this.index,
    required this.onTap,
  });

  final String carId;
  final GalleryShot shot;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      pressedScale: 0.96,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Hero(
            tag: 'gallery-$carId-$index',
            child: SizedBox(width: 144, height: 96, child: _Photo(shot: shot)),
          ),
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo({required this.shot});

  final GalleryShot shot;

  @override
  Widget build(BuildContext context) {
    if (shot.isAsset) {
      return Image.asset(
        shot.asset!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.chip),
      );
    }
    return Image.network(
      shot.url,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const ColoredBox(color: AppColors.chip),
      loadingBuilder: (_, child, progress) =>
          progress == null ? child : const ColoredBox(color: AppColors.chip),
    );
  }
}

/// Full-screen animated photo viewer.
///
/// PageView-based gallery with a scale/fade page transition, swipe
/// navigation, a dot + counter indicator and the Commons caption. Opens on
/// a Hero flight from the tapped thumbnail; tap anywhere (or the back arrow)
/// to close.
class CarGalleryViewer extends StatefulWidget {
  const CarGalleryViewer({
    super.key,
    required this.carId,
    required this.shots,
    required this.initialIndex,
  });

  final String carId;
  final List<GalleryShot> shots;
  final int initialIndex;

  static Future<void> open(
    BuildContext context, {
    required String carId,
    required List<GalleryShot> shots,
    required int initialIndex,
  }) {
    final reduced = motionDisabled(context);
    final transitionDuration = motionDuration(
      context,
      MotionDurations.standard,
    );
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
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
        transitionDuration: transitionDuration,
        reverseTransitionDuration: transitionDuration,
        pageBuilder: (_, __, ___) => CarGalleryViewer(
          carId: carId,
          shots: shots,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  @override
  State<CarGalleryViewer> createState() => _CarGalleryViewerState();
}

class _CarGalleryViewerState extends State<CarGalleryViewer>
    with SingleTickerProviderStateMixin {
  late final PageController _controller;
  late int _page;

  /// Chrome (bar + caption) fades out shortly after each interaction.
  bool _chromeVisible = true;
  int _chromeToken = 0;
  Timer? _chromeTimer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    final lastPage = widget.shots.isEmpty ? 0 : widget.shots.length - 1;
    _page = widget.initialIndex.clamp(0, lastPage).toInt();
    _controller = PageController(initialPage: _page);
    if (widget.shots.isNotEmpty) _scheduleChromeHide();
  }

  @override
  void dispose() {
    _chromeTimer?.cancel();
    _controller.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _scheduleChromeHide() {
    _chromeTimer?.cancel();
    final token = ++_chromeToken;
    _chromeTimer = Timer(const Duration(seconds: 4), () {
      _chromeTimer = null;
      if (!mounted || token != _chromeToken) return;
      setState(() => _chromeVisible = false);
    });
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    if (_chromeVisible) _scheduleChromeHide();
  }

  void _goTo(int page) {
    if (page < 0 || page >= widget.shots.length) return;
    HapticFeedback.selectionClick();
    final duration = motionDuration(context, MotionDurations.emphasis);
    if (duration == Duration.zero) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: duration,
        curve: MotionCurves.emphasis,
      );
    }
    setState(() => _page = page);
    _scheduleChromeHide();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.shots.isEmpty) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            const Center(
              child: Text(
                'تصویری برای نمایش وجود ندارد',
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  color: Colors.white70,
                ),
              ),
            ),
            Positioned(top: 0, left: 0, right: 0, child: _buildTopBar()),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggleChrome,
              child: PageView.builder(
                controller: _controller,
                itemCount: widget.shots.length,
                onPageChanged: (i) {
                  setState(() => _page = i);
                  _scheduleChromeHide();
                },
                itemBuilder: (context, i) => _ParallaxPage(
                  controller: _controller,
                  index: i,
                  child: Hero(
                    tag: 'gallery-${widget.carId}-$i',
                    child: _PhotoZoomable(shot: widget.shots[i]),
                  ),
                ),
              ),
            ),
          ),
          Positioned(top: 0, left: 0, right: 0, child: _buildTopBar()),
          Positioned(left: 0, right: 0, bottom: 0, child: _buildBottomBar()),
        ],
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
              const Spacer(),
              Text(
                '${_page + 1} / ${widget.shots.length}',
                style: const TextStyle(
                  fontFamily: 'Vazirmatn',
                  fontSize: 13,
                  color: Colors.white70,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final caption = widget.shots[_page].caption;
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
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Dot strip, with prev/next arrows around it.
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      onPressed: _page > 0 ? () => _goTo(_page - 1) : null,
                      icon: const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                      ),
                    ),
                    for (var i = 0; i < widget.shots.length && i < 12; i++)
                      AnimatedContainer(
                        duration: motionDuration(
                          context,
                          MotionDurations.quick,
                        ),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _page ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _page
                              ? AppColors.accentBorder
                              : Colors.white38,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    IconButton(
                      onPressed: _page < widget.shots.length - 1
                          ? () => _goTo(_page + 1)
                          : null,
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
                if (caption.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    caption,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontSize: 12,
                      height: 1.6,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Scale/fade transition for the page under the finger: the current page sits
/// full-size, pages slide away shrunken and dimmed.
class _ParallaxPage extends StatelessWidget {
  const _ParallaxPage({
    required this.controller,
    required this.index,
    required this.child,
  });

  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      child: child,
      builder: (context, child) {
        final page = controller.page ?? index.toDouble();
        final delta = (index - page).abs().clamp(0.0, 1.0);
        final reduced = motionDisabled(context);
        return Opacity(
          opacity: reduced ? 1 : 1 - delta * 0.6,
          child: Transform.scale(
            scale: reduced ? 1 : 1 - delta * 0.18,
            child: child,
          ),
        );
      },
    );
  }
}

/// The photo itself, centered with breathing room.
class _PhotoZoomable extends StatelessWidget {
  const _PhotoZoomable({required this.shot});

  final GalleryShot shot;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      maxScale: 3,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: _Photo(shot: shot),
            ),
          ),
        ),
      ),
    );
  }
}
