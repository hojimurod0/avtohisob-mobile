import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/app_failure.dart';
import '../../../auth/domain/logic/auth_validation.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';
import '../bloc/settings_cubit.dart';

class ChangePasswordDialog extends StatefulWidget {
  const ChangePasswordDialog({super.key});

  @override
  State<ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();

  final _focusCurrent = FocusNode();
  final _focusNext = FocusNode();
  final _focusRepeat = FocusNode();

  bool _obscureCurrent = true;
  bool _obscureNext = true;
  bool _obscureRepeat = true;

  bool _saving = false;
  String? _serverError;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    _focusCurrent.dispose();
    _focusNext.dispose();
    _focusRepeat.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _saving = true;
      _serverError = null;
    });

    try {
      await context.read<SettingsCubit>().changePassword(oldPin: _current.text.trim(), newPin: _next.text.trim());
      if (mounted) {
        Navigator.pop(context, true);
      }
    } on AppFailure catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _serverError = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _serverError = 'Xatolik yuz berdi. Qayta urinib ko‘ring.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      actionsPadding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
            child: Icon(Icons.lock_reset_rounded, color: c.accent, size: 22),
          ),
          const SizedBox(width: 12),
          Text(
            'Parolni o‘zgartirish',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _current,
                focusNode: _focusCurrent,
                enabled: !_saving,
                obscureText: _obscureCurrent,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _focusNext.requestFocus(),
                decoration: InputDecoration(
                  labelText: 'Joriy parol',
                  prefixIcon: const Icon(Icons.key_rounded, size: 20),
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(_obscureCurrent ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    onPressed: () => setState(() => _obscureCurrent = !_obscureCurrent),
                  ),
                ),
                validator: (v) => RegExp(r'^\d{4}$').hasMatch(v ?? '') ? null : 'Joriy PIN 4 xonali raqam',
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _next,
                focusNode: _focusNext,
                enabled: !_saving,
                obscureText: _obscureNext,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textInputAction: TextInputAction.next,
                onFieldSubmitted: (_) => _focusRepeat.requestFocus(),
                decoration: InputDecoration(
                  labelText: 'Yangi parol (4 xonali PIN)',
                  prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(_obscureNext ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    onPressed: () => setState(() => _obscureNext = !_obscureNext),
                  ),
                ),
                validator: validatePassword,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _repeat,
                focusNode: _focusRepeat,
                enabled: !_saving,
                obscureText: _obscureRepeat,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Yangi parol (takrorlang)',
                  prefixIcon: const Icon(Icons.check_circle_outline_rounded, size: 20),
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(_obscureRepeat ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20),
                    onPressed: () => setState(() => _obscureRepeat = !_obscureRepeat),
                  ),
                ),
                validator: (v) => v == _next.text ? null : 'Parollar mos kelmadi',
              ),
              if (_serverError != null) ...[
                const SizedBox(height: 12),
                ToneBanner(text: _serverError!, tone: Tone.bad, icon: Icons.error_outline_rounded),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: const Text('Bekor qilish')),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Saqlash'),
        ),
      ],
    );
  }
}
