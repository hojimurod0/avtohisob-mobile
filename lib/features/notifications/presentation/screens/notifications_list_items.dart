part of 'notifications_screen.dart';

/// Yagona tekis ro'yxat elementlari (SliverList uchun).
sealed class _ListItem {
  const _ListItem();
}

class _DayHeaderItem extends _ListItem {
  const _DayHeaderItem({required this.title, required this.count});
  final String title;
  final int count;
}

class _TileItem extends _ListItem {
  const _TileItem(this.group);
  final NotificationGroup group;
}

/// Bo'limlar muhimlik tartibida: kechikkanlar → bugun to'lov kuni → to'lovlar → sotuvlar → boshqa.
/// - Kechikkanlar [lateDays] bo'yicha (eng ko'p kun kechikkani tepada), qolganlari — eng yangisi tepada.
/// - Kechikish va to'lov kuni xabari har kuni qayta keladi: har bir shartnomadan faqat eng oxirgisi qoladi.
/// Kun va vaqt har bir kartaning o'zida yoziladi ("Bugun 09:00", "Kecha", "25-okt").
List<_ListItem> _buildFlatItems(List<NotificationGroup> items, {int Function(AppNotification)? lateDays}) {
  if (items.isEmpty) return const [];
  const sections = [
    (_Section.overdue, 'Kechikkan to‘lovlar'),
    (_Section.due, 'To‘lov kuni'),
    (_Section.payments, 'To‘lovlar'),
    (_Section.sales, 'Sotuvlar'),
    (_Section.other, 'Boshqa xabarlar'),
  ];
  final buckets = {for (final (key, _) in sections) key: <NotificationGroup>[]};
  final seen = <String>{};
  for (final g in items) {
    final kind = _kindOf(g.latest.type);
    final section = switch (kind) {
      _Kind.overdue => _Section.overdue,
      _Kind.due => _Section.due,
      _Kind.payment || _Kind.voided => _Section.payments,
      _Kind.sale || _Kind.closed => _Section.sales,
      _Kind.security || _Kind.other => _Section.other,
    };
    // Kunlik eslatmalar: bir shartnoma — bitta karta (ro'yxat yangidan eskiga, birinchisi eng yangisi).
    final saleId = g.latest.saleId;
    if ((section == _Section.overdue || section == _Section.due) && saleId != null && !seen.add('$section:$saleId')) {
      continue;
    }
    buckets[section]!.add(g);
  }
  if (lateDays != null) {
    final overdue = buckets[_Section.overdue]!;
    final order = {for (var i = 0; i < overdue.length; i++) overdue[i]: i};
    overdue.sort((a, b) {
      final byLate = lateDays(b.latest).compareTo(lateDays(a.latest));
      return byLate != 0 ? byLate : order[a]!.compareTo(order[b]!);
    });
  }

  final result = <_ListItem>[];
  for (final (key, title) in sections) {
    final list = buckets[key]!;
    if (list.isEmpty) continue;
    result.add(_DayHeaderItem(title: title, count: list.length));
    result.addAll(list.map(_TileItem.new));
  }
  return result;
}

enum _Section { overdue, due, payments, sales, other }

/// Karta ustidagi vaqt: bugun — "09:00", kecha — "Kecha 14:20", undan oldin — "25-okt".
String _whenLabel(DateTime? createdAt) {
  if (createdAt == null) return '';
  final local = createdAt.toLocal();
  final time = '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  final days = daysBetween(dateOnly(local), today());
  if (days <= 0) return time;
  if (days == 1) return 'Kecha $time';
  return formatDayMonth(local);
}

/// [security] — `login_locked`: PIN xatolari sababli raqamga kirish bloklandi (egasiga).
enum _Kind { overdue, due, payment, voided, sale, closed, security, other }

_Kind _kindOf(String type) {
  final t = type.toLowerCase();
  if (t == 'login_locked') return _Kind.security;
  if (t.contains('overdue')) return _Kind.overdue;
  if (t.contains('due')) return _Kind.due;
  if (t.contains('void')) return _Kind.voided;
  if (t.contains('payment')) return _Kind.payment;
  if (t.contains('closed')) return _Kind.closed;
  if (t.contains('sale')) return _Kind.sale;
  return _Kind.other;
}
