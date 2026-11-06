import 'package:flutter/material.dart';

import './motion.dart';

/// Material 3 o'lcham sinflari: telefon, katta telefon/planshet, keng ekran.
enum WindowSize { compact, medium, expanded }

extension ResponsiveContext on BuildContext {
  WindowSize get windowSize {
    final width = MediaQuery.sizeOf(this).width;
    if (width < 600) return WindowSize.compact;
    if (width < 1024) return WindowSize.medium;
    return WindowSize.expanded;
  }

  /// Keng ekranda pastki menyu o'rniga yon menyu ishlatiladi.
  bool get useNavigationRail => MediaQuery.sizeOf(this).width >= 840;

  bool get isCompact => windowSize == WindowSize.compact;
  bool get isMedium => windowSize == WindowSize.medium;
  bool get isExpanded => windowSize == WindowSize.expanded;
  bool get isWide => windowSize != WindowSize.compact;
}

/// Mazmunni keng ekranda o'rtaga joylab, o'qish qulay kenglikda ushlaydi.
class ContentWidth extends StatelessWidget {
  const ContentWidth({super.key, required this.child, this.maxWidth = 720});

  static const form = 600.0;
  static const list = 1080.0;

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Ro'yxat elementlari uchun ustunlar soni (karta eni kamida ~340px).
int gridColumns(double width, {double minTileWidth = 340}) => (width / minTileWidth).floor().clamp(1, 3);

/// Kartalar ro'yxati: telefonda bitta ustun, keng ekranda 2-3 ustun.
class ResponsiveSliverList extends StatelessWidget {
  const ResponsiveSliverList({super.key, required this.itemCount, required this.itemBuilder, this.spacing = 12, this.tileHeight});

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double spacing;

  /// Ko'p ustunli rejimda karta balandligi. Null bo'lsa, doim bitta ustun.
  final double? tileHeight;

  @override
  Widget build(BuildContext context) {
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final columns = tileHeight == null ? 1 : gridColumns(constraints.crossAxisExtent);
        if (columns == 1) {
          return SliverList.separated(
            itemCount: itemCount,
            separatorBuilder: (_, _) => SizedBox(height: spacing),
            itemBuilder: itemBuilder,
          );
        }
        final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.8);
        final effectiveHeight = tileHeight != null ? (tileHeight! * textScale) : null;
        return SliverGrid.builder(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: spacing,
            crossAxisSpacing: spacing,
            mainAxisExtent: effectiveHeight,
          ),
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        );
      },
    );
  }
}

/// Bosh sahifadagi sliver ekranlar uchun yon bo'shliq: keng ekranda mazmun o'rtada qoladi.
EdgeInsets pagePadding(BuildContext context, {double top = 0, double bottom = 24, double maxWidth = ContentWidth.list}) {
  final width = MediaQuery.sizeOf(context).width;
  final side = width > maxWidth + 40 ? (width - maxWidth) / 2 : 20.0;
  return EdgeInsets.fromLTRB(side, top, side, bottom);
}

/// Uzun ro'yxatni bo'lib-bo'lib ko'rsatadi: avval [pageSize] ta karta, oxirgisiga yaqinlashganda yana shuncha.
///
/// - Kartalar faqat ekranga yaqinlashganda quriladi (SliverList / SliverGrid builder) — 100 ta mashina ham
///   bir zumda ochiladi, skroll silliq qoladi.
/// - Animatsiya faqat sahifa ochilgandagi birinchi kartalarda; keyin quriladigan kartalar darhol ko'rinadi,
///   shuning uchun tez skroll qilinganda bo'sh joy qolmaydi.
/// Qidiruv o'zgarganda boshidan boshlash uchun [key] ni almashtiring.
class LazySliverList extends StatefulWidget {
  const LazySliverList({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.pageSize = 30,
    this.spacing = 12,
    this.tileHeight,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final int pageSize;
  final double spacing;
  final double? tileHeight;

  @override
  State<LazySliverList> createState() => _LazySliverListState();
}

class _LazySliverListState extends State<LazySliverList> {
  late int _shown = widget.pageSize;
  bool _growing = false;
  bool _introDone = false;

  @override
  void initState() {
    super.initState();
    // Birinchi kartalar chiqib bo'lgach, qayta quriladigan kartalar boshqa animatsiyasiz ko'rinadi.
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _introDone = true);
    });
  }

  /// Oxirgi ko'rsatilgan kartalardan biri qurilsa — foydalanuvchi oxiriga yetyapti: keyingi bo'lak qo'shiladi.
  void _maybeGrow(int index) {
    if (_growing || _shown >= widget.itemCount || index < _shown - 5) return;
    _growing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() {
        _shown += widget.pageSize;
        _growing = false;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.itemCount < _shown ? widget.itemCount : _shown;
    final more = count < widget.itemCount;
    return SliverMainAxisGroup(
      slivers: [
        ResponsiveSliverList(
          itemCount: count,
          spacing: widget.spacing,
          tileHeight: widget.tileHeight,
          itemBuilder: (context, i) {
            _maybeGrow(i);
            return FadeSlideIn(index: _introDone ? -1 : i, child: widget.itemBuilder(context, i));
          },
        ),
        if (more)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))),
            ),
          ),
      ],
    );
  }
}
