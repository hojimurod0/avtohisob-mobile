import '../entities/app_notification.dart';

/// "Ketma-ketlik" oynasidagi bitta qator.
class GroupLine {
  const GroupLine({required this.title, this.subtitle = '', this.time, this.amount});

  final String title;
  final String subtitle;
  final DateTime? time;

  /// Server guruhlaganda — to'lov summasi.
  final int? amount;
}

/// Ro'yxatdagi bitta karta: bitta bildirishnoma yoki bir mijozning shu kundagi to'lovlari.
class NotificationGroup {
  const NotificationGroup(this.items);

  /// Eng yangisi birinchi.
  final List<AppNotification> items;

  AppNotification get latest => items.first;

  /// Server o'zi guruhlagan (`payment_group`) yoki ilova bir nechta xabarni yig'gan.
  bool get isGroup => items.length > 1 || latest.isServerGroup;

  int? get saleId => latest.saleId;

  bool get hasUnread => items.any((n) => !n.isRead);

  /// To'lovlar soni.
  int get count => latest.isServerGroup ? (latest.count > 0 ? latest.count : latest.items.length) : items.length;

  /// Jami summa — faqat server guruhida ma'lum.
  int? get total => latest.isServerGroup && latest.total > 0 ? latest.total : null;

  /// To'lovlar vaqt bo'yicha (eskisidan yangisiga) — "ketma-ketlik" oynasi uchun.
  List<GroupLine> get lines {
    if (latest.isServerGroup) {
      final list = [...latest.items]..sort((a, b) => (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)));
      return [
        for (final i in list) GroupLine(title: 'To‘lov qabul qilindi', subtitle: i.receiptNumber, time: i.createdAt, amount: i.amount),
      ];
    }
    return [for (final n in items.reversed) GroupLine(title: n.title, subtitle: n.body, time: n.createdAt)];
  }
}

bool isPaymentNotification(AppNotification n) {
  final t = n.type.toLowerCase();
  return t.contains('payment') && !t.contains('void') && !n.isServerGroup;
}

DateTime? _day(AppNotification n) {
  final d = n.createdAt?.toLocal();
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

/// Bir mijoz (shartnoma) bir kunda bir nechta to'lov qilsa — bitta kartaga yig'iladi.
/// Server allaqachon guruhlagan (`payment_group`) xabar o'zgarishsiz bitta karta bo'ladi.
/// [items] eng yangisidan boshlab tartiblangan bo'lishi kerak; guruh eng yangi to'lov turgan joyda chiqadi.
List<NotificationGroup> groupNotifications(List<AppNotification> items) {
  final result = <NotificationGroup>[];
  final open = <String, List<AppNotification>>{};
  for (final n in items) {
    final day = _day(n);
    if (!isPaymentNotification(n) || n.saleId == null || day == null) {
      result.add(NotificationGroup([n]));
      continue;
    }
    final key = '${n.saleId}|${day.toIso8601String()}';
    final list = open[key];
    if (list != null) {
      list.add(n);
    } else {
      final fresh = [n];
      open[key] = fresh;
      result.add(NotificationGroup(fresh));
    }
  }
  return result;
}
