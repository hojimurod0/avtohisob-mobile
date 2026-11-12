import '../../../../core/widgets/shimmer.dart';
import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/utils/launchers.dart';
import '../../../sales/domain/logic/insights.dart';
import '../../../sales/presentation/screens/contract_screen.dart';
import '../../domain/logic/client_filters.dart';
import '../widgets/quick_payment.dart';

/// Mijozlar bo'limi: ikki tab — barcha mijozlar va qarzdorlar.
class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key, this.requestedTabNotifier});

  static const debtorsTab = 2;

  /// Boshqa sahifadan kerakli tabni ochish uchun tashqi notifier (ixtiyoriy).
  final ValueNotifier<int?>? requestedTabNotifier;

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

class _ClientsScreenState extends State<ClientsScreen> {
  int _tab = 0;
  late final PageController _pageController;
  bool _isAnimatingPage = false;

  @override
  void initState() {
    super.initState();
    _tab = widget.requestedTabNotifier?.value ?? _tab;
    widget.requestedTabNotifier?.value = null;
    _pageController = PageController(initialPage: _tab);
    widget.requestedTabNotifier?.addListener(_onRequested);
  }

  void _onRequested() {
    final t = widget.requestedTabNotifier?.value;
    if (t == null || !mounted) return;
    widget.requestedTabNotifier?.value = null;
    if (_tab == t) return;
    setState(() => _tab = t);
    if (_pageController.hasClients) _pageController.jumpToPage(t);
  }

  @override
  void dispose() {
    widget.requestedTabNotifier?.removeListener(_onRequested);
    _pageController.dispose();
    super.dispose();
  }

  void _onTabTapped(int i) {
    if (_tab == i) return;
    setState(() => _tab = i);
    _isAnimatingPage = true;
    _pageController.animateToPage(i, duration: Motion.of(context, Motion.medium), curve: Motion.curve).then((_) {
      if (mounted) _isAnimatingPage = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final overdue = context.select<SalesBloc, int>((b) => b.state.overdue.length);
    // 1 oy va undan ko'p muddat — Nasiya; to'liq to'lov — Naqd.
    final planCount = context.select<SalesBloc, int>((b) => b.state.sales.where((s) => !s.isCashLike).length);
    final cashCount = context.select<SalesBloc, int>((b) => b.state.sales.where((s) => s.isCashLike).length);
    final totalSold = context.select<SalesBloc, int>((b) => b.state.sales.length);
    final planDebt = context.select<SalesBloc, int>(
      (b) => b.state.sales.where((s) => !s.isCashLike).fold(0, (a, s) => a + (b.state.summaries[s.id]?.remaining ?? 0)),
    );
    final cashTotal = context.select<SalesBloc, int>((b) => b.state.sales.where((s) => s.isCashLike).fold(0, (a, s) => a + s.price));
    final overdueAmount = context.select<SalesBloc, int>((b) => b.state.overdueTotal);

    Widget card(int i, IconData icon, String label, int badge, String line, Color tone, Color toneBg) => _SummaryCard(
      selected: _tab == i,
      icon: icon,
      label: label,
      badge: badge,
      line: line,
      tone: tone,
      toneBg: toneBg,
      onTap: () => _onTabTapped(i),
    );

    final cards = Column(
      children: [
        Row(
          children: [
            Expanded(
              child: card(0, Icons.credit_card_outlined, 'Nasiya', planCount, 'Qolgan qarz: ${formatMoney(planDebt)}', c.warnInk, c.warnBg),
            ),
            const SizedBox(width: 10),
            Expanded(child: card(1, Icons.payments_outlined, 'Naqd', cashCount, 'Jami: ${formatMoney(cashTotal)}', c.okInk, c.okBg)),
          ],
        ),
        const SizedBox(height: 10),
        card(2, Icons.warning_amber_rounded, 'Qarzdorlar', overdue, 'Kechikkan: ${formatMoney(overdueAmount)}', c.badInk, c.badBg),
      ],
    );
    final hint = switch (_tab) {
      0 => 'Nasiya — oyma-oy bo‘lib to‘lanadigan sotuvlar (1 oylik bo‘lsa ham). Kechikkanlar tepada.',
      1 => 'Naqd — pul to‘liq bir yo‘la berilgan sotuvlar.',
      _ => 'Qarzdorlar — to‘lov muddati o‘tib ketgan mijozlar.',
    };
    return _clientsBody(c, cards, hint, totalSold);
  }

  Widget _clientsBody(AppColors c, Widget cards, String hint, int totalSold) {
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text('Mijozlar', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: -0.4)),
                    ),
                    FilledButton.icon(
                      onPressed: () => openQuickPayment(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: c.accent,
                        foregroundColor: c.onAccent,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      icon: const Icon(Icons.add_card_rounded, size: 20),
                      label: Text(MediaQuery.sizeOf(context).width < 360 ? 'To‘lov' : 'Yangi to‘lov'),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                RichLine(['Jami ', '$totalSold ta', ' mijoz (sotilgan mashina)'], size: 14),
                const SizedBox(height: 12),
                cards,
                const SizedBox(height: 8),
                Text(hint, style: TextStyle(fontSize: 12.5, color: c.muted)),
              ],
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: (i) {
                if (_isAnimatingPage) {
                  if (i == _tab) {
                    _isAnimatingPage = false;
                  }
                  return;
                }
                if (_tab != i) {
                  setState(() => _tab = i);
                }
              },
              children: const [
                _ClientsList(filterType: SaleType.plan),
                _ClientsList(filterType: SaleType.cash),
                _DebtorsList(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Mijozlar ro'yxati (Nasiya yoki Naqd bo'yicha filtrlangan). Naqd — faqat naqd sotuvlar (1 oy va undan ko'p muddat — nasiya).
/// Qidiruv: ism, telefon, mashina nomi yoki davlat raqami, pasport raqami yoki JShShIR.
bool _clientMatches(String query, InventoryState inventory, Sale sale) =>
    matchesClientQuery(query: query, sale: sale, car: inventory.carById(sale.carId));

class _ClientsList extends StatefulWidget {
  const _ClientsList({this.filterType});

  final SaleType? filterType;

  @override
  State<_ClientsList> createState() => _ClientsListState();
}

class _ClientsListState extends State<_ClientsList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String _query = '';

  bool _matches(InventoryState inventory, Sale sale) {
    if (widget.filterType != null && sale.isCashLike != (widget.filterType == SaleType.cash)) return false;
    return _clientMatches(_query, inventory, sale);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final sales = context.watch<SalesBloc>().state;
    final inventory = context.watch<InventoryBloc>().state;

    (DateTime, int) lastActivity(Sale s) {
      var date = s.saleDate;
      var id = 0;
      for (final p in sales.paymentsOf(s.id!)) {
        if (p.isVoided) continue;
        final pid = p.id ?? 0;
        if (p.date.isAfter(date) || (p.date == date && pid > id)) {
          date = p.date;
          id = pid;
        }
      }
      return (date, id);
    }

    final activity = {for (final s in sales.sales) s.id: lastActivity(s)};
    final list = sales.sales.where((s) => _matches(inventory, s)).toList()
      ..sort((a, b) {
        // To'liq yopilgan nasiyalar — eng pastda.
        final ca = a.isPlan && sales.summaryOf(a).isClosed ? 1 : 0;
        final cb = b.isPlan && sales.summaryOf(b).isClosed ? 1 : 0;
        if (ca != cb) return ca - cb;
        // Eng ko'p kun kechikkanlar — eng tepada.
        final late = sales.summaryOf(b).overdueDays.compareTo(sales.summaryOf(a).overdueDays);
        if (late != 0) return late;
        final x = activity[a.id]!, y = activity[b.id]!;
        final byDate = y.$1.compareTo(x.$1);
        return byDate != 0 ? byDate : y.$2.compareTo(x.$2);
      });
    final padding = pagePadding(context);

    final firstLoad = sales.status == LoadStatus.loading && sales.sales.isEmpty;
    return AppRefresh(
      // Yangilanayotganda faqat kartalar shimmer bo'ladi; qidiruv va tablar joyida qoladi.
      child: ValueListenableBuilder<bool>(
        valueListenable: appRefreshing,
        builder: (context, refreshing, _) => CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          cacheExtent: 800,
          slivers: [
            if (sales.sales.isNotEmpty)
              SliverPadding(
                padding: padding.copyWith(top: 14, bottom: 0),
                sliver: SliverToBoxAdapter(
                  child: SearchBox(hint: 'Ism, telefon, mashina yoki pasport', onChanged: (v) => setState(() => _query = v.trim())),
                ),
              ),
            if (refreshing || firstLoad)
              SliverPadding(
                padding: padding.copyWith(top: 16),
                sliver: SliverSkeletonList(count: list.isEmpty ? 4 : list.length.clamp(2, 6), tileHeight: 112, leading: 0),
              )
            else if (list.isEmpty)
              SliverToBoxAdapter(
                child: EmptyHint(
                  icon: widget.filterType == SaleType.cash ? Icons.payments_outlined : Icons.people_outline_rounded,
                  title: _query.isNotEmpty
                      ? 'Hech kim topilmadi'
                      : (widget.filterType == SaleType.cash ? 'Naqd sotuvlar yo‘q' : 'Nasiyaga sotilgan mashina yo‘q'),
                  message: _query.isNotEmpty ? null : 'Sotuv amalga oshirilgach mijoz shu yerda paydo bo‘ladi',
                ),
              )
            else
              SliverPadding(
                padding: padding.copyWith(top: 16),
                sliver: LazySliverList(
                  key: ValueKey(_query),
                  itemCount: list.length,
                  spacing: 10,
                  tileHeight: 112,
                  itemBuilder: (_, i) => _ClientCard(sale: list[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Mijoz kartasi: faqat kerakli narsa — ism, mashina, qolgan qarz va holat.
class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final summary = context.read<SalesBloc>().state.summaryOf(sale);
    final car = context.select<InventoryBloc, String>((b) => b.state.carById(sale.carId)?.model ?? '');
    final isCash = !sale.isPlan;
    // Yopilgan nasiya — to'q ko'k.
    final closedColor = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF93B4FF) : const Color(0xFF1E3A8A);
    final int leftMonths = sale.months > summary.paidMonths ? sale.months - summary.paidMonths : 0;
    final (String status, Color color) = isCash
        ? ('Naqd to‘langan ✓', c.okInk)
        : summary.isClosed
        ? ('Yopilgan ✓', closedColor)
        : summary.isOverdue
        ? ('${summary.overdueDays} kun kechikdi', c.bad)
        : (summary.paidMonths == 0
              ? ('${sale.months} oy ichida beradi', c.muted)
              : leftMonths > 0
              ? ('${sale.months} oy ichida beradi · $leftMonths oy qoldi', c.muted)
              : ('To‘langan ✓', c.okInk));

    final rightTitle = isCash ? 'Narxi' : (summary.isClosed ? '' : 'Jami beradi');
    final rightValue = isCash ? formatShortMoney(sale.price) : (summary.isClosed ? '✓' : formatShortMoney(summary.remaining));
    final rightColor = isCash ? c.okInk : (summary.isClosed ? closedColor : (summary.isOverdue ? c.bad : c.ink));

    return Panel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContractScreen(saleId: sale.id!))),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 54,
            decoration: BoxDecoration(
              color: isCash ? c.okInk : (summary.isOverdue ? c.bad : (summary.isClosed ? closedColor : c.track)),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sale.buyerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                Text(
                  car,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
                Text(
                  status,
                  maxLines: 1,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(rightTitle, style: TextStyle(fontSize: 12, color: c.muted)),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  rightValue,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: rightColor),
                ),
              ),
            ],
          ),
          Icon(Icons.chevron_right_rounded, color: c.icon, size: 20),
        ],
      ),
    );
  }
}

/// Qarzdorlar: oddiy ro'yxat — kim, qaysi mashina, qancha va necha kun kechikdi.
/// Pastida bugun to'lov kuni kelganlar.
class _DebtorsList extends StatefulWidget {
  const _DebtorsList();

  @override
  State<_DebtorsList> createState() => _DebtorsListState();
}

class _DebtorsListState extends State<_DebtorsList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String _query = '';

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.colors;
    final sales = context.watch<SalesBloc>().state;
    final inventory = context.watch<InventoryBloc>().state;
    // Jami summa va soni — hamma kechikkanlar bo'yicha; qidiruv faqat kartalarni saralaydi.
    final total = sales.overdue.fold(0, (sum, s) => sum + sales.summaryOf(s).overdueAmount);
    final overdue = sales.overdue.where((s) => _clientMatches(_query, inventory, s)).toList();
    final today = sales.dueToday.where((s) => _clientMatches(_query, inventory, s)).toList();
    final firstLoad = sales.status == LoadStatus.loading && sales.sales.isEmpty;

    // Birinchi yuklanishda yoki pastga tortib yangilanayotganda — qarzdor kartalari o'rnida shimmer.
    final skeleton = AppRefresh(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [SkeletonColumn(count: (overdue.length + today.length).clamp(3, 6), tileHeight: 76, leading: 0)],
      ),
    );
    if (firstLoad) return skeleton;
    final body = ValueListenableBuilder<bool>(
      valueListenable: appRefreshing,
      builder: (context, refreshing, _) => refreshing ? skeleton : _debtorsBody(c, sales, overdue, today, total),
    );
    if (sales.overdue.isEmpty && sales.dueToday.isEmpty) return body;
    // Qidiruv ro'yxatdan tashqarida: yangilanayotganda ham joyida turadi va yozilgan matn yo'qolmaydi.
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SearchBox(hint: 'Ism, telefon, mashina yoki pasport', onChanged: (v) => setState(() => _query = v.trim())),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _debtorsBody(AppColors c, SalesState sales, List<Sale> overdue, List<Sale> today, int total) {
    if (sales.overdue.isEmpty && sales.dueToday.isEmpty) {
      return AppRefresh(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 60),
            EmptyHint(icon: Icons.check_circle_outline_rounded, title: 'Qarzdor yo‘q', message: 'Hamma mijozlar o‘z vaqtida to‘layapti'),
          ],
        ),
      );
    }
    return AppRefresh(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (sales.overdue.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: c.badBg, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: c.badInk, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${sales.overdue.length} kishi kechiktirgan',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.badInk),
                    ),
                  ),
                  Text(
                    formatSom(total),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.badInk),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final s in overdue) ...[_DebtorCard(saleId: s.id!, late: true), const SizedBox(height: 10)],
          ],
          if (today.isNotEmpty) ...[
            const SizedBox(height: 8),
            const SectionTitle('Bugun to‘lov kuni', size: 16),
            const SizedBox(height: 8),
            for (final s in today) ...[_DebtorCard(saleId: s.id!, late: false), const SizedBox(height: 10)],
          ],
          if (overdue.isEmpty && today.isEmpty) const EmptyHint(icon: Icons.search_off_rounded, title: 'Hech kim topilmadi'),
        ],
      ),
    );
  }
}

class _DebtorCard extends StatelessWidget {
  const _DebtorCard({required this.saleId, required this.late});

  final int saleId;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sales = context.read<SalesBloc>().state;
    final sale = sales.saleById(saleId)!;
    final s = sales.summaryOf(sale);
    // watch: mashinalar ro'yxati keyinroq yuklansa ham karta yangilanadi.
    final car = context.select<InventoryBloc, Car?>((b) => b.state.carById(sale.carId));
    final carLine = [car?.model ?? 'Mashina', if ((car?.plate ?? '').isNotEmpty) car!.plate].join(' · ');
    final amount = late ? s.overdueAmount : (s.next?.left ?? 0);

    return Panel(
      radius: 16,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContractScreen(saleId: saleId))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.buyerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      carLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                    if (sale.buyerPhone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        formatPhoneNumber(sale.buyerPhone),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(amount),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: late ? c.bad : c.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: late ? c.bad.withValues(alpha: 0.12) : c.track,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      late ? '${s.overdueDays} kun kechikdi' : 'bugun to‘laydi',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: late ? c.bad : c.accent),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (sale.buyerPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  // Katta tugmalar: barmoq bilan oson bosiladi.
                  child: FilledButton.icon(
                    onPressed: () => callPhone(context, sale.buyerPhone),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.phone_rounded, size: 22),
                    label: const Text('Qo‘ng‘iroq', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => sendSms(context, sale.buyerPhone, body: reminderText(sale, s)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.ink,
                      side: BorderSide(color: c.accent, width: 1.5),
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(Icons.sms_rounded, size: 22, color: c.accent),
                    label: const Text('SMS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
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

/// Mijozlar bo'limi kartasi (saytdagidek): nomi, soni va asosiy summa. Bosilsa — shu ro'yxat ochiladi.
class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.selected,
    required this.icon,
    required this.label,
    required this.badge,
    required this.line,
    required this.tone,
    required this.toneBg,
    required this.onTap,
  });

  final bool selected;
  final IconData icon;
  final String label;
  final int badge;
  final String line;
  final Color tone;
  final Color toneBg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? toneBg : c.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: selected ? tone : c.line, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: selected ? c.card : toneBg, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, size: 19, color: tone),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c.ink),
                            ),
                          ),
                          if (badge > 0) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: label == 'Qarzdorlar' ? c.badge : c.track,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '$badge',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: label == 'Qarzdorlar' ? Colors.white : c.muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          line,
                          maxLines: 1,
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
