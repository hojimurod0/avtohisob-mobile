import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Ilova ochilganda ko'rinadigan animatsiyali ekran:
/// logo kattalashib chiqadi, nom va shior paydo bo'ladi, mashina yo'l bo'ylab yuradi.
/// Animatsiya tugagach [onDone] chaqiriladi (keyin login).
///
/// Unumdorlik: bitta controller; har bir qism faqat o'zini qayta chizadi
/// (Transition vidjetlari + RepaintBoundary), daraxt har kadrda qayta qurilmaydi.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onDone});

  final VoidCallback onDone;

  static const duration = Duration(milliseconds: 1900);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: SplashScreen.duration);

  Animation<double> _interval(double begin, double end, Curve curve) => CurvedAnimation(
    parent: _c,
    curve: Interval(begin, end, curve: curve),
  );

  late final _logoScale = Tween<double>(begin: 0.5, end: 1).animate(_interval(0.0, 0.4, Curves.easeOutBack));
  late final _logoFade = _interval(0.0, 0.25, Curves.easeIn);
  late final _titleFade = _interval(0.25, 0.55, Curves.easeOut);
  late final _titleSlide = Tween<Offset>(begin: const Offset(0, 0.4), end: Offset.zero).animate(_interval(0.25, 0.55, Curves.easeOutCubic));
  late final _taglineFade = _interval(0.4, 0.7, Curves.easeOut);
  late final _road = _interval(0.3, 0.92, Curves.easeInOutCubic);
  late final _exit = Tween<double>(begin: 1, end: 0).animate(_interval(0.92, 1.0, Curves.easeIn));

  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      // Animatsiyalar o'chirilgan bo'lsa — darhol o'tish.
      _c.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    } else {
      _c.forward().whenComplete(_finish);
    }
  }

  void _finish() {
    if (mounted) widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.hero,
      body: FadeTransition(
        opacity: _exit,
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RepaintBoundary(
                  child: FadeTransition(
                    opacity: _logoFade,
                    child: ScaleTransition(
                      scale: _logoScale,
                      child: _Logo(colors: c),
                    ),
                  ),
                ),
                const SizedBox(height: 28),
                FadeTransition(
                  opacity: _titleFade,
                  child: SlideTransition(
                    position: _titleSlide,
                    child: Text(
                      'AvtoSavdo',
                      style: TextStyle(color: c.onHero, fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FadeTransition(
                  opacity: _taglineFade,
                  child: Text('Mashina savdosi — bir joyda', style: TextStyle(color: c.heroMuted, fontSize: 15)),
                ),
                const SizedBox(height: 40),
                RepaintBoundary(
                  child: _Road(progress: _road, colors: c),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo({required this.colors});

  final AppColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        boxShadow: [BoxShadow(color: colors.heroUp.withValues(alpha: 0.35), blurRadius: 32, spreadRadius: 4)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(30),
        child: Image.asset('assets/icon/logo.png', fit: BoxFit.cover, filterQuality: FilterQuality.medium),
      ),
    );
  }
}

/// Yo'l chizig'i va ustida chapdan o'ngga yuruvchi kichik mashina.
/// Faqat CustomPaint qayta chiziladi, vidjetlar qayta qurilmaydi.
class _Road extends StatelessWidget {
  const _Road({required this.progress, required this.colors});

  final Animation<double> progress;
  final AppColors colors;

  static const _width = 220.0;
  static const _carSize = 26.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _width,
      height: 34,
      child: Stack(
        children: [
          Positioned.fill(child: CustomPaint(painter: _RoadPainter(progress, colors.onHero.withValues(alpha: 0.12), colors.heroUp))),
          AnimatedBuilder(
            animation: progress,
            child: Icon(Icons.directions_car_rounded, size: _carSize, color: colors.onHero),
            builder: (context, car) => Positioned(left: (_width - _carSize) * progress.value, bottom: 6, child: car!),
          ),
        ],
      ),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.progress, this.track, this.fill) : super(repaint: progress);

  final Animation<double> progress;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height - 4;
    final full = RRect.fromLTRBR(0, y, size.width, y + 4, const Radius.circular(2));
    canvas.drawRRect(full, Paint()..color = track);
    final x = (size.width - _Road._carSize) * progress.value + _Road._carSize / 2;
    canvas.drawRRect(RRect.fromLTRBR(0, y, x, y + 4, const Radius.circular(2)), Paint()..color = fill);
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.track != track || old.fill != fill;
}
