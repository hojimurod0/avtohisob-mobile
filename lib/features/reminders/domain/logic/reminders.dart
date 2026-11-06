import 'package:equatable/equatable.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/domain/logic/installment.dart';

class ReminderSettings extends Equatable {
  const ReminderSettings({this.enabled = true, this.hour = 9, this.minute = 0});

  final bool enabled;
  final int hour;
  final int minute;

  String get timeLabel => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  ReminderSettings copyWith({bool? enabled, int? hour, int? minute}) =>
      ReminderSettings(enabled: enabled ?? this.enabled, hour: hour ?? this.hour, minute: minute ?? this.minute);

  @override
  List<Object?> get props => [enabled, hour, minute];
}

/// Bitta rejalashtirilgan eslatma.
class Reminder extends Equatable {
  const Reminder({required this.id, required this.at, required this.title, required this.body});

  final int id;
  final DateTime at;
  final String title;
  final String body;

  @override
  List<Object?> get props => [id, at, title, body];
}

/// Necha kun oldinga eslatma rejalashtiriladi. Ilova har ochilganda qayta rejalashtiriladi.
const reminderDays = 14;

/// Kechikkan qarzlar haqida necha kun ketma-ket eslatiladi (ilova ochilmasa ham).
const overdueReminderDays = 3;

/// To'lov kunlari va kechikkan qarzlar bo'yicha kunlik eslatmalar.
///
/// Har kun uchun bitta xabar: shu kuni to'lashi kerak bo'lganlar ro'yxati
/// va (yaqin kunlarda) kechikkanlar soni. Xabar yo'q kunlarga eslatma qo'yilmaydi.
List<Reminder> planReminders({
  required List<Sale> sales,
  required Map<int, SaleSummary> summaries,
  required ReminderSettings settings,
  required DateTime now,
  Map<int, String> carModels = const {},
}) {
  if (!settings.enabled) return const [];
  final today = dateOnly(now);
  final overdue = sales.where((s) => summaries[s.id]?.isOverdue ?? false).toList();
  final overdueTotal = overdue.fold(0, (sum, s) => sum + summaries[s.id]!.overdueAmount);
  final result = <Reminder>[];

  for (var offset = 0; offset < reminderDays; offset++) {
    final day = today.add(Duration(days: offset));
    final at = DateTime(day.year, day.month, day.day, settings.hour, settings.minute);
    if (!at.isAfter(now)) continue;

    final due = <(Sale, int)>[];
    for (final sale in sales) {
      final summary = summaries[sale.id];
      if (summary == null) continue;
      for (final item in summary.schedule) {
        if (item.dueDate == day && item.state != InstallmentState.paid) due.add((sale, item.left));
      }
    }
    final withOverdue = overdue.isNotEmpty && offset < overdueReminderDays;
    if (due.isEmpty && !withOverdue) continue;

    final String title;
    final lines = <String>[];
    if (due.isNotEmpty) {
      if (due.length == 1) {
        final (sale, amount) = due.first;
        title = offset == 0 ? 'To‘lov kuni keldi! 🔔' : '${formatDayMonth(day)}: To‘lov kuni keldi';
        final model = carModels[sale.carId];
        final carStr = model != null && model.isNotEmpty ? ' — $model' : '';
        lines.add('${sale.buyerName}$carStr (${formatSom(amount)})');
      } else {
        title = offset == 0
            ? 'Bugun to‘lov kuni: ${due.length} ta mashina egasi! 🔔'
            : '${formatDayMonth(day)}: ${due.length} ta to‘lov kuni keldi';
        for (final (sale, amount) in due.take(3)) {
          final model = carModels[sale.carId];
          final carStr = model != null && model.isNotEmpty ? ' — $model' : '';
          lines.add('${sale.buyerName}$carStr (${formatSom(amount)})');
        }
        if (due.length > 3) lines.add('va yana ${due.length - 3} ta mashina egasi');
      }
      if (withOverdue) lines.add('Kechikkan: ${overdue.map((s) => s.buyerName).take(3).join(', ')}');
    } else if (overdue.length == 1) {
      // Bitta qarzdor: ismi bilan, masalan "Abror Toshmatovning to'lovi kechikyapti".
      final sale = overdue.single;
      final summary = summaries[sale.id]!;
      title = '${sale.buyerName}ning to‘lovi kechikyapti';
      lines.add('${summary.overdueDays + offset} kun · ${formatSom(summary.overdueAmount)}. Qo‘ng‘iroq qiling');
    } else {
      title = '${overdue.length} kishining to‘lovi kechikyapti';
      for (final sale in overdue.take(3)) {
        final summary = summaries[sale.id]!;
        lines.add('${sale.buyerName} — ${summary.overdueDays + offset} kun, ${formatSom(summary.overdueAmount)}');
      }
      if (overdue.length > 3) lines.add('Jami ${formatSom(overdueTotal)}');
    }
    result.add(Reminder(id: day.year * 10000 + day.month * 100 + day.day, at: at, title: title, body: lines.join('\n')));
  }
  return result;
}

/// Ilova ochilganda darhol ko'rsatiladigan kechikish xabari (kuniga bir marta).
/// Ertalabki eslatma vaqti o'tib ketgan bo'lsa ham diler qarzdorlarni bilib turadi.
Reminder? overdueAlertNow({
  required List<Sale> sales,
  required Map<int, SaleSummary> summaries,
  required ReminderSettings settings,
  required DateTime now,
}) {
  if (!settings.enabled) return null;
  final overdue = sales.where((s) => summaries[s.id]?.isOverdue ?? false).toList()
    ..sort((a, b) => summaries[b.id]!.overdueDays.compareTo(summaries[a.id]!.overdueDays));
  if (overdue.isEmpty) return null;
  final String title;
  final lines = <String>[];
  if (overdue.length == 1) {
    final summary = summaries[overdue.single.id]!;
    title = '${overdue.single.buyerName}ning to‘lovi kechikyapti';
    lines.add('${summary.overdueDays} kun · ${formatSom(summary.overdueAmount)}. Qo‘ng‘iroq qiling');
  } else {
    title = '${overdue.length} kishining to‘lovi kechikyapti';
    for (final sale in overdue.take(3)) {
      final summary = summaries[sale.id]!;
      lines.add('${sale.buyerName} — ${summary.overdueDays} kun, ${formatSom(summary.overdueAmount)}');
    }
  }
  return Reminder(id: 2, at: now, title: title, body: lines.join('\n'));
}
