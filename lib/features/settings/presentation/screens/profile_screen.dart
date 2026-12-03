import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../domain/entities/dealer_settings.dart';
import '../bloc/settings_cubit.dart';
import 'profile_cards.dart';
import 'profile_sheets.dart';
import '../../../auth/presentation/user_access.dart';
import '../../../staff/presentation/screens/staff_screen.dart';

/// Profil (pastki menyuning 4-bo'limi):
/// - tepada avtosalon nomi va qalamcha (bosilsa — nom va hisobchi telefoni tahrirlanadi);
/// - sozlamalar: parolni o'zgartirish (oyna) va qorong'i rejim (o'chirib-yoqgich);
/// - eng pastda tizimdan chiqish.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => SettingsCubit(
        getSettings: context.read(),
        updateSettings: context.read(),
        changePassword: context.read(),
        loadRemote: context.isOwner,
      )..load(),
      child: const _ProfileView(),
    );
  }
}

class _ProfileView extends StatelessWidget {
  const _ProfileView();

  Future<void> _refresh(BuildContext context) async {
    await context.read<SettingsCubit>().load();
    if (!context.mounted) return;
    final name = context.read<SettingsCubit>().state.settings?.dealershipName.trim() ?? '';
    if (name.isNotEmpty) {
      context.read<AuthBloc>().add(AuthDealershipRenamed(name));
    }
  }

  Future<void> _editDealer(BuildContext context) async {
    final user = context.read<AuthBloc>().state.user;
    final settingsCubit = context.read<SettingsCubit>();
    final saved = await showModalBottomSheet<DealerSettings>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => BlocProvider.value(
        value: settingsCubit,
        child: DealerEditSheet(initial: settingsCubit.state.settings, fallbackName: user?.dealershipName ?? ''),
      ),
    );
    if (saved == null || !context.mounted) return;
    context.read<AuthBloc>().add(AuthDealershipRenamed(saved.dealershipName));
    showMessage(ScaffoldMessenger.of(context), 'Ma‘lumotlar saqlandi');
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
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => BlocProvider.value(value: settingsCubit, child: const PasswordSheet()),
    );
    if (changed == true && context.mounted) showMessage(ScaffoldMessenger.of(context), 'Parol o‘zgartirildi');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final owner = context.isOwner;
    return BlocListener<SettingsCubit, SettingsState>(
      listenWhen: (a, b) => a.settings?.dealershipName != b.settings?.dealershipName,
      listener: (context, state) {
        final name = state.settings?.dealershipName.trim() ?? '';
        if (name.isNotEmpty) context.read<AuthBloc>().add(AuthDealershipRenamed(name));
      },
      child: Column(
        children: [
          // Sarlavha: o'ngda — tizimdan chiqish.
          PageTitle(
            title: 'Profil',
            trailing: IconButton(
              tooltip: 'Tizimdan chiqish',
              onPressed: () => _logout(context),
              style: IconButton.styleFrom(backgroundColor: c.badBg, foregroundColor: c.bad),
              icon: const Icon(Icons.logout_rounded, size: 20),
            ),
          ),
          Expanded(
            child: AppRefresh(
              onRefresh: () => _refresh(context),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  ContentWidth(
                    maxWidth: ContentWidth.form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Avtosalon: nomi va qisqa holat (telefon ko'rsatilmaydi). Qalamcha — tahrirlash.
                        AccountCard(onEdit: owner ? () => _editDealer(context) : null),
                        if (owner) ...[
                          const GroupLabel('Jamoa'),
                          StaffEntryCard(
                            onOpen: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StaffScreen())),
                          ),
                        ],
                        const GroupLabel('Xavfsizlik'),
                        PasswordCard(onChange: () => _changePassword(context)),
                        const GroupLabel('Ko‘rinish'),
                        const ThemePicker(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Versiya — ekranning eng pastida doim ko'rinadi.
          Padding(
            padding: const EdgeInsets.only(top: 6, bottom: 10),
            child: Text('AvtoHisob · versiya ${AppInfo.version}', style: TextStyle(fontSize: 12, color: c.muted)),
          ),
        ],
      ),
    );
  }
}

