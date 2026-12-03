import 'package:avtohisob/features/notifications/domain/entities/app_notification.dart';
import 'package:avtohisob/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:avtohisob/features/notifications/domain/usecases/notification_usecases.dart';
import 'package:avtohisob/features/notifications/presentation/bloc/notifications_cubit.dart';
import 'package:flutter_test/flutter_test.dart';

/// Server 52 ta o'qilmagan deydi, lekin 1-sahifada faqat 50 tasi (hammasi o'qilmagan) keladi.
class _Repo implements NotificationsRepository {
  _Repo({this.unreadCount = 52});

  int? unreadCount;
  final read = <String>{};
  bool failNextLoad = false;

  AppNotification _n(int i) =>
      AppNotification(id: 'n$i', title: 'Xabar $i', body: '', type: 'payment', isRead: read.contains('n$i'), createdAt: DateTime(2026, 1, 1, 0, i));

  @override
  Future<NotificationsPage> getNotifications({int page = 1}) async {
    if (failNextLoad) {
      failNextLoad = false;
      throw Exception('tarmoq');
    }
    final from = (page - 1) * 50;
    final to = (from + 50).clamp(0, 52);
    return (items: [for (var i = from; i < to; i++) _n(i)], hasMore: to < 52, unreadCount: page == 1 ? unreadCount : null);
  }

  @override
  Future<void> markRead(String id) async => read.add(id);

  @override
  Future<Set<String>> markManyRead(List<String> ids) async {
    // Server "read-all": hammasi, yuklanmaganlari ham.
    read.addAll([for (var i = 0; i < 52; i++) 'n$i']);
    unreadCount = 0;
    return const {};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

NotificationsCubit _cubit(_Repo repo) =>
    NotificationsCubit(getNotifications: GetNotifications(repo), markRead: MarkNotificationRead(repo), markManyRead: MarkNotificationsRead(repo));

void main() {
  test('belgi serverdagi umumiy sonni ko‘rsatadi (50 ta yuklangan, 52 ta o‘qilmagan)', () async {
    final cubit = _cubit(_Repo());
    await cubit.load();
    expect(cubit.state.items, hasLength(50));
    expect(cubit.state.unread, 52);

    // Bittasi o'qilsa — darhol 51.
    await cubit.markRead(cubit.state.items.first);
    expect(cubit.state.unread, 51);

    // Keyingi sahifa yuklansa — qolgan 2 tasi ikki marta sanalmaydi.
    await cubit.loadMore();
    expect(cubit.state.items, hasLength(52));
    expect(cubit.state.unread, 51);
  });

  test('"Hammasi o‘qildi" dan keyin son serverdan qayta olinadi — 0', () async {
    final cubit = _cubit(_Repo());
    await cubit.load();
    await cubit.markAllRead();
    expect(cubit.state.unread, 0);
  });

  test('guruhni o‘qish faqat o‘sha xabarlarni belgilaydi ("read-all" chaqirilmaydi)', () async {
    final repo = _Repo();
    final cubit = _cubit(repo);
    await cubit.load();
    final group = cubit.state.items.take(2).toList();
    await cubit.markAllOf(group);
    expect(repo.read, {for (final n in group) n.id});
    expect(repo.unreadCount, 52, reason: 'serverdagi boshqa xabarlarga tegilmadi');
    expect(cubit.state.unread, 50);
  });

  test('"Hammasi o‘qildi": qayta yuklash xato bersa ham yashirin o‘qilmaganlar qolmaydi', () async {
    final repo = _Repo();
    final cubit = _cubit(repo);
    await cubit.load();
    repo.failNextLoad = true;
    await cubit.markAllRead();
    expect(cubit.state.unread, 0);
  });

  test('N1b: yuklangan sahifada o‘qilmagan yo‘q, serverda bor — "Hammasi o‘qildi" baribir serverga yuboriladi', () async {
    final repo = _Repo();
    final cubit = _cubit(repo);
    await cubit.load();
    // 1-sahifadagi 50 tasi bittalab o'qildi — serverda yuklanmagan 2 tasi qoldi.
    for (final n in [...cubit.state.items]) {
      await cubit.markRead(n);
    }
    expect(cubit.state.unread, 2);
    await cubit.markAllRead();
    expect(repo.unreadCount, 0, reason: 'read-all serverga yetdi');
    expect(cubit.state.unread, 0);
  });

  test('eski server son bermasa — yuklanganlardan sanaladi', () async {
    final cubit = _cubit(_Repo(unreadCount: null));
    await cubit.load();
    expect(cubit.state.unread, 50);
  });
}
