import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../utils/format.dart';
import '../theme/app_theme.dart';
import './responsive.dart';
import './top_toast.dart';
import './motion.dart';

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
            ? _BusyLabel(busyLabel ?? label)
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
                    child: _ButtonShimmer(color: foreground),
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
class _BusyLabel extends StatefulWidget {
  const _BusyLabel(this.text);

  final String text;

  @override
  State<_BusyLabel> createState() => _BusyLabelState();
}

class _BusyLabelState extends State<_BusyLabel> with SingleTickerProviderStateMixin {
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
class _ButtonShimmer extends StatefulWidget {
  const _ButtonShimmer({required this.color});

  final Color color;

  @override
  State<_ButtonShimmer> createState() => _ButtonShimmerState();
}

class _ButtonShimmerState extends State<_ButtonShimmer> with SingleTickerProviderStateMixin {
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

/// AvtoSavdo logosi: ko'k kvadrat ichida oq "AS" (yorug' va qorong'i rejimda bir xil).
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 32});

  static const asset = 'assets/icon/logo_mark.png';

  final double size;

  @override
  Widget build(BuildContext context) =>
      Image.asset(asset, width: size, height: size, filterQuality: FilterQuality.medium, semanticLabel: 'AvtoSavdo');
}

/// Ilova belgisi va nomi: bosh sahifalarning eng tepasida.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        const AppLogo(size: 30),
        const SizedBox(width: 10),
        Text.rich(
          TextSpan(
            text: 'Avto',
            children: [
              TextSpan(
                text: 'Savdo',
                style: TextStyle(fontWeight: FontWeight.w700, color: c.accent),
              ),
            ],
          ),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: c.ink, letterSpacing: -0.3),
        ),
      ],
    );
  }
}

/// Bosh sahifadagi katta sarlavha (Mashinalarim, Mijozlar...).
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.subtitle, this.trailing, this.leading, this.showBrand = false});

  final String title;
  final Widget? subtitle;
  final Widget? trailing;

  /// Sarlavha chapidagi tugma (masalan, ☰ menyu yoki orqaga).
  final Widget? leading;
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
                  if (leading != null) ...[leading!, const SizedBox(width: 8)],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.5),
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
          boxShadow: [BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: 0.035), blurRadius: 10, offset: const Offset(0, 2))],
        ),
        child: content,
      );
    }
    return content;
  }
}

/// Rangli xabar qatori (sariq, qizg'ish yoki yashil).
enum Tone { ok, warn, bad }

class ToneBanner extends StatelessWidget {
  const ToneBanner({super.key, required this.text, required this.tone, this.icon, this.onTap, this.trailing});

  final String text;
  final Tone tone;
  final IconData? icon;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (bg, ink) = switch (tone) {
      Tone.ok => (c.okBg, c.okInk),
      Tone.warn => (c.warnBg, c.warnInk),
      Tone.bad => (c.badBg, c.badInk),
    };
    return Panel(
      color: bg,
      border: false,
      radius: 18,
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, color: ink, size: 22), const SizedBox(width: 12)],
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
            ),
          ),
          ?trailing,
          if (onTap != null && trailing == null) Icon(Icons.chevron_right_rounded, color: ink, size: 20),
        ],
      ),
    );
  }
}

/// Karta ichidagi "nom — qiymat" qatori, orasida chiziq.
class KeyValueList extends StatelessWidget {
  const KeyValueList({super.key, required this.rows, this.rowHeight = 62, this.valueSize = 18});

  final List<(String, String)> rows;
  final double rowHeight;
  final double valueSize;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              constraints: BoxConstraints(minHeight: rowHeight),
              decoration: BoxDecoration(
                border: i == rows.length - 1 ? null : Border(bottom: BorderSide(color: c.divider)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(rows[i].$1, style: TextStyle(fontSize: 15, color: c.muted)),
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      flex: 5,
                      fit: FlexFit.loose,
                      child: Text(
                        rows[i].$2,
                        textAlign: TextAlign.end,
                        style: TextStyle(
                          fontSize: valueSize,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Yorliq + katta kiritish maydoni.
class LabeledField extends StatelessWidget {
  const LabeledField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.money = false,
    this.number = false,
    this.decimal = false,
    this.phone = false,
    this.phoneKeepPrefix = false,
    this.big = false,
    this.autofocus = false,
    this.onChanged,
    this.capitalize = false,
    this.focused = false,
    this.errorText,
    this.helperText,
    this.required = false,
    this.uppercase = false,
    this.maxLength,
    this.floatingLabelBehavior = FloatingLabelBehavior.always,
    this.formatters = const [],
  });

  final String label;

  /// Qo'shimcha kiritish qoidalari (masalan, ID-karta raqami).
  final List<TextInputFormatter> formatters;
  final TextEditingController controller;
  final FloatingLabelBehavior floatingLabelBehavior;

  /// Maydon ostidagi xato (qizil) va izoh (kulrang) matni.
  final String? errorText;
  final String? helperText;

  /// Yorliq yonida "*" belgisi.
  final bool required;
  final bool uppercase;
  final int? maxLength;
  final String? hint;
  final bool money;
  final bool number;
  final bool decimal;
  final bool phone;
  final bool phoneKeepPrefix;
  final bool big;
  final bool autofocus;
  final bool capitalize;
  final bool focused;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    // Xato paydo bo'lganda maydon bir silkinadi — qaysi joyni to'g'rilash kerakligi darhol ko'rinadi.
    return Shake(active: errorText != null, child: _field(c));
  }

  Widget _field(AppColors c) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      onChanged: onChanged,
      maxLength: maxLength,
      textCapitalization: uppercase
          ? TextCapitalization.characters
          : capitalize
          ? TextCapitalization.words
          : TextCapitalization.none,
      keyboardType: money || number
          ? TextInputType.number
          : decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : phone
          ? TextInputType.phone
          : TextInputType.text,
      inputFormatters: [
        if (money) MoneyInputFormatter(),
        if (number) FilteringTextInputFormatter.digitsOnly,
        if (decimal) FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        if (phone) UzPhoneInputFormatter(keepPrefix: phoneKeepPrefix),
        if (uppercase) const _UpperCaseFormatter(),
        ...formatters,
      ],
      style: TextStyle(
        fontSize: big ? 24 : (money ? 18 : 16),
        fontWeight: big || money ? FontWeight.w700 : FontWeight.w500,
        color: c.ink,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
      decoration: InputDecoration(
        labelText: required ? '$label *' : label,
        floatingLabelBehavior: floatingLabelBehavior,
        labelStyle: TextStyle(color: c.muted, fontSize: 15, fontWeight: FontWeight.w500),
        floatingLabelStyle: TextStyle(color: errorText != null ? c.bad : c.accent, fontSize: 13, fontWeight: FontWeight.w600),
        hintText: hint,
        hintStyle: TextStyle(color: c.icon.withValues(alpha: 0.6), fontSize: 14),
        errorText: errorText,
        helperText: helperText,
        counterText: '',
        errorStyle: TextStyle(fontSize: 13, color: c.bad, fontWeight: FontWeight.w500),
        helperStyle: TextStyle(fontSize: 13, color: c.muted),
        helperMaxLines: 2,
        errorMaxLines: 2,
        contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: big ? 15 : 13),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: focused && errorText == null ? c.accent : c.line, width: focused ? 1.5 : 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: errorText != null ? c.bad : c.accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.bad, width: 1.2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c.bad, width: 1.5),
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  const _UpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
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
                  ? [BoxShadow(color: const Color(0xFF0F172A).withValues(alpha: 0.03), blurRadius: 6, offset: const Offset(0, 1))]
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

/// Muvaffaqiyat ekrani: katta belgi, sarlavha, matn va tafsilotlar.
class SuccessBody extends StatelessWidget {
  const SuccessBody({super.key, required this.title, required this.message, required this.rows, this.footer});

  final String title;
  final Widget message;
  final List<(String, String)> rows;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 24),
      child: Column(
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Icon(Icons.check_rounded, size: 64, color: c.onAccent),
          ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: -0.6),
          ),
          const SizedBox(height: 18),
          DefaultTextStyle.merge(textAlign: TextAlign.center, child: message),
          const SizedBox(height: 26),
          KeyValueList(rows: rows),
          if (footer != null) ...[const SizedBox(height: 18), footer!],
        ],
      ),
    );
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

class EmptyHint extends StatelessWidget {
  const EmptyHint({super.key, required this.icon, required this.title, this.message, this.action});

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 56, color: c.icon.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: c.muted, height: 1.4),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: c.line),
    );
    return TextField(
      onChanged: onChanged,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Padding(
          padding: const EdgeInsets.only(left: 14, right: 8),
          child: Icon(Icons.search_rounded, color: c.icon, size: 20),
        ),
        enabledBorder: border,
        border: border,
        contentPadding: const EdgeInsets.symmetric(vertical: 13),
      ),
    );
  }
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final c = context.colors;
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
      content: Text(message, style: TextStyle(fontSize: 15, color: c.muted, height: 1.4)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Yo‘q', style: TextStyle(fontSize: 15, color: c.ink)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: destructive ? c.badge : c.accent),
          onPressed: () => Navigator.pop(context, true),
          child: Text(confirmLabel, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Qisqa xabar — ekran tepasidan tushadi ([TopToast]). Overlay bo'lmasa (testlarda) — oddiy SnackBar.
void showMessage(ScaffoldMessengerState messenger, String text, {bool error = false}) {
  // Xabar 3 soniyada yo'qoladi.
  const duration = Duration(seconds: 3);
  if (TopToast.show(text, error: error, duration: duration)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: duration, backgroundColor: error ? const Color(0xFF9A3608) : null));
}
