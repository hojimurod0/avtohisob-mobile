import 'package:flutter/services.dart';

import '../utils/format.dart';

class MoneyInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();
    if (digits.length > 13) digits = digits.substring(0, 13);
    final text = formatMoneyPlain(int.parse(digits));
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// Faqat 9 ta raqam ("+998" maydon oldida doimiy yozilgan). To'liq raqam qo'yilsa ("+998 94 …") 998 olib tashlanadi.
class UzLocalPhoneInputFormatter extends TextInputFormatter {
  const UzLocalPhoneInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 9 && digits.startsWith('998')) digits = digits.substring(3);
    if (digits.length > 9) digits = digits.substring(0, 9);
    final text = formatLocalPhone(digits);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class UzPhoneInputFormatter extends TextInputFormatter {
  const UzPhoneInputFormatter({this.keepPrefix = false});

  final bool keepPrefix;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (keepPrefix && oldValue.text == '+998 ' && newValue.text.length < oldValue.text.length) {
      return const TextEditingValue(text: '+998 ', selection: TextSelection.collapsed(offset: 5));
    }

    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    while (digits.startsWith('998') && digits.length > 9) {
      digits = digits.substring(3);
    }
    if (digits.startsWith('998')) {
      digits = digits.substring(3);
    }
    if (digits.length > 9) {
      digits = digits.substring(0, 9);
    }

    if (digits.isEmpty) {
      if (keepPrefix) {
        return const TextEditingValue(text: '+998 ', selection: TextSelection.collapsed(offset: 5));
      }
      return const TextEditingValue(text: '', selection: TextSelection.collapsed(offset: 0));
    }

    final buffer = StringBuffer('+998');
    for (var i = 0; i < digits.length; i++) {
      if (i == 0 || i == 2 || i == 5 || i == 7) {
        buffer.write(' ');
      }
      buffer.write(digits[i]);
    }
    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

