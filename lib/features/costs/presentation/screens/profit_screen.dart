import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/header_actions.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/logic/costs.dart';
import '../bloc/profit_cubit.dart';
import '../widgets/profit_bars.dart';
import 'profit_cars_screen.dart';

/// "Foyda" bo'limi: tanlangan oy / yil / butun davr bo'yicha jami —
/// 1. Olingan narxi, 2. Xarajatlar, 3. Sotilgan narxi, 4. Foyda. Bosilsa — sotilgan mashinalar ro'yxati.
/// Xarajat bu yerda qo'shilmaydi: faqat mashina sahifasida.
class ProfitScreen extends StatelessWidget {
  const ProfitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfitCubit(loadExpenses: sl()),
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
    final sales = context.watch<SalesBloc>().state.sales;
    final carsById = {
      for (final car in cars)
        if (car.id != null) car.id!: car,
    };
    final period = state.period;
    final summary = summarizeProfit(sales: sales, cars: carsById, expenses: state.expenses, period: period);
    final now = today();
    final months = monthlyProfit(sales: sales, cars: carsById, expenses: state.expenses, months: chartMonths(period, now));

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
          const PageTitle(title: 'Foyda', trailing: NotificationBellButton()),
          Expanded(
            child: AppRefresh(
              onRefresh: cubit.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pagePadding(context, top: 8, bottom: 28, maxWidth: 720),
                children: [
                  _PeriodBar(period: period, now: now),
                  const SizedBox(height: 14),
                  if (!state.ready)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else ...[
                    ProfitSummaryCard(summary: summary, period: period, onTap: () => _openCars(context, period)),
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
                    _HowItWorks(legacyCount: summary.legacyCount),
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

/// Oy / Yil / Hammasi va oldingi-keyingi davr.
class _PeriodBar extends StatelessWidget {
  const _PeriodBar({required this.period, required this.now});

  final ProfitPeriod period;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cubit = context.read<ProfitCubit>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final (mode, label) in const [(ProfitMode.month, 'Oy'), (ProfitMode.year, 'Yil'), (ProfitMode.all, 'Hammasi')]) ...[
              if (mode != ProfitMode.month) const SizedBox(width: 8),
              Expanded(
                child: ChoiceButton(label: label, height: 42, selected: period.mode == mode, onTap: () => cubit.setMode(mode)),
              ),
            ],
          ],
        ),
        if (period.mode != ProfitMode.all) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(tooltip: 'Oldingi', onPressed: () => cubit.shift(-1), icon: const Icon(Icons.chevron_left_rounded)),
              Expanded(
                child: Text(
                  period.label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink),
                ),
              ),
              IconButton(
                tooltip: 'Keyingi',
                onPressed: period.isBefore(now) ? () => cubit.shift(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Davr jami: 1. Olingan narxi, 2. Xarajatlar, 3. Sotilgan narxi, 4. Foyda (3 − 1 − 2).
/// [onTap] berilsa — pastida "Sotilgan mashinalar ›" (butun karta bosiladi).
class ProfitSummaryCard extends StatelessWidget {
  const ProfitSummaryCard({super.key, required this.summary, required this.period, this.onTap});

  final ProfitSummary summary;
  final ProfitPeriod period;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final loss = summary.profit < 0;
    final tint = loss ? c.bad : c.okInk;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${period.label} · ${summary.countedCount} ta mashina sotildi',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
          ),
          const SizedBox(height: 4),
          _SumRow(number: 1, label: 'Olingan narxi', value: summary.purchase),
          _SumRow(number: 2, label: 'Xarajatlar', value: summary.expenses),
          _SumRow(number: 3, label: 'Sotilgan narxi', value: summary.revenue),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tint.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                _NumberDot(number: 4, color: tint),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loss ? 'Zarar' : 'Foyda',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: tint),
                      ),
                      Text('3 − 1 − 2', style: TextStyle(fontSize: 12, color: c.muted)),
                    ],
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatMoney(summary.profit),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: tint,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Icons.directions_car_outlined, size: 18, color: c.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Sotilgan mashinalar · ${summary.rows.length} ta',
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: c.accent),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.accent),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _NumberDot extends StatelessWidget {
  const _NumberDot({required this.number, required this.color});

  final int number;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 24,
    height: 24,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: color.withValues(alpha: 0.15), shape: BoxShape.circle),
    child: Text(
      '$number',
      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: color),
    ),
  );
}

class _SumRow extends StatelessWidget {
  const _SumRow({required this.number, required this.label, required this.value});

  final int number;
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          _NumberDot(number: number, color: c.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
            ),
          ),
          Text(
            formatMoney(value),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ],
      ),
    );
  }
}

/// "Qanday hisoblanadi?": qisqa izohlar sahifa oxirida.
class _HowItWorks extends StatelessWidget {
  const _HowItWorks({required this.legacyCount});

  final int legacyCount;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 13, color: c.muted, height: 1.4)),
          ),
        ],
      ),
    );
    return Panel(
      color: c.track,
      border: false,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Qanday hisoblanadi?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink),
          ),
          line(Icons.calculate_outlined, 'Foyda = sotilgan narxi − olingan narxi − xarajatlar.'),
          line(Icons.build_outlined, 'Xarajat (ta’mir, hujjat...) mashina sahifasida qo‘shiladi va mashina sotilgan oyda hisobga kiradi.'),
          if (legacyCount > 0) line(Icons.history_rounded, '$legacyCount ta avvalgi (ilovadan oldin sotilgan) mashina hisobga kirmaydi.'),
        ],
      ),
    );
  }
}
