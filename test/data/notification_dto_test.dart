import 'package:avtohisob/features/notifications/data/models/notification_dto.dart';
import 'package:avtohisob/features/notifications/domain/entities/app_notification.dart';
import 'package:avtohisob/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtohisob/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtohisob/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRepo implements NotificationsRepository {
  final read = <String>[];
  List<AppNotification> items = const [];
  int pageSize = 50;
  final pagesAsked = <int>[];

  @override
  Future<NotificationsPage> getNotifications({int page = 1}) async {
    pagesAsked.add(page);
    final from = (page - 1) * pageSize;
    final slice = items.skip(from).take(pageSize).toList();
    return (items: slice, hasMore: from + slice.length < items.length, unreadCount: null);
  }

  @override
  Future<void> markRead(String id) async => read.add(id);

  /// Shu id lar serverga "yetmaydi" (masalan, 429).
  Set<String> failing = const {};

  @override
  Future<Set<String>> markManyRead(List<String> ids) async {
    read.addAll(ids.where((id) => !failing.contains(id)));
    return ids.where(failing.contains).toSet();
  }

  @override
  Future<void> registerDevice(String token) async {}

  @override
  Future<void> unregisterDevice(String token) async {}
}

void main() {
  test('NotificationDto: ikki xil maydon nomlari o‘qiladi', () {
    final a = NotificationDto.fromJson({
      'id': 'n-1',
      'title': 'Kechikkan to‘lov',
      'body': 'Abror Toshmatov 7 500 000 so‘m kechiktirdi',
      'type': 'overdue',
      'is_read': false,
      'data': {'sale_id': 's-uuid-1'},
      'created_at': '2026-10-18T04:00:00Z',
    }).toEntity();
    expect(a.id, 'n-1');
    expect(a.type, 'overdue');
    expect(a.isRead, isFalse);
    expect(a.saleId, isNotNull);
    expect(a.createdAt, isNotNull);

    final b = NotificationDto.fromJson({'id': 'n-2', 'message': 'Matn', 'read_at': '2026-10-18'}).toEntity();
    expect(b.title, 'AvtoHisob');
    expect(b.body, 'Matn');
    expect(b.isRead, isTrue);
    expect(b.saleId, isNull);
  });

  test('NotificationsCubit: o‘qilmaganlar soni va hammasini o‘qildi qilish', () async {
    final repo = _FakeRepo()
      ..items = const [
        AppNotification(id: '1', title: 'A', body: '', type: 'overdue', isRead: false),
        AppNotification(id: '2', title: 'B', body: '', type: 'payment', isRead: true),
        AppNotification(id: '3', title: 'C', body: '', type: 'due_today', isRead: false),
      ];
    final cubit = NotificationsCubit(
      getNotifications: GetNotifications(repo),
      markRead: MarkNotificationRead(repo),
      markManyRead: MarkNotificationsRead(repo),
    );
    await cubit.load();
    expect(cubit.state.unread, 2);

    await cubit.markRead(cubit.state.items.first);
    expect(cubit.state.unread, 1);
    expect(repo.read, ['1']);

    await cubit.markAllRead();
    expect(cubit.state.unread, 0);
    expect(repo.read, ['1', '3']);
    await cubit.close();
  });

  test('NotificationsCubit: serverga yetmagan xabar yana o‘qilmagan bo‘lib qaytadi', () async {
    final repo = _FakeRepo()
      ..failing = {'2'}
      ..items = const [
        AppNotification(id: '1', title: 'A', body: '', type: 'overdue', isRead: false),
        AppNotification(id: '2', title: 'B', body: '', type: 'payment', isRead: false),
      ];
    final cubit = NotificationsCubit(
      getNotifications: GetNotifications(repo),
      markRead: MarkNotificationRead(repo),
      markManyRead: MarkNotificationsRead(repo),
    );
    await cubit.load();
    await cubit.markAllRead();
    expect(cubit.state.items.where((n) => !n.isRead).map((n) => n.id), ['2']);
    expect(cubit.state.isMarkingAll, isFalse);
    await cubit.close();
  });

  test('NotificationsCubit: sahifalab yuklash — keyingi sahifa qo‘shiladi, oxirida to‘xtaydi', () async {
    final repo = _FakeRepo()
      ..pageSize = 2
      ..items = [
        for (var i = 0; i < 5; i++)
          AppNotification(id: '$i', title: 'T$i', body: '', type: 'payment', isRead: false, createdAt: DateTime(2026, 11, 1, 10 - i)),
      ];
    final cubit = NotificationsCubit(
      getNotifications: GetNotifications(repo),
      markRead: MarkNotificationRead(repo),
      markManyRead: MarkNotificationsRead(repo),
    );

    await cubit.load();
    expect(cubit.state.items.map((n) => n.id), ['0', '1']);
    expect(cubit.state.hasMore, isTrue);

    // Bir vaqtda ikki marta chaqirilsa ham bitta so'rov ketadi.
    await Future.wait([cubit.loadMore(), cubit.loadMore()]);
    expect(cubit.state.items.map((n) => n.id), ['0', '1', '2', '3']);

    await cubit.loadMore();
    expect(cubit.state.items.length, 5);
    expect(cubit.state.hasMore, isFalse);

    await cubit.loadMore(); // Oxirida — server qayta so'ralmaydi.
    expect(repo.pagesAsked, [1, 2, 3]);
    await cubit.close();
  });
}
