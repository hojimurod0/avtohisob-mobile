import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/services/voice_service.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../reminders/presentation/bloc/reminder_cubit.dart';
import '../../../../core/widgets/kit.dart';

/// Bildirishnomalar: kunlik to'lov eslatmasi, vaqti, ovoz bilan aytish va sinab ko'rish.
class NotificationSettingsCard extends StatefulWidget {
  const NotificationSettingsCard({super.key});

  @override
  State<NotificationSettingsCard> createState() => _NotificationSettingsCardState();
}

class _NotificationSettingsCardState extends State<NotificationSettingsCard> {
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
