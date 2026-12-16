import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../app/app_refresh.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/shimmer.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart' show LoadStatus;
import '../../../costs/presentation/widgets/profit_bars.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/logic/reports_summary.dart';
import '../bloc/cash_report_cubit.dart';
import '../widgets/report_status.dart';

/// Hisobot (saytdagidek): Hammasi / Nasiya / Naqd — jami tushgan pul, plitkalar va oyma-oy diagramma.
/// Tushum — serverdan (`GET /reports/profit`, BL-01); qarz plitkalari — sotuvlardan.
class AvtoHisobScreen extends StatelessWidget {
  const AvtoHisobScreen({super.key, this.active = true});

  /// Bo'lim ekranda ko'rinib turibdi (ko'rinmaguncha hisobot so'ralmaydi).
  final bool active;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (context) => CashReportCubit(getReport: context.read()),
    child: _AvtoHisobView(active: active),
  );
}

class _AvtoHisobView extends StatefulWidget {
  const _AvtoHisobView({required this.active});

  final bool active;

  @override
  State<_AvtoHisobView> createState() => _AvtoHisobScreenState();
}

class _AvtoHisobScreenState extends State<_AvtoHisobView> {
  ReportsTab _tab = ReportsTab.all;

  @override
  void initState() {
    super.initState();
    context.read<CashReportCubit>().setActive(widget.active);
  }

  @override
  void didUpdateWidget(covariant _AvtoHisobView old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) context.read<CashReportCubit>().setActive(widget.active);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = context.watch<SalesBloc>().state;
    final cubit = context.read<CashReportCubit>();
    final r = context.watch<CashReportCubit>().state;
    final all = r.all;
    final todayView = r.today;
    final summary = buildReportsSummary(
      all: all.report,
      today: todayView.report,
      sales: s.sales,
      summaries: s.summaries,
      overdueAmount: s.overdueTotal,
      overdueCount: s.overdue.length,
      tab: _tab,
      now: r.day,
    );
    // Xato yoki internetsiz nusxa: avval butun davr hisoboti, u yaxshi bo'lsa — bugungisi.
    final status = all.error != null || all.offline ? all : todayView;
    final loading = all.loading || todayView.loading;

    final tiles = <Widget>[
      _Tile(
        icon: Icons.payments_outlined,
        tone: c.okInk,
        toneBg: c.okBg,
        label: 'Bugun tushdi',
        value: summary.todayAmount,
        note: summary.todayAmount == 0 ? 'Hali to‘lov yo‘q' : null,
        loading: todayView.report == null && todayView.error == null,
      ),
      _Tile(
        icon: Icons.calendar_month_outlined,
        tone: c.okInk,
        toneBg: c.okBg,
        label: 'Shu oy tushdi',
        value: summary.thisMonthAmount,
        loading: all.report == null && all.error == null,
      ),
      if (_tab != ReportsTab.cash) ...[
        _Tile(
          icon: Icons.account_balance_wallet_outlined,
          tone: c.warnInk,
          toneBg: c.warnBg,
          label: 'Ko‘chadagi pul',
          value: summary.remaining,
          note: 'Mijozlar hali to‘lashi kerak',
        ),
        _Tile(
          icon: Icons.warning_amber_rounded,
          tone: c.badInk,
          toneBg: c.badBg,
          label: 'Kechikkan',
          value: summary.overdueAmount,
          note: '${summary.overdueCount} ta mijoz',
        ),
      ],
    ];

    return BlocListener<SalesBloc, SalesState>(
      // Sotuv, to'lov yoki bekor qilish o'zgardi (yoki yarim tun) — server hisoboti qayta so'raladi.
      listenWhen: (a, b) =>
          b.status != LoadStatus.loading &&
          a.status != LoadStatus.loading &&
          (a.sales != b.sales || a.cancelled != b.cancelled || a.payments != b.payments || a.asOf != b.asOf),
      listener: (context, _) => cubit.reload(),
      child: Column(
        children: [
          PageTitle(
            title: 'Hisobot',
            subtitle: Text(
              'Naqd va nasiya pullari birga — qancha tushdi va ko‘chada qancha qoldi',
              style: TextStyle(fontSize: 13.5, color: c.muted),
            ),
          ),
          Expanded(
            child: AppRefresh(
              onRefresh: cubit.reload,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: pagePadding(context, top: 12, bottom: 28, maxWidth: 720),
                // Birinchi yuklanishda (ma'lumot hali kelmagan) — shimmer.
                children: s.status == LoadStatus.loading && s.sales.isEmpty
                    ? const [SkeletonColumn(count: 4, tileHeight: 96, leading: 0, trailing: false)]
                    : [
                        SegmentedButton<ReportsTab>(
                          showSelectedIcon: false,
                          // Tor telefonda (≤ 400 px) belgilarsiz — "Hammasi" ikki qatorga bo'linmasin.
                          segments: [
                            for (final (tab, icon, label) in const [
                              (ReportsTab.all, Icons.layers_outlined, 'Hammasi'),
                              (ReportsTab.plan, Icons.credit_card_outlined, 'Nasiya'),
                              (ReportsTab.cash, Icons.payments_outlined, 'Naqd'),
                            ])
                              ButtonSegment(
                                value: tab,
                                icon: MediaQuery.sizeOf(context).width > 400 ? Icon(icon, size: 18) : null,
                                label: Text(label, maxLines: 1, softWrap: false),
                              ),
                          ],
                          selected: {_tab},
                          onSelectionChanged: (v) => setState(() => _tab = v.first),
                        ),
                        const SizedBox(height: 14),
                        ReportStatusBanner(view: status, onRetry: cubit.retry),
                        Container(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                          decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(16)),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(summary.heroLabel, style: TextStyle(fontSize: 13.5, color: c.heroMuted)),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  // Server hisoboti yo'q (yuklanmoqda / xato) — raqam emas, chiziqcha.
                                  summary.totalAmount == null ? '—' : formatMoney(summary.totalAmount!),
                                  maxLines: 1,
                                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: c.onHero, letterSpacing: -0.5),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                summary.heroSub ?? (all.error != null ? 'Hisobot yuklanmadi' : 'Yuklanmoqda…'),
                                style: TextStyle(fontSize: 13.5, color: c.heroMuted),
                              ),
                            ],
                          ),
                        ),
                        if (loading && (all.report != null || todayView.report != null)) ...[
                          const SizedBox(height: 10),
                          const LinearProgressIndicator(minHeight: 2),
                        ],
                        const SizedBox(height: 12),
                        GridView.count(
                          crossAxisCount: 2,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1.35,
                          children: tiles,
                        ),
                        const SizedBox(height: 14),
                        Panel(
                          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionTitle('Oyma-oy tushgan pul', size: 16),
                              const SizedBox(height: 10),
                              if (summary.bars case final bars?)
                                ProfitBars(items: bars, height: 120)
                              else if (all.error == null)
                                const SkeletonColumn(count: 1, tileHeight: 120, leading: 0, trailing: false)
                              else
                                Text('Hisobot yuklanmadi.', style: TextStyle(fontSize: 13, color: c.muted)),
                            ],
                          ),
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

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.tone,
    required this.toneBg,
    required this.label,
    required this.value,
    this.note,
    this.loading = false,
  });

  final IconData icon;
  final Color tone;
  final Color toneBg;
  final String label;

  /// null — server hisoboti yo'q (yuklanmoqda yoki xato): raqam ko'rsatilmaydi.
  final int? value;
  final String? note;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: toneBg, borderRadius: BorderRadius.circular(9)),
                child: Icon(icon, size: 17, color: tone),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.ink),
                ),
              ),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value == null ? (loading ? '…' : '—') : formatMoney(value!),
              maxLines: 1,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: value == null ? c.muted : tone),
            ),
          ),
          if (note != null && value != null) ...[
            const SizedBox(height: 2),
            Text(
              note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ],
        ],
      ),
    );
  }
}
