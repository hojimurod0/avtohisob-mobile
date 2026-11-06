import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../app/home_shell.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../clients/presentation/screens/clients_screen.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../sales/presentation/screens/contract_screen.dart';
import '../../domain/entities/app_notification.dart';
import '../../domain/logic/notification_groups.dart';
import '../bloc/notifications_cubit.dart';

part 'notifications_tiles.dart';
part 'notifications_payment_group.dart';

/// Bildirishnomalar:
/// - Tepada bugungi holat (telefondagi ma'lumotdan, internetsiz ham ishlaydi)
/// - Qidiruv va toifalar filtri (Hammasi, O'qilmagan, Kechikkanlar, To'lovlar)
/// - O'qilgan deb belgilash uchun siljitish (swipe-to-read)
/// - Bitta SliverList bilan yuqori unumdorlik (janksiz tez aylanish)
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    // Yaqinda yuklangan bo'lsa serverga qayta so'rov yuborilmaydi; eski ro'yxat darhol ko'rinadi.
    context.read<NotificationsCubit>().loadIfStale();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _open(AppNotification n) {
    context.read<NotificationsCubit>().markRead(n);
    final saleId = n.saleId;
    // Shartnoma bor bo'lsa — mijoz sahifasi; bekor qilingan bo'lsa — xabar turi bo'yicha bo'lim.
    if (saleId != null && context.read<SalesBloc>().state.saleById(saleId) != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ContractScreen(saleId: saleId)));
      return;
    }
    final kind = _kindOf(n.type);
    if (kind == _Kind.overdue || kind == _Kind.due) {
      _openDebtors();
    } else if (kind == _Kind.payment || kind == _Kind.sale || kind == _Kind.closed || kind == _Kind.voided) {
      // Hisobot mobil ilovada yo'q — to'lov va sotuv xabarlari Mijozlarda ko'rinadi.
      HomeShell.open(context, HomeTab.clients);
    } else if (saleId != null) {
      showMessage(ScaffoldMessenger.of(context), 'Bu shartnoma topilmadi — bekor qilingan bo‘lishi mumkin', error: true);
    }
  }

  /// Bir mijozning ketma-ket to'lovlari: ro'yxat va pastda "Mijoz kartasi".
  Future<void> _openGroup(NotificationGroup group) async {
    context.read<NotificationsCubit>().markAllOf(group.items);
    final saleId = group.saleId;
    final sale = saleId == null ? null : context.read<SalesBloc>().state.saleById(saleId);
    final openCard = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _PaymentSequenceSheet(group: group, buyerName: sale?.buyerName),
    );
    if (openCard != true || !mounted) return;
    if (sale != null) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => ContractScreen(saleId: sale.id!)));
    } else {
      showMessage(ScaffoldMessenger.of(context), 'Bu shartnoma topilmadi — bekor qilingan bo‘lishi mumkin', error: true);
    }
  }

  void _openDebtors() {
    ClientsScreen.requestedTab.value = ClientsScreen.debtorsTab;
    HomeShell.open(context, HomeTab.clients);
  }

  Future<void> _handleMarkAllRead(BuildContext context) async {
    final cubit = context.read<NotificationsCubit>();
    if (cubit.state.unread == 0 || cubit.state.isMarkingAll) return;
    HapticFeedback.mediumImpact();
    await cubit.markAllRead();
    if (context.mounted) {
      showMessage(ScaffoldMessenger.of(context), 'Barcha bildirishnomalar o‘qilgan deb belgilandi');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cubit = context.read<NotificationsCubit>();

    return Scaffold(
      body: Column(
        children: [
          BlocBuilder<NotificationsCubit, NotificationsState>(
            buildWhen: (a, b) => a.unread != b.unread || a.isMarkingAll != b.isMarkingAll,
            builder: (context, state) => ScreenHeader(
              title: 'Bildirishnomalar',
              subtitle: state.unread > 0 ? '${state.unread} ta o‘qilmagan' : null,
              actions: [
                IconButton(
                  tooltip: _searchOpen ? 'Qidiruvni yopish' : 'Qidirish',
                  icon: Icon(
                    _searchOpen ? Icons.search_off_rounded : Icons.search_rounded,
                    size: 22,
                    color: _searchOpen ? c.accent : c.ink,
                  ),
                  onPressed: () {
                    setState(() {
                      _searchOpen = !_searchOpen;
                      if (!_searchOpen) {
                        _searchCtrl.clear();
                        cubit.setSearchQuery('');
                      }
                    });
                  },
                ),
                if (state.unread > 0)
                  TextButton.icon(
                    onPressed: state.isMarkingAll ? null : () => _handleMarkAllRead(context),
                    icon: state.isMarkingAll
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.done_all_rounded, size: 18),
                    label: const Text('Hammasi o‘qildi', style: TextStyle(fontWeight: FontWeight.w700)),
                    style: TextButton.styleFrom(foregroundColor: c.accent),
                  ),
              ],
            ),
          ),
          Expanded(
            child: AppRefresh(
              child: BlocBuilder<NotificationsCubit, NotificationsState>(
                builder: (context, state) {
                  // Bir mijozning shu kundagi to'lovlari bitta kartada.
                  // Har kun ichida eng ko'p kechikkanlar tepada.
                  final sales = context.read<SalesBloc>().state;
                  int lateDays(AppNotification n) {
                    final sale = n.saleId == null ? null : sales.saleById(n.saleId!);
                    if (sale != null) return sales.summaryOf(sale).overdueDays;
                    final m = RegExp(r'(\d+)\s*kun').firstMatch(n.body);
                    return m == null ? 0 : int.parse(m.group(1)!);
                  }

                  final flatItems = _buildFlatItems(groupNotifications(state.visible), lateDays: lateDays);

                  return ValueListenableBuilder<bool>(
                    valueListenable: appRefreshing,
                    builder: (context, refreshing, _) => NotificationListener<ScrollNotification>(
                      // Ro'yxat oxiriga ~400 px qolganda keyingi sahifa so'raladi.
                      onNotification: (n) {
                        if (n.metrics.extentAfter < 400 && state.hasMore && !state.moreError) cubit.loadMore();
                        return false;
                      },
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          // 1. Bugungi holat xulosasi (alohida SalesBloc dan yangilanadi)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                            sliver: SliverToBoxAdapter(child: _TodayDigest(onOpenDebtors: _openDebtors)),
                          ),

                          // 2. Qidiruv paneli (agar ochiq bo'lsa)
                          if (_searchOpen)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                              sliver: SliverToBoxAdapter(
                                child: _NotificationSearchBar(
                                  controller: _searchCtrl,
                                  onChanged: cubit.setSearchQuery,
                                  onClear: () {
                                    _searchCtrl.clear();
                                    cubit.setSearchQuery('');
                                  },
                                ),
                              ),
                            ),

                          // 3. Toifalar filtri (Hammasi, O'qilmagan, Kechikkanlar, To'lovlar)
                          if (state.items.isNotEmpty)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                              sliver: SliverToBoxAdapter(
                                child: _FilterChipsRow(state: state, onSelect: cubit.setFilter),
                              ),
                            ),

                          // 4. Tarmoq xatosi banneri
                          if (state.error != null && state.items.isNotEmpty)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                              sliver: SliverToBoxAdapter(
                                child: ToneBanner(text: state.error!, tone: Tone.bad, icon: Icons.wifi_off_rounded),
                              ),
                            ),

                          // 5. Bo'sh holat, yuklanish skeleti yoki yagona tejamkor ro'yxat.
                          // Pastga tortib yangilanayotganda faqat ro'yxat shimmer bo'ladi (holat va filtrlar joyida).
                          if (refreshing)
                            const SliverToBoxAdapter(
                              child: Padding(padding: EdgeInsets.fromLTRB(16, 12, 16, 32), child: _NotificationSkeletonList()),
                            )
                          else if (state.items.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(16, 24, 16, 32),
                                child: state.loading
                                    ? const _NotificationSkeletonList()
                                    : EmptyHint(
                                        icon: state.error != null ? Icons.wifi_off_rounded : Icons.notifications_none_rounded,
                                        title: state.error ?? 'Serverdan xabar yo‘q',
                                        message: state.error == null
                                            ? 'Kunlik eslatmalar, to‘lovlar va yangi sotuvlar haqida xabarlar shu yerda chiqadi'
                                            : 'Pastga tortib qayta urinib ko‘ring',
                                      ),
                              ),
                            )
                          else if (flatItems.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 36, bottom: 20),
                                child: state.searchQuery.isNotEmpty
                                    ? EmptyHint(
                                        icon: Icons.search_off_rounded,
                                        title: 'Natija topilmadi',
                                        message: '"${state.searchQuery}" bo‘yicha hech qanday xabar topilmadi',
                                      )
                                    : state.unreadOnly || state.filter == NotificationFilter.unread
                                    ? const EmptyHint(icon: Icons.done_all_rounded, title: 'Barcha xabarlar o‘qilgan')
                                    : const EmptyHint(icon: Icons.filter_list_off_rounded, title: 'Ushbu bo‘limda xabarlar yo‘q'),
                              ),
                            )
                          else
                            SliverPadding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate((context, index) {
                                  final item = flatItems[index];
                                  if (item is _DayHeaderItem) {
                                    return _DayHeaderView(title: item.title, count: item.count);
                                  }
                                  if (item is _TileItem && item.group.isGroup) {
                                    final g = item.group;
                                    return RepaintBoundary(
                                      key: ValueKey('group_${g.latest.id}'),
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: _NotificationDismissible(
                                          item: g.latest.copyWith(isRead: !g.hasUnread),
                                          onMarkRead: () => cubit.markAllOf(g.items),
                                          child: _PaymentGroupTile(group: g, onTap: () => _openGroup(g)),
                                        ),
                                      ),
                                    );
                                  }
                                  if (item is _TileItem) {
                                    final n = item.group.latest;
                                    return RepaintBoundary(
                                      key: ValueKey(n.id),
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: _NotificationDismissible(
                                          item: n,
                                          onMarkRead: () => cubit.markRead(n),
                                          child: _NotificationTile(item: n, onTap: () => _open(n)),
                                        ),
                                      ),
                                    );
                                  }
                                  return const SizedBox.shrink();
                                }, childCount: flatItems.length),
                              ),
                            ),

                          if (!refreshing && state.items.isNotEmpty && (state.hasMore || state.loadingMore))
                            SliverToBoxAdapter(
                              child: _LoadMoreFooter(loading: state.loadingMore, failed: state.moreError, onRetry: cubit.loadMore),
                            ),

                          const SliverToBoxAdapter(child: SizedBox(height: 32)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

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
      _Kind.other => _Section.other,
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

enum _Kind { overdue, due, payment, voided, sale, closed, other }

_Kind _kindOf(String type) {
  final t = type.toLowerCase();
  if (t.contains('overdue')) return _Kind.overdue;
  if (t.contains('due')) return _Kind.due;
  if (t.contains('void')) return _Kind.voided;
  if (t.contains('payment')) return _Kind.payment;
  if (t.contains('closed')) return _Kind.closed;
  if (t.contains('sale')) return _Kind.sale;
  return _Kind.other;
}
