import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/logic/costs.dart';
import '../bloc/profit_cubit.dart';
import '../widgets/profit_bars.dart';
import 'profit_cars_screen.dart';
import 'profit_widgets.dart';
import '../../domain/entities/overhead.dart';
import 'overhead_panel.dart';
import '../../../../core/widgets/shimmer.dart';

/// "Foyda" bo'limi: tanlangan oy / yil / butun davr bo'yicha jami —
/// 1. Olingan narxi, 2. Xarajatlar, 3. Sotilgan narxi, 4. Foyda. Bosilsa — sotilgan mashinalar ro'yxati.
/// Xarajat bu yerda qo'shilmaydi: faqat mashina sahifasida.
class ProfitScreen extends StatelessWidget {
  const ProfitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => ProfitCubit(
        loadExpenses: context.read(),
        getOverheads: context.read(),
        addOverhead: context.read(),
        deleteOverhead: context.read(),
      ),
      child: const _ProfitView(),
    );
  }
}

class _ProfitView extends StatefulWidget {
  const _ProfitView();

  @override
  State<_ProfitView> createState() => _ProfitViewState();
}

class _ProfitViewState extends State<_ProfitView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sync(context);
    });
  }

  /// Ombor va sotuvlar hali yuklanmagan bo'lsa — kutiladi (aks holda bo'sh ro'yxat bilan nollar ko'rinardi).
  void _sync(BuildContext context) {
    final inventory = context.read<InventoryBloc>().state;
    final sales = context.read<SalesBloc>().state;
    if (inventory.status == LoadStatus.loading || sales.status == LoadStatus.loading) return;
    context.read<ProfitCubit>().sync(inventory.cars, sales.sales);
  }

  void _openCars(BuildContext context, ProfitPeriod period) {
    final cubit = context.read<ProfitCubit>();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: ProfitCarsScreen(period: period),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cubit = context.read<ProfitCubit>();
    final state = context.watch<ProfitCubit>().state;
    final cars = context.watch<InventoryBloc>().state.cars;
    final salesState = context.watch<SalesBloc>().state;
    final sales = salesState.sales;
    final cancelled = salesState.cancelled;
    final carsById = {
      for (final car in cars)
        if (car.id != null) car.id!: car,
    };
    final period = state.period;
    final summary = summarizeProfit(sales: sales, cars: carsById, expenses: state.expenses, period: period, cancelled: cancelled);
    final now = today();
    final months = monthlyProfit(
      sales: sales,
      cars: carsById,
      expenses: state.expenses,
      months: chartMonths(period, now),
      cancelled: cancelled,
    );

    return MultiBlocListener(
      listeners: [
        BlocListener<InventoryBloc, InventoryState>(
          listenWhen: (a, b) => a.cars != b.cars || a.status != b.status,
          listener: (context, _) => _sync(context),
        ),
        BlocListener<SalesBloc, SalesState>(
          listenWhen: (a, b) => a.sales != b.sales || a.status != b.status,
          listener: (context, _) => _sync(context),
        ),
      ],
      child: Column(
        children: [
          const PageTitle(
            title: 'Foyda va xarajatlar',
            subtitle: Subtitle('Olingan narxi + xarajatlar → sotilgan narxi → foyda'),
          ),
          Expanded(
            child: AppRefresh(
              onRefresh: cubit.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pagePadding(context, top: 8, bottom: 28, maxWidth: 720),
                children: [
                  PeriodBar(period: period, now: now),
                  const SizedBox(height: 14),
                  if (!state.ready)
                    const SkeletonColumn(count: 3, tileHeight: 120, leading: 0, trailing: false)
                  else ...[
                    ProfitSummaryCard(
                      summary: summary,
                      period: period,
                      overhead: overheadFor(period, state.overheads),
                      onTap: () => _openCars(context, period),
                    ),
                    if (state.loading) ...[const SizedBox(height: 10), const LinearProgressIndicator(minHeight: 2)],
                    if (summary.missingPurchaseCount > 0) ...[
                      const SizedBox(height: 12),
                      ToneBanner(
                        tone: Tone.warn,
                        icon: Icons.info_outline_rounded,
                        text: '${summary.missingPurchaseCount} ta mashinaning olingan narxi yo‘q — hisobga kirmadi.',
                        onTap: () => _openCars(context, period),
                      ),
                    ],
                    const SizedBox(height: 16),
                    OverheadPanel(items: state.overheads, period: period, profit: summary.profit),
                    const SizedBox(height: 16),
                    Panel(
                      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SectionTitle('Oyma-oy foyda', size: 16),
                          const SizedBox(height: 10),
                          ProfitBars(
                            items: months,
                            height: 100,
                            selected: period.mode == ProfitMode.month ? period : null,
                            onPick: cubit.openPeriod,
                          ),
                          const SizedBox(height: 6),
                          Text('Ustunni bossangiz, o‘sha oy ochiladi.', style: TextStyle(fontSize: 12.5, color: c.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    HowItWorks(legacyCount: summary.legacyCount),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
