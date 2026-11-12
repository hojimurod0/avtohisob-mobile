import 'package:avtohisob/features/notifications/domain/entities/app_notification.dart';
import 'package:avtohisob/features/notifications/domain/logic/notification_groups.dart';
import 'package:flutter_test/flutter_test.dart';

AppNotification n(String id, String type, int? saleId, DateTime at) =>
    AppNotification(id: id, title: 'T$id', body: 'B$id', type: type, isRead: false, saleId: saleId, createdAt: at);

void main() {
  test('bir mijozning shu kundagi to‘lovlari bitta kartaga yig‘iladi, boshqalari alohida', () {
    final items = [
      n('5', 'payment', 1, DateTime(2026, 10, 25, 15)),
      n('4', 'overdue', 2, DateTime(2026, 10, 25, 14)),
      n('3', 'payment', 1, DateTime(2026, 10, 25, 12)),
      n('2', 'payment', 3, DateTime(2026, 10, 25, 11)),
      n('1', 'payment', 1, DateTime(2026, 10, 25, 9)),
    ];
    final groups = groupNotifications(items);
    expect(groups.map((g) => g.items.map((e) => e.id).toList()).toList(), [
      ['5', '3', '1'],
      ['4'],
      ['2'],
    ]);
    expect(groups.first.lines.map((e) => e.title), ['T1', 'T3', 'T5']);
    expect(groups.first.count, 3);
    expect(groups.first.saleId, 1);
  });

  test('boshqa kundagi to‘lov, bekor qilingan to‘lov va shartnomasiz xabar guruhlanmaydi', () {
    final groups = groupNotifications([
      n('3', 'payment', 1, DateTime(2026, 10, 25, 9)),
      n('2', 'payment_voided', 1, DateTime(2026, 10, 25, 8)),
      n('1', 'payment', 1, DateTime(2026, 10, 24, 18)),
      n('0', 'payment', null, DateTime(2026, 10, 24, 17)),
    ]);
    expect(groups.every((g) => !g.isGroup), isTrue);
    expect(groups.length, 4);
  });

  test('server guruhlagan payment_group bitta karta: soni, jami va to‘lovlar vaqt bo‘yicha', () {
    final g = groupNotifications([
      AppNotification(
        id: 'g1',
        title: '',
        body: '',
        type: 'payment_group',
        isRead: false,
        saleId: 1,
        createdAt: DateTime(2026, 10, 25, 12),
        count: 2,
        total: 1500,
        items: [
          NotificationPaymentItem(amount: 1000, createdAt: DateTime(2026, 10, 25, 11), receiptNumber: 'KVT-2'),
          NotificationPaymentItem(amount: 500, createdAt: DateTime(2026, 10, 25, 10), receiptNumber: 'KVT-1'),
        ],
      ),
      n('x', 'payment', 1, DateTime(2026, 10, 25, 9)),
    ]);
    expect(g.length, 2);
    expect(g.first.isGroup, isTrue);
    expect(g.first.count, 2);
    expect(g.first.total, 1500);
    expect(g.first.lines.map((l) => l.subtitle), ['KVT-1', 'KVT-2']);
  });
}
