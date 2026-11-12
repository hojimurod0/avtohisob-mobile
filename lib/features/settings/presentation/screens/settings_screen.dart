import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/error/app_failure.dart';
import '../../../auth/domain/logic/auth_validation.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../../core/services/voice_service.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../reminders/presentation/bloc/reminder_cubit.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../bloc/settings_cubit.dart';

/// Foydalanuvchi sozlamalari ekrani:
/// - Foydalanuvchi hisobi (telefon raqami)
/// - Xavfsizlik: Parolni o'zgartirish
/// - Bildirishnomalar: kunlik to'lov eslatmasi
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SettingsCubit(
        getSettings: context.read(),
        updateSettings: context.read(),
        changePassword: context.read(),
      ),
      child: const _SettingsView(),
    );
  }
}

class _SettingsView extends StatelessWidget {
  const _SettingsView();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const ScreenHeader(title: 'Sozlamalar'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                children: [
                  ContentWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _AccountPhoneCard(),
                        const SizedBox(height: 24),

                        const _GroupTitle('Xavfsizlik'),
                        Panel(
                          radius: 18,
                          padding: EdgeInsets.zero,
                          child: _SettingTile(
                            icon: Icons.lock_outline_rounded,
                            title: 'Parolni o‘zgartirish',
                            subtitle: 'Ilovaga kirish 4 xonali PIN kodini yangilash',
                            onTap: () => _changePassword(context),
                          ),
                        ),
                        const SizedBox(height: 24),

                        const _GroupTitle('Bildirishnomalar'),
                        const _NotificationSettingsCard(),
                        const SizedBox(height: 24),

                        SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: () => _logout(context),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.bad,
                              side: BorderSide(color: c.bad.withValues(alpha: 0.4)),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.logout_rounded, size: 20),
                            label: const Text('Tizimdan chiqish', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                          ),
                        ),
                        const SizedBox(height: 28),

                        Center(
                          child: Column(
                            children: [
                              Text(
                                'AvtoHisob',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink, letterSpacing: 0.3),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Versiya ${AppInfo.version} · Dilerlik boshqaruv tizimi',
                                style: TextStyle(fontSize: 12, color: c.muted),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Yuqoridagi hisob kartasi: foydalanuvchining telefon raqami.
class _AccountPhoneCard extends StatefulWidget {
  const _AccountPhoneCard();

  @override
  State<_AccountPhoneCard> createState() => _AccountPhoneCardState();
}

class _AccountPhoneCardState extends State<_AccountPhoneCard> {
  late final Future<String?> _phone = context.read<AuthBloc>().loadSavedPhone();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.hero,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: c.accent,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.4), blurRadius: 10, offset: const Offset(0, 3))],
            ),
            child: Icon(Icons.person_rounded, color: c.onAccent, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Foydalanuvchi hisobi',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.heroMuted, letterSpacing: 0.2),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: c.okBg.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(6)),
                      child: Text(
                        'FAOL',
                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: c.heroUp),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                FutureBuilder<String?>(
                  future: _phone,
                  builder: (_, snap) {
                    final raw = snap.data ?? '';
                    final formatted = raw.isEmpty ? 'AvtoHisob hisobi' : formatPhoneNumber(raw);
                    return Text(
                      formatted,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.onHero, letterSpacing: 0.3),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _logout(BuildContext context) async {
  final ok = await confirmAction(
    context,
    title: 'Tizimdan chiqish',
    message: 'Haqiqatan ham hisobdan chiqmoqchimisiz?',
    confirmLabel: 'Chiqish',
    destructive: true,
  );
  if (ok && context.mounted) context.read<AuthBloc>().add(const AuthLogoutRequested());
}

Future<void> _changePassword(BuildContext context) async {
  final settingsCubit = context.read<SettingsCubit>();
  final changed = await showDialog<bool>(
    context: context,
    builder: (_) => BlocProvider.value(value: settingsCubit, child: const _ChangePasswordDialog()),
  );
  if (changed == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Parol muvaffaqiyatli o‘zgartirildi ✅'),
        backgroundColor: Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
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

class _SettingTile extends StatelessWidget {
  const _SettingTile({required this.icon, required this.title, required this.subtitle, required this.onTap});

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: c.accent, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right_rounded, color: c.icon, size: 22),
          ],
        ),
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: context.colors.muted),
    ),
  );
}

/// Bildirishnomalar: kunlik to'lov eslatmasi, vaqti, ovoz bilan aytish va sinab ko'rish.
class _NotificationSettingsCard extends StatefulWidget {
  const _NotificationSettingsCard();

  @override
  State<_NotificationSettingsCard> createState() => _NotificationSettingsCardState();
}

class _NotificationSettingsCardState extends State<_NotificationSettingsCard> {
  Future<void> _pickTime(BuildContext context, ReminderCubit cubit) async {
    final s = cubit.state.settings;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: s.hour, minute: s.minute),
      helpText: 'Eslatma vaqti',
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked != null) await cubit.setTime(picked.hour, picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cubit = context.read<ReminderCubit>();
    final state = context.watch<ReminderCubit>().state;
    final s = state.settings;
    final voice = context.read<VoiceService>();

    ButtonStyle outlined() => OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      minimumSize: const Size(0, 48),
      foregroundColor: c.ink,
      side: BorderSide(color: c.field),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );

    return Panel(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(color: s.enabled ? c.okBg : c.track, borderRadius: BorderRadius.circular(12)),
                child: Icon(
                  s.enabled ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                  color: s.enabled ? c.okInk : c.icon,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'To‘lov eslatmalari',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      s.enabled ? 'Har kuni ${s.timeLabel} da xabar keladi' : 'O‘chirilgan',
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                  ],
                ),
              ),
              Switch(value: s.enabled, activeThumbColor: c.accent, onChanged: cubit.setEnabled),
            ],
          ),
          if (s.enabled) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: c.divider),
            const SizedBox(height: 10),
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: voice.enabled ? c.okBg : c.track, borderRadius: BorderRadius.circular(12)),
                  child: Icon(
                    voice.enabled ? Icons.record_voice_over_rounded : Icons.voice_over_off_rounded,
                    color: voice.enabled ? c.okInk : c.icon,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ovoz bilan aytish',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink),
                      ),
                      Text('Xabarni ovoz chiqarib o‘qiydi', style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ),
                Switch(
                  value: voice.enabled,
                  activeThumbColor: c.accent,
                  onChanged: (val) {
                    setState(() => voice.enabled = val);
                    if (val) voice.speak('Ovozli bildirishnomalar yoqildi');
                  },
                ),
              ],
            ),
            if (state.permissionDenied) ...[
              const SizedBox(height: 12),
              ToneBanner(
                text: 'Telefon bildirishnomalariga ruxsat berilmagan.',
                tone: Tone.warn,
                icon: Icons.info_outline_rounded,
                trailing: TextButton(onPressed: cubit.requestPermission, child: const Text('Ruxsat')),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              state.scheduled > 0 ? '${state.scheduled} ta to‘lov eslatmasi rejalashtirilgan' : 'Hozircha rejalashtirilgan to‘lovlar yo‘q',
              style: TextStyle(fontSize: 12.5, color: c.muted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _pickTime(context, cubit),
                    style: outlined(),
                    icon: const Icon(Icons.schedule_rounded),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Vaqt: ${s.timeLabel}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: cubit.test,
                    style: outlined(),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text('Sinab ko‘rish', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
