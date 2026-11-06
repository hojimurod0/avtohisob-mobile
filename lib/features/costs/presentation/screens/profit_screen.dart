import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/header_actions.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../cars/presentation/screens/car_detail_screen.dart';
import '../../../cars/presentation/screens/cars_screen.dart' show PlateBadge;
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/logic/costs.dart';
import '../bloc/profit_cubit.dart';
import '../widgets/car_costs_card.dart' show canDeleteCosts;
import '../widgets/expense_sheets.dart';
import '../widgets/profit_bars.dart';

/// "Foyda va xarajatlar": Olingan narxi + Qilingan xarajatlar → Sotilgan narxi = Foyda.
/// Oddiy va tushunarli — foizlarsiz, ortiqcha ko'rsatkichsiz (saytdagi sahifa bilan bir xil hisob).
class ProfitScreen extends StatelessWidget {
  const ProfitScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProfitCubit(loadExpenses: sl(), getOverheads: sl(), addOverhead: sl(), deleteOverhead: sl())..loadOverheads(),
      child: ActionFeedback<ProfitCubit, ProfitState>(select: (s) => s.action, child: const _ProfitView()),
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

  void _sync(BuildContext context) =>
      context.read<ProfitCubit>().sync(context.read<InventoryBloc>().state.cars, context.read<SalesBloc>().state.sales);

  Future<void> _addOverhead(BuildContext context) async {
    final cubit = context.read<ProfitCubit>();
    final input = await showOverheadSheet(context);
    if (input != null) await cubit.addOverhead(category: input.title, amount: input.amount, date: input.date, note: input.note);
  }

  Future<void> _deleteOverhead(BuildContext context, ExpenseLine line) async {
    final cubit = context.read<ProfitCubit>();
    final ok = await confirmAction(
      context,
      title: 'Xarajatni o‘chirish',
      message: '${line.title} — ${formatMoney(line.amount)}',
      confirmLabel: 'O‘chirish',
      destructive: true,
    );
    if (ok) await cubit.deleteOverhead(line.overheadId!);
  }

  void _openCar(BuildContext context, int carId) =>
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => CarDetailScreen(carId: carId)));

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ProfitCubit>();
    final state = context.watch<ProfitCubit>().state;
    final cars = context.watch<InventoryBloc>().state.cars;
    final sales = context.watch<SalesBloc>().state.sales;
    final carsById = {for (final c in cars) if (c.id != null) c.id!: c};
    final period = state.period;
    final summary = summarizeProfit(sales: sales, cars: carsById, expenses: state.expenses, overheads: state.overheads, period: period);
    final now = today();
    final months = monthlyProfit(
      sales: sales,
      cars: carsById,
      expenses: state.expenses,
      overheads: state.overheads,
      months: chartMonths(period, now),
    );
    final stock = stockExpenses(stock: cars.where((c) => c.inStock), expenses: state.expenses);

    return MultiBlocListener(
      listeners: [
        BlocListener<InventoryBloc, InventoryState>(listenWhen: (a, b) => a.cars != b.cars, listener: (context, _) => _sync(context)),
        BlocListener<SalesBloc, SalesState>(listenWhen: (a, b) => a.sales != b.sales, listener: (context, _) => _sync(context)),
      ],
      child: Column(
        children: [
          const PageTitle(title: 'Foyda va xarajatlar', trailing: NotificationBellButton()),
          Expanded(
            child: AppRefresh(
              onRefresh: cubit.refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pagePadding(context, top: 8, bottom: 28, maxWidth: 900),
                children: [
                  _PeriodBar(period: period, now: now),
                  const SizedBox(height: 14),
                  _Formula(summary: summary, period: period),
                  if (state.loading) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(minHeight: 2),
                  ],
                  const SizedBox(height: 12),
                  _Note(stockAmount: stock.amount, stockCars: stock.cars),
                  if (summary.missingPurchaseCount > 0) ...[
                    const SizedBox(height: 10),
                    ToneBanner(
                      tone: Tone.warn,
                      icon: Icons.info_outline_rounded,
                      text:
                          '${summary.missingPurchaseCount} ta sotilgan mashinaning olingan narxi kiritilmagan, shuning uchun ular hisobga '
                          'qo‘shilmadi. Jadvaldagi mashinani bosib, olingan narxini kiriting.',
                    ),
                  ],
                  if (summary.legacyCount > 0) ...[
                    const SizedBox(height: 10),
                    Text(
                      '${summary.legacyCount} ta avvalgi (ilovadan oldin sotilgan) mashina foydaga qo‘shilmaydi — '
                      'ularning olingan narxi yo‘q.',
                      style: TextStyle(fontSize: 13, color: context.colors.muted, height: 1.4),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Panel(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionTitle('Oyma-oy foyda', size: 16),
                        const SizedBox(height: 12),
                        ProfitBars(
                          items: months,
                          selected: period.mode == ProfitMode.month ? period : null,
                          onPick: cubit.openPeriod,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Ustunni bossangiz, o‘sha oy hisoboti ochiladi.',
                          style: TextStyle(fontSize: 12.5, color: context.colors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SoldTable(summary: summary, onOpen: (id) => _openCar(context, id)),
                  const SizedBox(height: 16),
                  _ExpensesPanel(
                    summary: summary,
                    period: period,
                    canDelete: canDeleteCosts(context),
                    onAdd: () => _addOverhead(context),
                    onDelete: (l) => _deleteOverhead(context, l),
                    onOpenCar: (id) => _openCar(context, id),
                  ),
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
              IconButton(
                tooltip: 'Oldingi',
                onPressed: () => cubit.shift(-1),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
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

/// To'rt quti: 1. Olingan narxi + 2. Qilingan xarajatlar → 3. Sotilgan narxi = 4. Foyda.
class _Formula extends StatelessWidget {
  const _Formula({required this.summary, required this.period});

  final ProfitSummary summary;
  final ProfitPeriod period;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final counted = summary.countedCount;
    final loss = summary.profit < 0;
    final boxes = [
      _Box(op: null, title: '1. Olingan narxi', value: summary.purchase, note: '$counted ta mashina olingan narxi'),
      _Box(
        op: '+',
        title: '2. Qilingan xarajatlar',
        value: summary.expenses,
        note: 'mashinaga ${formatMoney(summary.carExpenses)} · umumiy ${formatMoney(summary.overheads)}',
        color: c.warnInk,
      ),
      _Box(op: '→', title: '3. Sotilgan narxi', value: summary.revenue, note: '$counted ta mashina sotildi'),
      _Box(
        op: '=',
        title: '4. ${loss ? 'Zarar' : 'Foyda'}',
        value: summary.profit,
        note: period.label,
        color: loss ? c.bad : c.okInk,
        highlight: true,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 640) {
          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < boxes.length; i++) ...[if (i > 0) const SizedBox(width: 8), Expanded(child: boxes[i])],
              ],
            ),
          );
        }
        Widget pair(Widget a, Widget b) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: a),
              const SizedBox(width: 8),
              Expanded(child: b),
            ],
          ),
        );
        return Column(children: [pair(boxes[0], boxes[1]), const SizedBox(height: 8), pair(boxes[2], boxes[3])]);
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.op, required this.title, required this.value, required this.note, this.color, this.highlight = false});

  /// Oldidagi amal belgisi (+, →, =).
  final String? op;
  final String title;
  final int value;
  final String note;
  final Color? color;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tint = color ?? c.ink;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: highlight ? tint.withValues(alpha: 0.08) : c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: highlight ? tint.withValues(alpha: 0.35) : c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (op != null) ...[
                Text(op!, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.accent)),
                const SizedBox(width: 5),
              ],
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: c.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(value),
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: tint,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(note, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: c.muted)),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.stockAmount, required this.stockCars});

  final int stockAmount;
  final int stockCars;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return RichLine(
      [
        'Mashinaga ketgan xarajat (ta’mir, hujjat va h.k.) o‘sha mashina ',
        'sotilgandan keyin',
        // RichLine: toq o'rindagi bo'laklar qalin — shuning uchun oddiy matn bitta bo'lakda.
        ' foyda hisobiga qo‘shiladi.${stockAmount > 0 ? ' Omborda turgan $stockCars ta mashinaga hozircha ' : ''}',
        if (stockAmount > 0) ...[
          formatMoney(stockAmount),
          ' xarajat qilingan — ular sotilgach hisobga kiradi.',
        ],
      ],
      size: 13,
      color: c.muted,
    );
  }
}

/// Sotilgan mashinalar jadvali: Olingan narxi, Xarajat, Sotilgan narxi, Foyda.
class _SoldTable extends StatelessWidget {
  const _SoldTable({required this.summary, required this.onOpen});

  final ProfitSummary summary;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final rows = summary.rows;
    return Panel(
      padding: const EdgeInsets.fromLTRB(0, 14, 0, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: [
                const Expanded(child: SectionTitle('Sotilgan mashinalar', size: 16)),
                Text('${rows.length} ta', style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          if (rows.isEmpty)
            const EmptyHint(icon: Icons.trending_up_rounded, title: 'Bu davrda sotuv yo‘q', message: 'Boshqa oy yoki yilni tanlang')
          else ...[
            const SizedBox(height: 10),
            Container(
              color: c.track,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: const _NumbersRow(
                header: true,
                cells: ['Olingan narxi', 'Xarajat', 'Sotilgan narxi', 'Foyda'],
              ),
            ),
            for (final r in rows)
              InkWell(
                onTap: () => onOpen(r.sale.carId),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.divider))),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              r.car?.model ?? 'Mashina',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                            ),
                          ),
                          if ((r.car?.plate ?? '').isNotEmpty) ...[const SizedBox(width: 8), PlateBadge(plate: r.car!.plate)],
                          const Spacer(),
                          Text(formatDate(r.sale.saleDate), style: TextStyle(fontSize: 12, color: c.muted)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (r.cost.known)
                        _NumbersRow(
                          cells: [
                            formatMoney(r.cost.purchase),
                            r.cost.extra > 0 ? formatMoney(r.cost.extra) : '—',
                            formatMoney(r.revenue),
                            formatMoney(r.profit!),
                          ],
                          profit: r.profit,
                        )
                      else
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                r.cost.loaded ? 'Olingan narxi kiritilmagan →' : 'Yuklanmoqda…',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: r.cost.loaded ? c.warnInk : c.muted),
                              ),
                            ),
                            Text(
                              formatMoney(r.revenue),
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Jami', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  _NumbersRow(
                    cells: [
                      formatMoney(summary.purchase),
                      formatMoney(summary.carExpenses),
                      formatMoney(summary.revenue),
                      formatMoney(summary.carsProfit),
                    ],
                    profit: summary.carsProfit,
                    bold: true,
                  ),
                  if (summary.overheads > 0) ...[
                    const SizedBox(height: 8),
                    RichLine(
                      [
                        'Jadvaldagi foyda — mashinalar bo‘yicha. Umumiy xarajatlar (${formatMoney(summary.overheads)}) ayirilgach, yakuniy foyda: ',
                        formatMoney(summary.profit),
                      ],
                      size: 12.5,
                      strongColor: summary.profit < 0 ? c.bad : c.okInk,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// To'rt ustunli raqamlar qatori (o'ngga tekislangan).
class _NumbersRow extends StatelessWidget {
  const _NumbersRow({required this.cells, this.header = false, this.profit, this.bold = false});

  final List<String> cells;
  final bool header;

  /// Oxirgi ustun rangi: foyda — yashil, zarar — qizil.
  final int? profit;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        for (var i = 0; i < cells.length; i++)
          Expanded(
            child: Text(
              cells[i],
              textAlign: TextAlign.end,
              maxLines: 2,
              style: header
                  ? TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: c.muted)
                  : TextStyle(
                      fontSize: 13.5,
                      fontWeight: i == cells.length - 1 || bold ? FontWeight.w800 : FontWeight.w500,
                      color: i == cells.length - 1 && profit != null ? (profit! < 0 ? c.bad : c.okInk) : c.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
            ),
          ),
      ],
    );
  }
}

/// Xarajatlar: shu davrda sotilgan mashinalar xarajatlari va umumiy xarajatlar.
class _ExpensesPanel extends StatelessWidget {
  const _ExpensesPanel({
    required this.summary,
    required this.period,
    required this.canDelete,
    required this.onAdd,
    required this.onDelete,
    required this.onOpenCar,
  });

  final ProfitSummary summary;
  final ProfitPeriod period;
  final bool canDelete;
  final VoidCallback onAdd;
  final ValueChanged<ExpenseLine> onDelete;
  final ValueChanged<int> onOpenCar;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final lines = summary.lines;
    return Panel(
      padding: const EdgeInsets.fromLTRB(14, 14, 6, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                const Expanded(child: SectionTitle('Xarajatlar', size: 16)),
                Text(
                  formatMoney(summary.expenses),
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: c.warnInk),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (lines.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text('${period.label} uchun xarajat yo‘q', style: TextStyle(fontSize: 13.5, color: c.muted)),
            ),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(color: l.carId != null ? c.okBg : c.warnBg, borderRadius: BorderRadius.circular(10)),
                    child: Icon(
                      l.carId != null ? Icons.build_outlined : Icons.receipt_long_outlined,
                      size: 17,
                      color: l.carId != null ? c.accent : c.warnInk,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                        ),
                        Text(
                          '${l.subtitle} · ${formatDate(l.date)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    formatMoney(l.amount),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                  ),
                  if (l.carId != null)
                    IconButton(
                      tooltip: 'Mashina sahifasi',
                      onPressed: () => onOpenCar(l.carId!),
                      icon: Icon(Icons.directions_car_outlined, size: 19, color: c.muted),
                    )
                  else if (canDelete)
                    IconButton(
                      tooltip: 'O‘chirish',
                      onPressed: () => onDelete(l),
                      icon: Icon(Icons.delete_outline_rounded, size: 19, color: c.muted),
                    )
                  else
                    const SizedBox(width: 12),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              onPressed: onAdd,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.accent,
                side: BorderSide(color: c.line),
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Xarajat qo‘shish'),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              'Mashinaga oid xarajat (ta’mir, hujjat) — mashina sahifasida qo‘shiladi. '
              'Umumiy xarajatlar (ijara, oylik...) hozircha shu telefonda saqlanadi.',
              style: TextStyle(fontSize: 12, color: c.muted, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
