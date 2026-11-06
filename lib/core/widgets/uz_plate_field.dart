import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// O‘zbekiston davlat avtoraqami — haqiqiy raqam ko‘rinishida:
///
///   ┌────┬──────────────────┬────┐
///   │ 01 │ 123 ABC          │ 🇺🇿 │   yuridik shaxs: 01 123 ABC
///   │    │ A 123 BC         │ UZ │   jismoniy shaxs: 01 A 123 BC
///   └────┴──────────────────┴────┘
///
/// Chapda hudud kodi (2 raqam), o‘ngda asosiy qism. Asosiy qismning formati birinchi
/// belgidan aniqlanadi: harf → "A 123 BC", raqam → "123 ABC". Har joyda faqat mos belgi
/// (raqam yoki harf) qabul qilinadi, bo‘shliqlar avtomatik qo‘yiladi.
/// [controller] ga "01 A 123 BC" ko‘rinishidagi to‘liq raqam yoziladi.
class UzPlateField extends StatefulWidget {
  const UzPlateField({
    super.key,
    required this.controller,
    this.label = 'Davlat raqami',
    this.errorText,
    this.onChanged,
    this.required = true,
  });

  final TextEditingController controller;
  final String label;
  final String? errorText;
  final ValueChanged<String>? onChanged;
  final bool required;

  @override
  State<UzPlateField> createState() => _UzPlateFieldState();
}

class _UzPlateFieldState extends State<UzPlateField> {
  final _region = TextEditingController();
  final _main = TextEditingController();
  final _regionFocus = FocusNode();
  final _mainFocus = FocusNode();
  bool _syncing = false;

  @override
  void initState() {
    super.initState();
    _parse(widget.controller.text);
    widget.controller.addListener(_onParentChanged);
    _main.addListener(() => setState(() {})); // klaviatura turi keyingi belgiga qarab o'zgaradi
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onParentChanged);
    _region.dispose();
    _main.dispose();
    _regionFocus.dispose();
    _mainFocus.dispose();
    super.dispose();
  }

  void _onParentChanged() {
    if (_syncing) return;
    if (widget.controller.text.trim() != _combined()) _parse(widget.controller.text);
  }

  void _parse(String text) {
    final clean = text.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase();
    final region = RegExp(r'^\d{0,2}').stringMatch(clean) ?? '';
    _region.text = region;
    _main.text = UzPlateMainFormatter.format(clean.substring(region.length));
  }

  String _combined() => [_region.text, _main.text].where((p) => p.isNotEmpty).join(' ').trim();

  void _sync() {
    _syncing = true;
    final value = _combined();
    widget.controller.text = value;
    widget.onChanged?.call(value);
    _syncing = false;
  }

  /// Keyingi kutilayotgan belgi turi: raqam yoki harf (klaviatura shunga moslanadi).
  TextInputType get _mainKeyboard {
    final raw = _main.text.replaceAll(' ', '');
    if (raw.isEmpty) return TextInputType.visiblePassword; // harf ham, raqam ham bo'lishi mumkin
    final person = RegExp(r'^[A-Z]').hasMatch(raw);
    final wantsDigit = person ? (raw.isNotEmpty && raw.length < 4) : raw.length < 3;
    return wantsDigit ? TextInputType.number : TextInputType.text;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasError = widget.errorText != null;

    final plateBg = isDark ? c.card : Colors.white;
    final plateInk = isDark ? c.ink : const Color(0xFF111111);
    final plateBorderColor = hasError ? c.bad : (isDark ? c.line : const Color(0xFF111111));
    final plateDividerColor = isDark ? c.line : const Color(0xFF111111);
    final cursorColor = isDark ? c.accent : const Color(0xFF111111);

    final plateTextStyle = TextStyle(
      fontSize: 30,
      height: 1.1,
      fontWeight: FontWeight.w800,
      color: plateInk,
      letterSpacing: 1.5,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final hintStyle = plateTextStyle.copyWith(color: plateInk.withValues(alpha: isDark ? 0.35 : 0.22));
    const noBorder = InputDecoration(
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
      filled: false,
      isDense: true,
      counterText: '',
      contentPadding: EdgeInsets.zero,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: widget.label,
            children: [
              if (widget.required)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: c.bad),
                ),
            ],
          ),
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
        ),
        const SizedBox(height: 8),
        Container(
          height: 64,
          decoration: BoxDecoration(
            color: plateBg,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: plateBorderColor, width: isDark ? 1.5 : 2.5),
            boxShadow: isDark ? null : [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 6, offset: const Offset(0, 2))],
          ),
          child: Row(
            children: [
              // Hudud kodi
              SizedBox(
                width: 62,
                child: TextField(
                  controller: _region,
                  focusNode: _regionFocus,
                  maxLength: 2,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: plateTextStyle.copyWith(fontSize: 26),
                  cursorColor: cursorColor,
                  decoration: noBorder.copyWith(hintText: '01', hintStyle: hintStyle.copyWith(fontSize: 26)),
                  onChanged: (v) {
                    _sync();
                    if (v.length == 2) _mainFocus.requestFocus();
                  },
                ),
              ),
              Container(width: isDark ? 1.5 : 2.5, color: plateDividerColor),
              // Asosiy qism
              Expanded(
                child: Focus(
                  onKeyEvent: (node, event) {
                    // Bo'sh maydonda "orqaga" — hudud kodiga qaytadi.
                    if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.backspace && _main.text.isEmpty) {
                      _regionFocus.requestFocus();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: TextField(
                      controller: _main,
                      focusNode: _mainFocus,
                      keyboardType: _mainKeyboard,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      enableSuggestions: false,
                      inputFormatters: [UzPlateMainFormatter()],
                      style: plateTextStyle,
                      cursorColor: cursorColor,
                      decoration: noBorder.copyWith(hintText: 'A 123 BC', hintStyle: hintStyle),
                      onChanged: (_) => _sync(),
                    ),
                  ),
                ),
              ),
              // Bayroq va UZ
              Padding(
                padding: const EdgeInsets.only(right: 10, left: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: const SizedBox(
                        width: 24,
                        height: 15,
                        child: Column(
                          children: [
                            Expanded(child: ColoredBox(color: Color(0xFF0099B5))),
                            SizedBox(height: 1, child: ColoredBox(color: Color(0xFFCE1126))),
                            Expanded(child: ColoredBox(color: Colors.white)),
                            SizedBox(height: 1, child: ColoredBox(color: Color(0xFFCE1126))),
                            Expanded(child: ColoredBox(color: Color(0xFF1EB53A))),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'UZ',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Color(0xFF0099B5), letterSpacing: 0.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.errorText ?? 'Masalan: 01 A 123 BC yoki 01 123 ABC',
          style: TextStyle(fontSize: 13, fontWeight: hasError ? FontWeight.w500 : FontWeight.w400, color: hasError ? c.bad : c.muted),
        ),
      ],
    );
  }
}

/// Asosiy qism maskasi: "A 123 BC" (harf bilan boshlansa) yoki "123 ABC" (raqam bilan).
/// Mos kelmaydigan belgi qabul qilinmaydi.
class UzPlateMainFormatter extends TextInputFormatter {
  /// Toza belgilardan formatlangan matn.
  static String format(String raw) {
    final chars = raw.replaceAll(RegExp(r'[^0-9A-Za-z]'), '').toUpperCase().split('');
    if (chars.isEmpty) return '';
    final isLetter = RegExp(r'[A-Z]');
    final isDigit = RegExp(r'[0-9]');
    final person = isLetter.hasMatch(chars.first);
    // Har bir o'rindagi kerakli belgi: L=harf, D=raqam.
    final pattern = person ? 'LDDDLL' : 'DDDLLL';
    final out = StringBuffer();
    var i = 0;
    for (final ch in chars) {
      if (i >= pattern.length) break;
      final want = pattern[i];
      if ((want == 'L' && !isLetter.hasMatch(ch)) || (want == 'D' && !isDigit.hasMatch(ch))) continue;
      final gap = person ? (i == 1 || i == 4) : i == 3;
      if (gap) out.write(' ');
      out.write(ch);
      i++;
    }
    return out.toString();
  }

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    // O'chirishda bo'shliq ustida turib qolmasligi uchun: oxirgi bo'shliq ham olib tashlanadi.
    final text = format(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
