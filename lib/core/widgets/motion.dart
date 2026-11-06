import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/format.dart';

/// Yengil animatsiyalar: qisqa, sokin, ko'zni charchatmaydi.
/// Telefonda "animatsiyalarni o'chirish" yoqilgan bo'lsa, hammasi o'chadi.
abstract final class Motion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 260);
  static const curve = Curves.easeOutCubic;

  static bool reduced(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration of(BuildContext context, Duration d) => reduced(context) ? Duration.zero : d;
}

/// Element birinchi chiqqanda pastdan sekin ko'tarilib paydo bo'ladi.
/// [index] ro'yxatdagi o'rni: kartalar ketma-ket (biroz kechikib) chiqadi.
///
/// Faqat birinchi [maxAnimated] ta karta animatsiya bilan chiqadi. [index] manfiy yoki undan katta bo'lsa
/// karta darhol ko'rinadi — tez skroll qilinganda yangi kartalar bo'sh (shaffof) bo'lib qolmaydi.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  static const maxAnimated = 8;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: Motion.medium);
  late final Animation<double> _curve = CurvedAnimation(parent: _controller, curve: Motion.curve);
  Timer? _delay;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted || _delay != null) return;
    if (Motion.reduced(context) || widget.index < 0 || widget.index >= FadeSlideIn.maxAnimated) {
      _controller.value = 1;
      return;
    }
    // Ko'pi bilan 6 ta karta ketma-ket chiqadi, qolganlari birga.
    _delay = Timer(Duration(milliseconds: 40 * widget.index.clamp(0, 6)), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _curve,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(_curve),
        child: widget.child,
      ),
    );
  }
}

/// Pul summasi o'zgarganda raqam silliq almashadi.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney({super.key, required this.value, required this.style});

  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.toDouble()),
      duration: Motion.of(context, Motion.medium),
      curve: Motion.curve,
      builder: (context, v, _) => Text(formatMoney(v.round()), style: style),
    );
  }
}

/// Muvaffaqiyat nishoni (sotildi, to'lov qabul qilindi): doira yumshoq kattalashib chiqadi, belgi chapdan
/// o'ngga "chiziladi" va telefon yengil titraydi. Animatsiya o'chirilgan bo'lsa — darhol to'liq ko'rinadi.
class SuccessBadge extends StatefulWidget {
  const SuccessBadge({super.key, required this.size, required this.color, required this.iconColor, this.shadow = false});

  final double size;
  final Color color;
  final Color iconColor;
  final bool shadow;

  @override
  State<SuccessBadge> createState() => _SuccessBadgeState();
}

class _SuccessBadgeState extends State<SuccessBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 650));
    HapticFeedback.mediumImpact();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final circle = CurvedAnimation(parent: _c, curve: const Interval(0, 0.6, curve: Curves.easeOutBack));
    final tick = CurvedAnimation(parent: _c, curve: const Interval(0.35, 1, curve: Curves.easeOutCubic));
    return ScaleTransition(
      scale: circle,
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          color: widget.color,
          shape: BoxShape.circle,
          boxShadow: widget.shadow
              ? [BoxShadow(color: widget.color.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 6))]
              : null,
        ),
        child: AnimatedBuilder(
          animation: tick,
          builder: (context, child) => ClipRect(
            child: Align(alignment: Alignment.centerLeft, widthFactor: tick.value, child: child),
          ),
          child: Icon(Icons.check_rounded, size: widget.size * 0.56, color: widget.iconColor),
        ),
      ),
    );
  }
}

/// Xato paydo bo'lganda ([active] false → true) bolasini qisqa chapga-o'ngga silkitadi.
class Shake extends StatefulWidget {
  const Shake({super.key, required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<Shake> createState() => _ShakeState();
}

class _ShakeState extends State<Shake> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 360));
  }

  @override
  void didUpdateWidget(Shake old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active && !Motion.reduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    // 3 marta borib-keladi, oxiriga kelib so'nadi.
    builder: (context, child) => Transform.translate(
      offset: Offset(math.sin(_c.value * math.pi * 6) * 6 * (1 - _c.value), 0),
      child: child,
    ),
  );
}
