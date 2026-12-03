import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/usecases/notification_usecases.dart';

enum NotificationFilter {
  all,
  unread,
  overdue,
  payment;

  String get label => switch (this) {
    NotificationFilter.all => 'Hammasi',
    NotificationFilter.unread => 'O‘qilmagan',
    NotificationFilter.overdue => 'Kechikkanlar',
    NotificationFilter.payment => 'To‘lovlar',
  };
}

class NotificationsState {
  const NotificationsState({
    this.items = const [],
    this.loading = false,
    this.error,
    this.loadedAt,
    this.unreadOnly = false,
    this.filter = NotificationFilter.all,
    this.searchQuery = '',
    this.isMarkingAll = false,
    this.page = 0,
    this.hasMore = false,
    this.loadingMore = false,
    this.moreError = false,
    this.serverUnread,
    this.unreadBase = 0,
  });

  final List<AppNotification> items;
  final bool loading;
  final String? error;

  /// Oxirgi muvaffaqiyatli yuklash vaqti (sahifa har ochilganda qayta yuklanmasligi uchun).
  final DateTime? loadedAt;

  /// Filtr: faqat o'qilmaganlar (orqaga moslik uchun).
  final bool unreadOnly;

  /// Tanlangan toifa filtri.
  final NotificationFilter filter;

  /// Qidiruv matni (sarlavha yoki xabar matni bo'yicha).
  final String searchQuery;

  /// Barchasini o'qildi qilish jarayoni.
  final bool isMarkingAll;

  /// Yuklangan oxirgi sahifa (0 — hali yuklanmagan) va serverda yana xabar bormi.
  final int page;
  final bool hasMore;

  /// Keyingi sahifa yuklanmoqda / yuklanmadi (ro'yxat oxirida "Yana yuklash" chiqadi).
  final bool loadingMore;
  final bool moreError;

  /// Serverdagi barcha o'qilmaganlar soni (oxirgi yuklashda). Null — server bermadi.
  final int? serverUnread;

  /// O'sha paytda yuklangan xabarlar ichidagi o'qilmaganlar: `serverUnread − unreadBase` — hali yuklanmagan
  /// (ro'yxatda yo'q) o'qilmaganlar.
  final int unreadBase;

  int get _loadedUnread => items.where((n) => !n.isRead).length;

  /// O'qilmaganlar: yuklanganlar (ekranda o'qilgan qilinsa darhol kamayadi) + serverda qolgan, hali yuklanmaganlar.
  int get unread {
    final loaded = _loadedUnread;
    final server = serverUnread;
    if (server == null) return loaded;
    final hidden = server - unreadBase;
    return loaded + (hidden > 0 ? hidden : 0);
  }

  int get overdueCount => items.where((n) => n.type.toLowerCase().contains('overdue')).length;

  int get paymentCount => items.where((n) => n.type.toLowerCase().contains('payment')).length;

  List<AppNotification> get visible {
    Iterable<AppNotification> list = items;
    final activeFilter = unreadOnly ? NotificationFilter.unread : filter;
    switch (activeFilter) {
      case NotificationFilter.unread:
        list = list.where((n) => !n.isRead);
        break;
      case NotificationFilter.overdue:
        list = list.where((n) => n.type.toLowerCase().contains('overdue'));
        break;
      case NotificationFilter.payment:
        list = list.where((n) => n.type.toLowerCase().contains('payment'));
        break;
      case NotificationFilter.all:
        break;
    }

    if (searchQuery.isNotEmpty) {
      final q = searchQuery.toLowerCase();
      list = list.where((n) => n.title.toLowerCase().contains(q) || n.body.toLowerCase().contains(q));
    }

    return list.toList();
  }

  NotificationsState copyWith({
    List<AppNotification>? items,
    bool? loading,
    String? error,
    DateTime? loadedAt,
    bool? unreadOnly,
    NotificationFilter? filter,
    String? searchQuery,
    bool? isMarkingAll,
    int? page,
    bool? hasMore,
    bool? loadingMore,
    bool? moreError,
    int? Function()? serverUnread,
    int? unreadBase,
  }) {
    final nextFilter = filter ?? (unreadOnly != null ? (unreadOnly ? NotificationFilter.unread : NotificationFilter.all) : this.filter);
    final nextUnreadOnly = unreadOnly ?? (filter != null ? filter == NotificationFilter.unread : this.unreadOnly);
    return NotificationsState(
      items: items ?? this.items,
      loading: loading ?? this.loading,
      error: error,
      loadedAt: loadedAt ?? this.loadedAt,
      unreadOnly: nextUnreadOnly,
      filter: nextFilter,
      searchQuery: searchQuery ?? this.searchQuery,
      isMarkingAll: isMarkingAll ?? this.isMarkingAll,
      page: page ?? this.page,
      hasMore: hasMore ?? this.hasMore,
      loadingMore: loadingMore ?? this.loadingMore,
      moreError: moreError ?? this.moreError,
      serverUnread: serverUnread != null ? serverUnread() : this.serverUnread,
      unreadBase: unreadBase ?? this.unreadBase,
    );
  }
}

/// Bildirishnomalar ro'yxati va o'qilmaganlar soni (Mijozlar sahifasidagi qo'ng'iroqcha).
///
/// - Yuklash paytida eski ro'yxat ekranda qoladi (sakrash va bo'sh ekran bo'lmaydi).
/// - Bir vaqtda faqat bitta so'rov: ketma-ket chaqiruvlar shu so'rovni kutadi.
/// - Sahifa ochilganda yaqinda (1 daqiqa ichida) yuklangan bo'lsa, server qayta chaqirilmaydi.
/// - Server sahifalab beradi: avval birinchi sahifa, ro'yxat oxiriga yetganda [loadMore] keyingisini qo'shadi.
class NotificationsCubit extends Cubit<NotificationsState> {
  NotificationsCubit({
    required GetNotifications getNotifications,
    required MarkNotificationRead markRead,
    required MarkNotificationsRead markManyRead,
  }) : _get = getNotifications,
       _markRead = markRead,
       _markMany = markManyRead,
       super(const NotificationsState());

  final GetNotifications _get;
  final MarkNotificationRead _markRead;
  final MarkNotificationsRead _markMany;
  Future<void>? _inFlight;

  static const _fresh = Duration(minutes: 1);

  /// [silent] — orqa fonda yangilash (aylanuvchi belgi ko'rsatilmaydi).
  Future<void> load({bool silent = false}) => _inFlight ??= _load(silent).whenComplete(() => _inFlight = null);

  /// Sahifa ochilganda: ma'lumot eskirgan bo'lsagina yuklaydi.
  Future<void> loadIfStale() {
    final at = state.loadedAt;
    if (at != null && DateTime.now().difference(at) < _fresh) return Future.value();
    return load(silent: state.items.isNotEmpty);
  }

  Future<void> _load(bool silent) async {
    if (!silent) emit(state.copyWith(loading: true, error: state.error));
    try {
      final first = await _get();
      if (isClosed) return;
      emit(
        state.copyWith(
          items: _sorted(first.items),
          serverUnread: () => first.unreadCount,
          unreadBase: first.items.where((n) => !n.isRead).length,
          loading: false,
          loadedAt: DateTime.now(),
          page: 1,
          hasMore: first.hasMore,
          moreError: false,
        ),
      );
    } on AppFailure catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e.message));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loading: false, error: 'Bildirishnomalar yuklanmadi'));
    }
  }

  /// Keyingi sahifa: ro'yxat oxiriga yetganda yoki "Yana yuklash" bosilganda. Bir vaqtda bittasi.
  Future<void> loadMore() async {
    if (!state.hasMore || state.loadingMore || state.loading || state.page == 0) return;
    emit(state.copyWith(loadingMore: true, moreError: false, error: state.error));
    try {
      final next = await _get(page: state.page + 1);
      if (isClosed) return;
      final known = {for (final n in state.items) n.id};
      final added = next.items.where((n) => !known.contains(n.id)).toList();
      emit(
        state.copyWith(
          items: _sorted([...state.items, ...added]),
          // Yangi yuklangan o'qilmaganlar endi "yashirin" emas — ikki marta sanalmasin.
          unreadBase: state.unreadBase + added.where((n) => !n.isRead).length,
          page: state.page + 1,
          hasMore: next.hasMore,
          loadingMore: false,
          error: state.error,
        ),
      );
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loadingMore: false, moreError: true, error: state.error));
    }
  }

  static List<AppNotification> _sorted(List<AppNotification> items) =>
      [...items]..sort((a, b) => (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)));

  void setFilter(NotificationFilter filter) {
    emit(state.copyWith(filter: filter, unreadOnly: filter == NotificationFilter.unread, error: state.error));
  }

  void setSearchQuery(String query) => emit(state.copyWith(searchQuery: query.trim(), error: state.error));

  Future<void> markRead(AppNotification n) async {
    if (n.isRead) return;
    emit(state.copyWith(items: [for (final e in state.items) e.id == n.id ? e.copyWith(isRead: true) : e], error: state.error));
    try {
      await _markRead(n.id);
    } catch (_) {
      // Keyingi yuklashda server holati qaytadi.
    }
  }

  /// Guruhdagi (bir mijozning to'lovlari) hamma xabarni o'qilgan qiladi.
  /// Bittalab yuboriladi: ko'p id li [_markMany] serverda "read-all" ni chaqiradi va BOSHQA mijozlarning
  /// xabarlarini ham o'qilgan qilib qo'yardi.
  Future<void> markAllOf(List<AppNotification> items) async {
    final ids = {
      for (final n in items)
        if (!n.isRead) n.id,
    };
    if (ids.isEmpty) return;
    _setRead(ids, true);
    final failed = <String>{};
    for (final id in ids) {
      try {
        await _markRead(id);
      } catch (_) {
        failed.add(id);
      }
    }
    if (failed.isNotEmpty && !isClosed) _setRead(failed, false);
  }

  /// Hammasini o'qilgan qiladi.
  Future<void> markAllRead() async {
    if (state.isMarkingAll) return;
    emit(state.copyWith(isMarkingAll: true, error: state.error));
    var ok = false;
    final ids = {
      for (final n in state.items)
        if (!n.isRead) n.id,
    };
    // Yuklangan sahifada o'qilmagan qolmagan, lekin serverda (keyingi sahifalarda) bor — baribir serverga yuboriladi.
    final hidden = state.unread - ids.length;
    try {
      ok = await _markIds(ids, force: hidden > 0);
    } finally {
      // Server "read-all" hammasini (1-sahifadan tashqaridagilarni ham) o'qildi qiladi — yashirin o'qilmaganlar ham 0.
      if (!isClosed) {
        emit(state.copyWith(isMarkingAll: false, unreadBase: ok ? state.serverUnread : null, error: state.error));
      }
    }
    // Aniq son serverdan qayta olinadi. Oldin boshlangan yuklash (eski son bilan) tugashi kutiladi, keyin yangisi.
    if (!isClosed && state.serverUnread != null) {
      await _inFlight;
      if (!isClosed) await load(silent: true);
    }
  }

  /// Ekranda darhol o'qilgan ko'rinadi; serverga yetmaganlari yana o'qilmagan bo'lib qaytadi
  /// (ekrandagi holat serverdagidan farq qilmasin).
  /// Hammasi serverga yetsa — true.
  Future<bool> _markIds(Set<String> ids, {bool force = false}) async {
    if (ids.isEmpty && !force) return true;
    _setRead(ids, true);
    Set<String> failed;
    try {
      failed = await _markMany(ids.toList());
    } catch (_) {
      failed = ids;
    }
    if (failed.isNotEmpty && !isClosed) _setRead(failed, false);
    return failed.isEmpty;
  }

  void _setRead(Set<String> ids, bool read) => emit(
    state.copyWith(
      items: [for (final e in state.items) ids.contains(e.id) ? e.copyWith(isRead: read) : e],
      error: state.error,
    ),
  );

  void clear() => emit(const NotificationsState());
}
