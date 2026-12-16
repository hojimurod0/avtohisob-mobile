import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/theme/app_theme.dart';
import '../features/cars/presentation/screens/cars_screen.dart';
import '../features/clients/presentation/screens/clients_screen.dart';
import '../features/reports/presentation/screens/avtohisob_screen.dart';
import '../features/costs/presentation/screens/profit_screen.dart';
import '../features/sales/presentation/bloc/sales_bloc.dart';
import './header_actions.dart';
import '../core/widgets/responsive.dart';
import 'home_navigation.dart';
export 'home_navigation.dart' show HomeTab;
import 'home_banners.dart';
import '../features/auth/presentation/user_access.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Joriy bo'lim. Boshqa sahifalardan bo'lim almashtirish uchun (masalan, to'lovdan keyin Kassa).
  static final tab = ValueNotifier<HomeTab>(HomeTab.cars);

  /// Mijozlar sahifasidagi faol tab (masalan, Qarzdorlar).
  static final clientsSubTab = ValueNotifier<int?>(null);

  /// Keng ekranda (web, planshet) ichki sahifalar shu navigatorda ochiladi — yon menyu ko'rinib turadi.
  static final _contentNav = GlobalKey<NavigatorState>();

  /// Ichki sahifalarni yopib, kerakli bo'limni ochadi.
  static void open(BuildContext context, HomeTab target, {int? clientsTab}) {
    if (clientsTab != null) clientsSubTab.value = clientsTab;
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    _contentNav.currentState?.popUntil((r) => r.isFirst);
    final owner = context.isOwner;
    tab.value = tabsFor(owner: owner).any((t) => t.$1 == target) ? target : HomeTab.cars;
  }

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  HomeTab get _tab => HomeShell.tab.value;

  @override
  void initState() {
    super.initState();
    HomeShell.tab.addListener(_changed);
  }

  @override
  void dispose() {
    HomeShell.tab.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _open(HomeTab tab) {
    // Yon menyudan bo'lim tanlansa, ochiq ichki sahifa yopiladi (bir xil bo'limni qayta bosish ham ro'yxatga qaytaradi).
    HomeShell._contentNav.currentState?.popUntil((r) => r.isFirst);
    if (tab == _tab) return;
    HapticFeedback.lightImpact();
    HomeShell.tab.value = tab;
  }

  @override
  Widget build(BuildContext context) {
    final overdue = context.select<SalesBloc, int>((b) => b.state.overdue.length);
    final owner = context.watchIsOwner();
    // Xodimga Hisobot/Foyda yo'q: boshqa joydan shu bo'lim so'ralsa ham Mashinalar ochiladi.
    if (!owner && !tabsFor(owner: false).any((t) => t.$1 == _tab)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => HomeShell.tab.value = HomeTab.cars);
    }

    // "Orqaga" tugmasi: boshqa bo'limda bo'lsa avval Mashinalarga qaytadi, keyin ilovadan chiqadi.
    Widget withBack(Widget child) => PopScope(
      canPop: _tab == HomeTab.cars,
      onPopInvokedWithResult: (didPop, _) {
        // Ichki sahifa ochiq bo'lsa, uni NavigatorPopHandler yopadi.
        if (!didPop && !(HomeShell._contentNav.currentState?.canPop() ?? false)) _open(HomeTab.cars);
      },
      child: child,
    );

    if (context.useNavigationRail) {
      return withBack(
        Scaffold(
          body: Row(
            children: [
              SideRail(current: _tab, overdue: overdue, onSelect: _open, owner: owner),
              VerticalDivider(width: 1, color: context.colors.line),
              Expanded(
                child: NavigatorPopHandler<Object?>(
                  onPopWithResult: (_) => HomeShell._contentNav.currentState?.maybePop(),
                  child: Navigator(
                    key: HomeShell._contentNav,
                    onGenerateRoute: (settings) => MaterialPageRoute<void>(settings: settings, builder: (_) => const _TabPages()),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return withBack(
      Scaffold(
        // Sahifa pastki menyu tagiga kirmaydi: oxirgi karta doim menyudan yuqorida tugaydi.
        body: Column(
          children: [
            const AppTopBar(),
            // Yuqori panel status bar joyini egallaydi — sahifalar uni qayta qo'shmaydi.
            Expanded(
              child: MediaQuery.removePadding(context: context, removeTop: true, child: const _TabPages()),
            ),
          ],
        ),
        // Klaviatura ochiq bo'lsa menyu yashiriladi. Klaviaturani faqat shu kichik vidjet kuzatadi —
        // sahifalar har kadrda qayta qurilmaydi.
        bottomNavigationBar: HideWhenKeyboard(
          child: BottomNav(current: _tab, overdue: overdue, onSelect: _open, owner: owner),
        ),
      ),
    );
  }
}

/// Bo'lim sahifalari. Joriy bo'limni o'zi tinglaydi: ichki navigator marshruti bir marta quriladi.
class _TabPages extends StatelessWidget {
  const _TabPages();

  @override
  Widget build(BuildContext context) {
    // Xodimda Hisobot va Foyda sahifalari umuman qurilmaydi — ular egasiga oid so'rovlarni yubormaydi.
    final owner = context.watchIsOwner();
    return Column(
      children: [
        // Server bilan aloqa bo'lmasa: aniq xabar va "Qayta urinish" (aks holda ro'yxatlar shunchaki bo'sh ko'rinardi).
        const LoadErrorBanner(),
        Expanded(
          child: ValueListenableBuilder<HomeTab>(
            valueListenable: HomeShell.tab,
            // Bo'limlar animatsiyasiz almashadi: har biri o'z holatini saqlaydi, almashish sezilmaydi.
            builder: (context, tab, _) => IndexedStack(
              index: switch (tab) {
                HomeTab.clients => 1,
                HomeTab.report => 2,
                HomeTab.profit => 3,
                _ => 0,
              },
              children: [
                const CarsScreen(),
                ClientsScreen(requestedTabNotifier: HomeShell.clientsSubTab),
                // Hisobot va Foyda server hisobotini (BL-01) faqat bo'lim ochilganda so'raydi.
                owner ? AvtoHisobScreen(active: tab == HomeTab.report) : const SizedBox.shrink(),
                owner ? ProfitScreen(active: tab == HomeTab.profit) : const SizedBox.shrink(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
