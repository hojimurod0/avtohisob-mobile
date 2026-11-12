import 'package:avtohisob/core/utils/format.dart';
import 'package:avtohisob/core/widgets/input_formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UzPhoneInputFormatter & Helpers', () {
    test('cleanPhoneDigits extracts 9 digits and removes 998 prefix', () {
      expect(cleanPhoneDigits('+998 94 009 03 56'), '940090356');
      expect(cleanPhoneDigits('940090356'), '940090356');
      expect(cleanPhoneDigits('+998 (90) 123-45-67'), '901234567');
      expect(cleanPhoneDigits(''), '');
    });

    test('formatPhoneNumber formats raw 9 digits with standard mask', () {
      expect(formatPhoneNumber('940090356'), '+998 94 009 03 56');
      expect(formatPhoneNumber('+998940090356'), '+998 94 009 03 56');
      expect(formatPhoneNumber(''), '');
    });

    test('UzPhoneInputFormatter formats keystrokes correctly', () {
      const formatter = UzPhoneInputFormatter();
      const input = TextEditingValue(text: '940090356');
      final output = formatter.formatEditUpdate(TextEditingValue.empty, input);
      expect(output.text, '+998 94 009 03 56');
      expect(output.selection.baseOffset, '+998 94 009 03 56'.length);
    });

    test('UzPhoneInputFormatter respects 9 digit maximum', () {
      const formatter = UzPhoneInputFormatter();
      const input = TextEditingValue(text: '94009035699999');
      final output = formatter.formatEditUpdate(TextEditingValue.empty, input);
      expect(output.text, '+998 94 009 03 56');
    });

    test('UzPhoneInputFormatter returns empty text when input is empty', () {
      const formatter = UzPhoneInputFormatter();
      const input = TextEditingValue(text: '');
      final output = formatter.formatEditUpdate(const TextEditingValue(text: '+998 9'), input);
      expect(output.text, '');
    });

    test('UzPhoneInputFormatter with keepPrefix keeps +998 prefix', () {
      const formatter = UzPhoneInputFormatter(keepPrefix: true);

      // Bo'sh kiritilganda avtomatik '+998 ' qaytaradi
      final emptyOut = formatter.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: ''));
      expect(emptyOut.text, '+998 ');
      expect(emptyOut.selection.baseOffset, 5);

      // Raqam terilganda prefiks bilan formatlaydi
      final typedOut = formatter.formatEditUpdate(const TextEditingValue(text: '+998 '), const TextEditingValue(text: '+998 9'));
      expect(typedOut.text, '+998 9');

      // Prefiks ichiga backspace bosilganda ham '+998 ' saqlanadi
      final backspaced = formatter.formatEditUpdate(const TextEditingValue(text: '+998 '), const TextEditingValue(text: '+998'));
      expect(backspaced.text, '+998 ');
      expect(backspaced.selection.baseOffset, 5);
    });
  });
}
