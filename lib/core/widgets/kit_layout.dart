import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import './responsive.dart';

/// Ekran sarlavhasi: orqaga/yopish tugmasi, ixtiyoriy qadam yozuvi va o'ng tomondagi amallar.
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, required this.title, this.subtitle, this.step, this.close = false, this.actions = const [], this.onBack});

  final String title;
  final String? subtitle;
  final String? step;
  final bool close;
  final List<Widget> actions;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SafeArea(
      bottom: false,
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: close ? 'Bekor qilish' : 'Orqaga',
                iconSize: 20,
                style: IconButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: c.ink),
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                icon: Icon(close ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (step != null)
                      Text(
                        step!,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accent),
                      ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, height: 1.2),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14, color: c.muted),
                      ),
                  ],
                ),
              ),
              if (actions.isNotEmpty) const SizedBox(width: 8),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// AvtoHisob belgisi (AH): yorug' rejimda qora A + ko'k H, qorong'ida oq A + och ko'k H.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.height = 34});

  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'AvtoHisob',
      image: true,
      child: Image.asset(
        isDark ? 'assets/icon/logo_mark_dark.png' : 'assets/icon/logo_mark.png',
        height: height,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// Bosh sahifadagi katta sarlavha (Mashinalarim, Mijozlar...).
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.subtitle, this.trailing, this.showBrand = false});

  final String title;
  final Widget? subtitle;
  final Widget? trailing;
  final bool showBrand;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: pagePadding(context, top: 16, bottom: 0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showBrand) ...[const BrandMark(), const SizedBox(height: 10)],
            // Qator balandligi o'ngdagi tugmaga bog'liq emas: bo'limlar almashganda sarlavha bir joyda turadi.
            // 50 — eng baland tugma (qo'ng'iroqcha: 48 bosish maydoni + chegara).
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 50),
              child: Row(
                children: [
                  // Sarlavha "Mashin..." bo'lib kesilmaydi: joy yetmasa biroz kichrayib to'liq sig'adi.
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        maxLines: 1,
                        softWrap: false,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5),
                      ),
                    ),
                  ),
                  if (trailing != null) ...[const SizedBox(width: 12), trailing!],
                ],
              ),
            ),
            if (subtitle != null) ...[const SizedBox(height: 6), subtitle!],
          ],
        ),
      ),
    );
  }
}

/// "Omborda **12 ta** mashina" kabi qalin qismli matn.
class RichLine extends StatelessWidget {
  const RichLine(this.parts, {super.key, this.size = 18, this.color, this.strongColor});

  /// Juft indeksdagilar oddiy, toq indeksdagilar qalin.
  final List<String> parts;
  final double size;
  final Color? color;
  final Color? strongColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Text.rich(
      TextSpan(
        style: TextStyle(fontSize: size, color: color ?? c.muted, height: 1.45),
        children: [
          for (var i = 0; i < parts.length; i++)
            TextSpan(
              text: parts[i],
              style: i.isOdd ? TextStyle(fontWeight: FontWeight.w700, color: strongColor ?? c.ink) : null,
            ),
        ],
      ),
    );
  }
}

class StepProgress extends StatelessWidget {
  const StepProgress({super.key, required this.step, this.total = 3});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Row(
        children: [
          for (var i = 1; i <= total; i++) ...[
            if (i > 1) const SizedBox(width: 6),
            Expanded(
              child: Container(
                height: 6,
                decoration: BoxDecoration(
                  color: i <= step ? c.accent : c.field.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Oq karta (radius 20, ingichka chegara).
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.color,
    this.radius = 16,
    this.border = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final double radius;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: border ? BorderSide(color: c.line) : BorderSide.none,
    );
    final content = Material(
      color: color ?? c.card,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );

    if (border && color == null && !isDark) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [BoxShadow(color: c.shadow.withValues(alpha: 0.035), blurRadius: 10, offset: const Offset(0, 2))],
        ),
        child: content,
      );
    }
    return content;
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.color, this.size = 18});

  final String text;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: color),
    );
  }
}
