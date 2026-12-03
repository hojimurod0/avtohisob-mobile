import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import './responsive.dart';

/// Asosiy yashil (yoki qora) tugma: ekran pastidagi amal.
/// Keng ekranda cho'zilib ketmasligi uchun eni [maxWidth] bilan cheklanadi va markazda turadi.
class BigButton extends StatelessWidget {
  const BigButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.dark = false,
    this.outline = false,
    this.icon,
    this.height = 50,
    this.large = false,
    this.busy = false,
    this.busyLabel,
  });

  static const maxWidth = 400.0;

  /// Amal bajarilmoqda (masalan, sekin internetda saqlash): tugma bosilmaydi, lekin xiralashmaydi —
  /// ustidan yorug' to'lqin o'tadi va [busyLabel] oxirida nuqtalar "yuguradi": "Omborga qo'shilmoqda...".
  final bool busy;
  final String? busyLabel;

  /// Sahifaning asosiy amali (masalan, "Shu mashinani sotish"): balandroq, matni yirikroq va kengroq.
  final bool large;

  final String label;
  final VoidCallback? onPressed;
  final bool dark;
  final bool outline;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final background = outline ? c.card : (dark ? c.ink : c.accent);
    final foreground = outline ? c.ink : (dark ? c.bg : c.onAccent);
    final radius = BorderRadius.circular(14);
    final filled = SizedBox(
      height: large ? 56 : height,
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          disabledBackgroundColor: busy ? background : background.withValues(alpha: 0.45),
          disabledForegroundColor: busy ? foreground : foreground.withValues(alpha: 0.8),
          elevation: 0,
          side: outline ? BorderSide(color: c.line) : null,
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: TextStyle(fontSize: large ? 17.5 : 16, fontWeight: outline ? FontWeight.w600 : FontWeight.w700),
        ),
        child: busy
            ? BusyLabel(busyLabel ?? label)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, size: large ? 22 : 20), const SizedBox(width: 10)],
                  Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                ],
              ),
      ),
    );
    final button = busy
        ? Stack(
            children: [
              filled,
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipRRect(
                    borderRadius: radius,
                    child: ButtonShimmer(color: foreground),
                  ),
                ),
              ),
            ],
          )
        : filled;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shown = !outline && !dark && !isDark && (onPressed != null || busy)
        ? Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 4))],
            ),
            child: button,
          )
        : button;
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: large ? 480 : maxWidth),
        child: shown,
      ),
    );
  }
}

/// Band tugma matni: "Omborga qo'shilmoqda" + yuguruvchi nuqtalar. Nuqtalar uchun joy oldindan ajratilgan —
/// matn chapga-o'ngga sakramaydi.
class BusyLabel extends StatefulWidget {
  const BusyLabel(this.text, {super.key});

  final String text;

  @override
  State<BusyLabel> createState() => _BusyLabelState();
}

class _BusyLabelState extends State<BusyLabel> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations;
    return Semantics(
      liveRegion: true,
      label: widget.text,
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final shown = still ? 3 : (_c.value * 4).floor().clamp(0, 3);
            final color = DefaultTextStyle.of(context).style.color;
            return Text.rich(
              TextSpan(
                text: widget.text,
                children: [
                  TextSpan(text: '.' * shown),
                  TextSpan(
                    text: '.' * (3 - shown),
                    style: TextStyle(color: color?.withValues(alpha: 0)),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            );
          },
        ),
      ),
    );
  }
}

/// Band tugma ustidan chapdan o'ngga o'tadigan yorug' to'lqin.
class ButtonShimmer extends StatefulWidget {
  const ButtonShimmer({super.key, required this.color});

  final Color color;

  @override
  State<ButtonShimmer> createState() => _ButtonShimmerState();
}

class _ButtonShimmerState extends State<ButtonShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.of(context).disableAnimations) return const SizedBox.shrink();
    final glow = widget.color.withValues(alpha: 0.22);
    final clear = widget.color.withValues(alpha: 0);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value * 1.6 - 0.3;
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [clear, glow, clear],
              stops: [(t - 0.25).clamp(0.0, 1.0), t.clamp(0.0, 1.0), (t + 0.25).clamp(0.0, 1.0)],
            ),
          ),
        );
      },
    );
  }
}

/// Katta tanlov tugmasi (6 oy / 12 oy, Naqd / Karta).
class ChoiceButton extends StatelessWidget {
  const ChoiceButton({super.key, required this.label, required this.selected, required this.onTap, this.icon, this.height = 48});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark ? c.ink : c.accent;
    final activeFg = isDark ? c.bg : c.onAccent;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          // Tanlanganda rang silliq almashadi.
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            height: height,
            decoration: BoxDecoration(
              color: selected ? activeBg : c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? activeBg : c.line, width: selected ? 1.5 : 1.0),
              boxShadow: !isDark && !selected
                  ? [BoxShadow(color: c.shadow.withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 1))]
                  : null,
            ),
            // Belgi yozuv ustida: tor ekranda uchta tugma sig'ishi uchun.
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[Icon(icon, size: 20, color: selected ? activeFg : c.ink), const SizedBox(height: 4)],
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: icon == null ? 19 : 16,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                        color: selected ? activeFg : c.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ekran pastiga yopishgan tugmalar paneli.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.child, this.border = true, this.padding});

  final Widget child;
  final bool border;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      decoration: BoxDecoration(
        color: c.bg,
        border: border ? Border(top: BorderSide(color: c.line)) : null,
      ),
      padding: padding ?? const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: SafeArea(
        top: false,
        child: ContentWidth(maxWidth: ContentWidth.form, child: child),
      ),
    );
  }
}
