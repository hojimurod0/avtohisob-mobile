import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';
import './input_formatters.dart';
import './motion.dart';
import 'kit.dart';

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
        if (uppercase) const UpperCaseFormatter(),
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
          borderSide: BorderSide(color: focused && errorText == null ? c.accent : c.inputLine, width: focused ? 1.5 : 1),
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

class UpperCaseFormatter extends TextInputFormatter {
  const UpperCaseFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) =>
      newValue.copyWith(text: newValue.text.toUpperCase());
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
      borderSide: BorderSide(color: c.inputLine),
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
