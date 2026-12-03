import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/motion.dart';
import '../widgets/quick_payment.dart';
import 'clients_list.dart';
import 'debtors_list.dart';
import 'clients_summary_card.dart';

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

    Widget card(int i, IconData icon, String label, int badge, String line, Color tone, Color toneBg) => SummaryCard(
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
                ClientsList(filterType: SaleType.plan),
                ClientsList(filterType: SaleType.cash),
                DebtorsList(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

