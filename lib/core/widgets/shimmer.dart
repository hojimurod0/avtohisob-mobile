import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'responsive.dart';

/// Yuklanish paytidagi "shimmer": ichidagi kulrang shakllar ustidan yorug' to'lqin o'tadi.
/// Butun sahifa emas, faqat yangilanayotgan qism (ro'yxat, karta) shu bilan almashtiriladi.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  // initState da yaratiladi: animatsiya o'chirilganda build uni ishlatmaydi va dispose da birinchi marta
  // yaratilib qolsa, "deactivated widget's ancestor" xatosi chiqadi.
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF232A33) : const Color(0xFFE6EAF0);
    final glow = isDark ? const Color(0xFF323B47) : const Color(0xFFF6F8FB);
    // Animatsiyani o'chirgan foydalanuvchiga — harakatsiz kulrang shakllar.
    if (MediaQuery.of(context).disableAnimations) {
      return ColorFiltered(colorFilter: ColorFilter.mode(base, BlendMode.srcIn), child: widget.child);
    }
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value * 2 - 0.5;
        return ShaderMask(
          blendMode: BlendMode.srcIn,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [base, glow, base],
            stops: [(t - 0.3).clamp(0.0, 1.0), t.clamp(0.0, 1.0), (t + 0.3).clamp(0.0, 1.0)],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

/// Shimmer ichidagi bitta kulrang shakl.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
  );
}

/// Ro'yxat kartasining skeleti: chapda belgi, o'ngda ikki-uch qator matn (mashina, mijoz, qarzdor kartalari).
class SkeletonTile extends StatelessWidget {
  const SkeletonTile({super.key, this.height = 92, this.leading = 52, this.trailing = true});

  final double height;
  final double leading;
  final bool trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Shimmer(
        child: Row(
          children: [
            if (leading > 0) ...[SkeletonBox(width: leading, height: leading, radius: 14), const SizedBox(width: 14)],
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FractionallySizedBox(widthFactor: 0.62, child: SkeletonBox(height: 15)),
                  SizedBox(height: 10),
                  FractionallySizedBox(widthFactor: 0.4, child: SkeletonBox(height: 12)),
                ],
              ),
            ),
            if (trailing) ...[
              const SizedBox(width: 14),
              const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [SkeletonBox(width: 54, height: 11), SizedBox(height: 8), SkeletonBox(width: 70, height: 15)],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bir nechta skelet karta — ro'yxat o'rnida (sliver).
class SliverSkeletonList extends StatelessWidget {
  const SliverSkeletonList({super.key, this.count = 5, this.tileHeight = 92, this.leading = 52, this.trailing = true});

  final int count;
  final double tileHeight;
  final double leading;
  final bool trailing;

  @override
  Widget build(BuildContext context) => ResponsiveSliverList(
    itemCount: count,
    spacing: 10,
    tileHeight: tileHeight,
    itemBuilder: (_, _) => SkeletonTile(height: tileHeight, leading: leading, trailing: trailing),
  );
}

/// Bir nechta skelet karta — oddiy ustun ichida (ListView / Column uchun).
class SkeletonColumn extends StatelessWidget {
  const SkeletonColumn({super.key, this.count = 4, this.tileHeight = 92, this.leading = 52, this.trailing = true});

  final int count;
  final double tileHeight;
  final double leading;
  final bool trailing;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < count; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        SkeletonTile(height: tileHeight, leading: leading, trailing: trailing),
      ],
    ],
  );
}
