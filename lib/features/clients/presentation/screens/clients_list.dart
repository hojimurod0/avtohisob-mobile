import '../../../../core/widgets/shimmer.dart';
import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../sales/presentation/screens/contract_screen.dart';
import 'clients_query.dart';

class ClientsList extends StatefulWidget {
  const ClientsList({super.key, this.filterType});

  final SaleType? filterType;

  @override
  State<ClientsList> createState() => _ClientsListState();
}

class _ClientsListState extends State<ClientsList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String _query = '';

  bool _matches(InventoryState inventory, Sale sale) {
    if (widget.filterType != null && sale.isCashLike != (widget.filterType == SaleType.cash)) return false;
    return clientMatches(_query, inventory, sale);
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
                  itemBuilder: (_, i) => ClientCard(sale: list[i]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Mijoz kartasi: faqat kerakli narsa — ism, mashina, qolgan qarz va holat.
class ClientCard extends StatelessWidget {
  const ClientCard({super.key, required this.sale});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final summary = context.read<SalesBloc>().state.summaryOf(sale);
    final car = context.select<InventoryBloc, String>((b) => b.state.carById(sale.carId)?.model ?? '');
    final isCash = !sale.isPlan;
    // Yopilgan nasiya — to'q ko'k.
    final closedColor = c.closed;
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
