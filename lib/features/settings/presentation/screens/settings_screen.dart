import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_info.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../bloc/settings_cubit.dart';
import 'account_phone_card.dart';
import 'change_password_dialog.dart';
import 'setting_widgets.dart';
import 'notification_settings_card.dart';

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
                        const AccountPhoneCard(),
                        const SizedBox(height: 24),

                        const GroupTitle('Xavfsizlik'),
                        Panel(
                          radius: 18,
                          padding: EdgeInsets.zero,
                          child: SettingTile(
                            icon: Icons.lock_outline_rounded,
                            title: 'Parolni o‘zgartirish',
                            subtitle: 'Ilovaga kirish 4 xonali PIN kodini yangilash',
                            onTap: () => _changePassword(context),
                          ),
                        ),
                        const SizedBox(height: 24),

                        const GroupTitle('Bildirishnomalar'),
                        const NotificationSettingsCard(),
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
    builder: (_) => BlocProvider.value(value: settingsCubit, child: const ChangePasswordDialog()),
  );
  if (changed == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Parol muvaffaqiyatli o‘zgartirildi ✅', style: TextStyle(color: context.colors.onOk)),
        backgroundColor: context.colors.ok,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
