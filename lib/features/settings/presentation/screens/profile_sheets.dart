import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../auth/domain/logic/auth_validation.dart';
import '../../domain/entities/dealer_settings.dart';
import '../bloc/settings_cubit.dart';

/// Pastdan chiqadigan oyna sarlavhasi va tutqichi.
class SheetHeader extends StatelessWidget {
  const SheetHeader(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 14),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Avtosalon nomi va hisobchi telefonini tahrirlash. Saqlansa — yangi sozlamalar qaytariladi.
class DealerEditSheet extends StatefulWidget {
  const DealerEditSheet({super.key, required this.initial, required this.fallbackName});

  final DealerSettings? initial;
  final String fallbackName;

  @override
  State<DealerEditSheet> createState() => _DealerEditSheetState();
}

class _DealerEditSheetState extends State<DealerEditSheet> {
  late final _name = TextEditingController(
    text: (widget.initial?.dealershipName.isNotEmpty ?? false) ? widget.initial!.dealershipName : widget.fallbackName,
  );
  late final _phone = TextEditingController(
    text: (widget.initial?.accountantPhone ?? '').isEmpty ? '+998 ' : formatPhoneNumber(widget.initial!.accountantPhone),
  );
  bool _saving = false;
  String? _nameError;
  String? _phoneError;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final name = _name.text.trim();
    final digits = cleanPhoneDigits(_phone.text);
    setState(() {
      _nameError = name.isEmpty ? 'Avtosalon nomini kiriting' : null;
      _phoneError = digits.isNotEmpty && digits.length != 9 ? 'Telefon raqamini to‘liq kiriting' : null;
      _error = null;
    });
    if (_nameError != null || _phoneError != null) return;
    setState(() => _saving = true);
    try {
      final saved = await context.read<SettingsCubit>().updateDealer(
        initial: widget.initial,
        dealershipName: name,
        accountantPhone: digits.isEmpty ? '' : formatPhoneNumber(_phone.text),
      );
      if (mounted) Navigator.pop(context, saved);
      return;
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Saqlanmadi. Qayta urinib ko‘ring');
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader('Avtosalon ma‘lumotlari'),
            LabeledField(
              label: 'Avtosalon nomi',
              controller: _name,
              capitalize: true,
              hint: 'Masalan: Avto Lux',
              maxLength: 80,
              errorText: _nameError,
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Hisobchi telefoni',
              controller: _phone,
              phone: true,
              phoneKeepPrefix: true,
              hint: '+998 90 123 45 67',
              errorText: _phoneError,
              helperText: 'Sotuv va to‘lov ma‘lumoti shu raqamga yuboriladi',
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ToneBanner(text: _error!, tone: Tone.bad, icon: Icons.info_outline_rounded),
            ],
            const SizedBox(height: 18),
            BigButton(label: 'Saqlash', icon: Icons.check_rounded, busy: _saving, busyLabel: 'Saqlanmoqda', onPressed: _save),
          ],
        ),
      ),
    );
  }
}

/// Yangi parol qo'yish: joriy PIN, yangi PIN va takrori. Muvaffaqiyatli bo'lsa — true.
class PasswordSheet extends StatefulWidget {
  const PasswordSheet({super.key});

  @override
  State<PasswordSheet> createState() => _PasswordSheetState();
}

class _PasswordSheetState extends State<PasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final c in [_current, _next, _repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final current = _current.text.trim();
    final next = _next.text.trim();
    final error = !RegExp(r'^\d{4}$').hasMatch(current)
        ? 'Joriy parol 4 xonali raqam'
        : validatePassword(next) ?? (next != _repeat.text.trim() ? 'Yangi parollar mos kelmadi' : null);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await context.read<SettingsCubit>().changePassword(oldPin: current, newPin: next);
      if (mounted) Navigator.pop(context, true);
      return;
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Xatolik yuz berdi. Qayta urinib ko‘ring');
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _pin(TextEditingController controller, String label, {bool autofocus = false}) => TextField(
    controller: controller,
    autofocus: autofocus,
    obscureText: true,
    keyboardType: TextInputType.number,
    maxLength: 4,
    enabled: !_saving,
    decoration: InputDecoration(labelText: label, hintText: '••••', counterText: ''),
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHeader('Parolni o‘zgartirish'),
            _pin(_current, 'Joriy parol', autofocus: true),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _pin(_next, 'Yangi parol')),
                const SizedBox(width: 12),
                Expanded(child: _pin(_repeat, 'Takrorlang')),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ToneBanner(text: _error!, tone: Tone.bad, icon: Icons.error_outline_rounded),
            ],
            const SizedBox(height: 18),
            BigButton(label: 'Saqlash', icon: Icons.check_rounded, busy: _saving, busyLabel: 'Saqlanmoqda', onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
