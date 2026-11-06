import 'package:flutter/services.dart';

import '../../domain/logic/passport_validation.dart';

/// Kiritishda: ID-karta raqami — dastlabki 2 belgi lotin harfi (katta), keyin 7 ta raqam ([cleanDocNumber]).
class DocNumberInputFormatter extends TextInputFormatter {
  const DocNumberInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = cleanDocNumber(newValue.text);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// JShShIR: faqat raqamlar, ko'pi bilan [pinflLength] ta.
class PinflInputFormatter extends TextInputFormatter {
  const PinflInputFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (text.length > pinflLength) text = text.substring(0, pinflLength);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
