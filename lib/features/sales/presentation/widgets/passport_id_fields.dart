import 'package:flutter/material.dart';

import '../../../../core/widgets/kit.dart';
import '../../domain/logic/passport_validation.dart';
import 'passport_input_formatters.dart';

/// Mijoz hujjati qo'lda kiritiladi: ID-karta raqami va JShShIR.
/// Telefonda pasport rasmi bilan birga, vebda rasm o'rniga ishlatiladi.
class PassportIdFields extends StatelessWidget {
  const PassportIdFields({
    super.key,
    required this.number,
    required this.pinfl,
    this.numberError,
    this.pinflError,
    this.onNumberChanged,
    this.onPinflChanged,
  });

  final TextEditingController number;
  final TextEditingController pinfl;
  final String? numberError;
  final String? pinflError;
  final ValueChanged<String>? onNumberChanged;
  final ValueChanged<String>? onPinflChanged;

  @override
  Widget build(BuildContext context) {
    final numberField = LabeledField(
      label: 'ID-karta raqami',
      controller: number,
      hint: 'AD1234567',
      maxLength: docNumberLength,
      formatters: const [DocNumberInputFormatter()],
      errorText: numberError,
      onChanged: onNumberChanged,
    );
    final pinflField = LabeledField(
      label: 'JShShIR',
      controller: pinfl,
      hint: '14 raqam',
      number: true,
      maxLength: pinflLength,
      formatters: const [PinflInputFormatter()],
      errorText: pinflError,
      onChanged: onPinflChanged,
    );
    return LayoutBuilder(
      builder: (context, box) {
        // Tor joyda (telefondagi oyna) — ustma-ust, raqam va yorliq qirqilmasin.
        if (box.maxWidth < 320) {
          return Column(mainAxisSize: MainAxisSize.min, children: [numberField, const SizedBox(height: 12), pinflField]);
        }
        // Ikkalasi bitta qatorda — forma kam joy oladi. JShShIR uzunroq, shuning uchun kengroq.
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 9, child: numberField),
            const SizedBox(width: 10),
            Expanded(flex: 11, child: pinflField),
          ],
        );
      },
    );
  }
}

/// Pasport raqami va JShShIR ni tahrirlash oynasi. Bekor qilinsa — null.
Future<(String, String)?> editPassportIds(BuildContext context, {required String number, required String pinfl}) =>
    showDialog<(String, String)>(context: context, builder: (_) => PassportIdsDialog(number: number, pinfl: pinfl));

class PassportIdsDialog extends StatefulWidget {
  const PassportIdsDialog({super.key, required this.number, required this.pinfl});

  final String number;
  final String pinfl;

  @override
  State<PassportIdsDialog> createState() => PassportIdsDialogState();
}

class PassportIdsDialogState extends State<PassportIdsDialog> {
  late final _number = TextEditingController(text: widget.number);
  late final _pinfl = TextEditingController(text: widget.pinfl);
  String? _numberError;
  String? _pinflError;

  @override
  void dispose() {
    _number.dispose();
    _pinfl.dispose();
    super.dispose();
  }

  void _save() {
    final number = _number.text.trim();
    final pinfl = _pinfl.text.trim();
    setState(() {
      _numberError = validateDocNumber(number);
      _pinflError = validatePinfl(pinfl);
    });
    if (_numberError == null && _pinflError == null) Navigator.pop(context, (number, pinfl));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pasport ma’lumotlari', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      content: SizedBox(
        width: 360,
        child: PassportIdFields(
          number: _number,
          pinfl: _pinfl,
          numberError: _numberError,
          pinflError: _pinflError,
          // Xato tuzatila boshlaganda o'chadi (keyingi "Saqlash" da qayta tekshiriladi).
          onNumberChanged: (_) {
            if (_numberError != null) setState(() => _numberError = null);
          },
          onPinflChanged: (_) {
            if (_pinflError != null) setState(() => _pinflError = null);
          },
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Bekor')),
        FilledButton(onPressed: _save, child: const Text('Saqlash')),
      ],
    );
  }
}
