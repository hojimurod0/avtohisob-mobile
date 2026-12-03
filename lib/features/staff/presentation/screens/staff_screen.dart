import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../domain/entities/staff_member.dart';
import '../bloc/staff_cubit.dart';
import 'staff_sheets.dart';

/// Xodimlar (faqat egasi, Profil → Xodimlar): qo'shish, tahrirlash, PIN tiklash, bloklash/faollashtirish.
class StaffScreen extends StatelessWidget {
  const StaffScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(create: (context) => StaffCubit(context.read())..load(), child: const _StaffView());
  }
}

class _StaffView extends StatelessWidget {
  const _StaffView();

  Future<void> _report(BuildContext context, Future<String?> action, String success) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await action;
    showMessage(messenger, error ?? success, error: error != null);
  }

  Future<void> _add(BuildContext context) async {
    final cubit = context.read<StaffCubit>();
    final input = await showStaffSheet(context);
    if (input == null || !context.mounted) return;
    await _report(context, cubit.add(name: input.name, phone: input.phone, pin: input.pin, position: input.position), 'Xodim qo‘shildi');
  }

  Future<void> _edit(BuildContext context, StaffMember m) async {
    final cubit = context.read<StaffCubit>();
    final input = await showStaffSheet(context, member: m);
    if (input == null || !context.mounted) return;
    await _report(context, cubit.edit(m, name: input.name, position: input.position), 'Saqlandi');
  }

  Future<void> _resetPin(BuildContext context, StaffMember m) async {
    final cubit = context.read<StaffCubit>();
    final pin = await showResetPinSheet(context, m);
    if (pin == null || !context.mounted) return;
    await _report(context, cubit.resetPin(m, pin), 'PIN yangilandi');
  }

  Future<void> _toggle(BuildContext context, StaffMember m) async {
    final cubit = context.read<StaffCubit>();
    if (m.isActive) {
      final ok = await confirmAction(
        context,
        title: 'Xodimni bloklash',
        message: '${m.name} ilovaga kira olmaydi, ochiq sessiyalari darhol yopiladi.',
        confirmLabel: 'Bloklash',
        destructive: true,
      );
      if (!ok || !context.mounted) return;
    }
    await _report(context, cubit.setActive(m, !m.isActive), m.isActive ? 'Xodim bloklandi' : 'Xodim faollashtirildi');
  }

  Future<void> _delete(BuildContext context, StaffMember m) async {
    final cubit = context.read<StaffCubit>();
    final ok = await confirmAction(
      context,
      title: 'Xodimni o‘chirish',
      message: '${m.name} butunlay o‘chiriladi va ilovaga kira olmaydi. Mashina va sotuvlardagi "kim kiritgan" yozuvlarida ismi saqlanib qoladi.',
      confirmLabel: 'O‘chirish',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _report(context, cubit.remove(m), 'Xodim o‘chirildi');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.watch<StaffCubit>().state;
    final members = state.members;
    return Scaffold(
      body: Column(
        children: [
          ScreenHeader(
            title: 'Xodimlar',
            actions: [
              if (state.busy || state.loading)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
            ],
          ),
          Expanded(
            child: AppRefresh(
              onRefresh: () => context.read<StaffCubit>().load(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  ContentWidth(
                    maxWidth: ContentWidth.form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Xodim mashinalar, sotish, to‘lov va mijozlar bilan ishlaydi, mashinaning tannarxi va foydasini ko‘radi. '
                          'Umumiy hisobot va foyda, umumiy xarajatlar, xodimlar, sozlamalar va bekor qilish — faqat sizda.',
                          style: TextStyle(fontSize: 13.5, color: c.muted, height: 1.4),
                        ),
                        if (members != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Faol: ${state.activeCount}',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
                          ),
                        ],
                        const SizedBox(height: 14),
                        BigButton(
                          label: 'Xodim qo‘shish',
                          icon: Icons.person_add_alt_1_outlined,
                          onPressed: state.busy ? null : () => _add(context),
                        ),
                        const SizedBox(height: 16),
                        if (members == null && state.error != null)
                          EmptyHint(
                            icon: Icons.cloud_off_rounded,
                            title: state.error!,
                            action: TextButton(onPressed: () => context.read<StaffCubit>().load(), child: const Text('Qayta urinish')),
                          )
                        else if (members != null && members.isEmpty)
                          const EmptyHint(
                            icon: Icons.badge_outlined,
                            title: 'Hozircha xodim yo‘q',
                            message: 'Menejer yoki sotuvchini qo‘shing',
                          )
                        else
                          for (final m in members ?? const <StaffMember>[])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _StaffTile(
                                member: m,
                                busy: state.busy,
                                onEdit: () => _edit(context, m),
                                onResetPin: () => _resetPin(context, m),
                                onToggle: () => _toggle(context, m),
                                onDelete: () => _delete(context, m),
                              ),
                            ),
                      ],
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

class _StaffTile extends StatelessWidget {
  const _StaffTile({
    required this.member,
    required this.busy,
    required this.onEdit,
    required this.onResetPin,
    required this.onToggle,
    required this.onDelete,
  });

  final StaffMember member;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onResetPin;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final m = member;
    final details = [
      formatPhoneNumber(m.phone),
      if (m.lastLoginAt != null) 'oxirgi kirish: ${formatDate(m.lastLoginAt!.toLocal())}',
    ].join(' · ');
    return Panel(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
      onTap: busy ? null : onEdit,
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: m.isActive ? c.okBg : c.track,
            child: Icon(m.isActive ? Icons.person_outline_rounded : Icons.block_rounded, color: m.isActive ? c.accent : c.muted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [m.name, if (m.position.isNotEmpty) m.position].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: m.isActive ? c.ink : c.muted),
                ),
                const SizedBox(height: 3),
                Text(details, maxLines: 2, style: TextStyle(fontSize: 12.5, color: c.muted)),
                if (!m.isActive) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Bloklangan',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.bad),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<VoidCallback>(
            tooltip: 'Amallar',
            enabled: !busy,
            icon: Icon(Icons.more_vert_rounded, color: c.icon),
            onSelected: (action) => action(),
            itemBuilder: (_) => [
              PopupMenuItem(value: onEdit, child: const Text('Tahrirlash')),
              PopupMenuItem(value: onResetPin, child: const Text('PIN tiklash')),
              PopupMenuItem(
                value: onToggle,
                child: Text(m.isActive ? 'Bloklash' : 'Faollashtirish', style: TextStyle(color: m.isActive ? c.bad : c.okInk)),
              ),
              PopupMenuItem(value: onDelete, child: Text('O‘chirish', style: TextStyle(color: c.bad))),
            ],
          ),
        ],
      ),
    );
  }
}
