import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/date_sheet.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/entities/overhead.dart';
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
          const PageTitle(
            title: 'Foyda va xarajatlar',
            subtitle: _Subtitle('Olingan narxi + xarajatlar → sotilgan narxi → foyda'),
          ),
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
                    _OverheadPanel(items: state.overheads, period: period, profit: summary.profit),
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
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              '${period.label} · ${summary.countedCount} ta mashina sotildi',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.muted),
            ),
          ),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.55,
            children: [
              _StepTile(step: 1, label: 'Olingan narxi', value: summary.purchase, color: c.ink),
              _StepTile(step: 2, label: 'Xarajatlar', value: summary.expenses, color: c.warnInk),
              _StepTile(step: 3, label: 'Sotilgan narxi', value: summary.revenue, color: c.ink),
              _StepTile(
                step: 4,
                label: loss ? 'Zarar' : 'Foyda',
                value: summary.profit,
                color: loss ? c.badInk : c.okInk,
                background: loss ? c.badBg : c.okBg,
              ),
            ],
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

class _SumRow extends StatelessWidget {
  const _SumRow({required this.label, required this.value});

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

/// Umumiy xarajatlar (serverda, saytdagi bilan bir xil): tanlangan davrdagi yozuvlar, qo'shish, o'chirish
/// va sof foyda (mashinalar foydasi − umumiy xarajat).
class _OverheadPanel extends StatelessWidget {
  const _OverheadPanel({required this.items, required this.period, required this.profit});

  final List<Overhead> items;
  final ProfitPeriod period;
  final int profit;

  Future<void> _add(BuildContext context) async {
    final cubit = context.read<ProfitCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final result = await showModalBottomSheet<_OverheadDraft>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _AddOverheadSheet(),
    );
    if (result == null) return;
    final error = await cubit.addOverhead(category: result.category, amount: result.amount, date: result.date, note: result.note);
    showMessage(messenger, error ?? 'Xarajat qo‘shildi', error: error != null);
  }

  Future<void> _remove(BuildContext context, Overhead o) async {
    final cubit = context.read<ProfitCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final error = await cubit.removeOverhead(o.id);
    showMessage(messenger, error ?? 'Xarajat o‘chirildi', error: error != null);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shown = [
      for (final o in items)
        if (period.contains(o.date)) o,
    ];
    final overhead = overheadFor(period, items);
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(child: SectionTitle('Umumiy xarajatlar', size: 16)),
              TextButton.icon(
                onPressed: () => _add(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Qo‘shish'),
              ),
            ],
          ),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                'Bu davrda yo‘q. Ijara, oylik maosh, reklama va h.k. qo‘shing — foyda shundan kamayadi.',
                style: TextStyle(fontSize: 13, color: c.muted),
              ),
            ),
          for (final o in shown)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.category, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                        Text(
                          o.note.isEmpty ? formatDate(o.date) : '${formatDate(o.date)} · ${o.note}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(formatMoney(o.amount), style: TextStyle(fontSize: 14, color: c.muted)),
                  IconButton(
                    tooltip: 'O‘chirish',
                    icon: Icon(Icons.close_rounded, size: 18, color: c.icon),
                    onPressed: () => _remove(context, o),
                  ),
                ],
              ),
            ),
          if (shown.isNotEmpty) ...[
            const SizedBox(height: 8),
            _SumRow(label: 'Mashinalar foydasi', value: profit),
            _SumRow(label: 'Umumiy xarajat', value: -overhead),
            _SumRow(label: 'Sof foyda', value: profit - overhead),
          ],
        ],
      ),
    );
  }
}

class _OverheadDraft {
  const _OverheadDraft({required this.category, required this.amount, required this.date, required this.note});

  final String category;
  final int amount;
  final DateTime date;
  final String note;
}

class _AddOverheadSheet extends StatefulWidget {
  const _AddOverheadSheet();

  @override
  State<_AddOverheadSheet> createState() => _AddOverheadSheetState();
}

class _AddOverheadSheetState extends State<_AddOverheadSheet> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  var _category = overheadCategories.first;
  var _date = today();

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await pickDate(context, title: 'Xarajat sanasi', initial: _date, first: DateTime(2015), last: today());
    if (d != null && mounted) setState(() => _date = d);
  }

  void _save() {
    final amount = parseMoney(_amount.text);
    if (amount <= 0) return;
    Navigator.pop(context, _OverheadDraft(category: _category, amount: amount, date: _date, note: _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionTitle('Umumiy xarajat qo‘shish', size: 17),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final name in overheadCategories)
                ChoiceChip(label: Text(name), selected: _category == name, onSelected: (_) => setState(() => _category = name)),
            ],
          ),
          const SizedBox(height: 14),
          LabeledField(label: 'Summa', controller: _amount, money: true, hint: '0'),
          const SizedBox(height: 12),
          LabeledField(label: 'Izoh (ixtiyoriy)', controller: _note, hint: 'Masalan: noyabr oyi uchun', maxLength: 200),
          const SizedBox(height: 4),
          InkWell(
            onTap: _pickDate,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(child: Text('Sana', style: TextStyle(fontSize: 15, color: c.muted))),
                  Text(formatDate(_date), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink)),
                  const SizedBox(width: 6),
                  Icon(Icons.calendar_today_rounded, size: 16, color: c.icon),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          BigButton(label: 'Saqlash', icon: Icons.check_rounded, onPressed: _save),
        ],
      ),
    );
  }
}

class _Subtitle extends StatelessWidget {
  const _Subtitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: TextStyle(fontSize: 13.5, color: context.colors.muted));
}

/// Foyda hisobining bir bosqichi: raqam, nom va summa (saytdagi plitkalar kabi).
class _StepTile extends StatelessWidget {
  const _StepTile({required this.step, required this.label, required this.value, required this.color, this.background});

  final int step;
  final String label;
  final int value;
  final Color color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background ?? c.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: background != null ? color.withValues(alpha: 0.35) : c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('$step.', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink)),
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(value),
              maxLines: 1,
              style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}
