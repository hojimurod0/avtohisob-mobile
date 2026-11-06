import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/network/offline_cache.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/format.dart';
import '../features/cars/presentation/bloc/inventory_bloc.dart';
import '../features/cars/presentation/screens/cars_screen.dart';
import '../features/clients/presentation/screens/clients_screen.dart';
import '../features/costs/presentation/screens/profit_screen.dart';
import '../features/settings/presentation/screens/profile_screen.dart';
import '../features/sales/presentation/screens/sell_screen.dart';
import '../features/sales/presentation/bloc/sales_bloc.dart';
import '../core/widgets/header_actions.dart';
import '../core/widgets/responsive.dart';

enum HomeTab { cars, sell, clients, profit, profile }

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  /// Joriy bo'lim. Boshqa sahifalardan bo'lim almashtirish uchun (masalan, to'lovdan keyin Kassa).
  static final tab = ValueNotifier<HomeTab>(HomeTab.cars);

  /// Keng ekranda (web, planshet) ichki sahifalar shu navigatorda ochiladi — yon menyu ko'rinib turadi.
  static final _contentNav = GlobalKey<NavigatorState>();

  /// Ichki sahifalarni yopib, kerakli bo'limni ochadi.
  static void open(BuildContext context, HomeTab target) {
    Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
    _contentNav.currentState?.popUntil((r) => r.isFirst);
    // Hisobot mobil ilovada yo'q (saytda) — Mashinalar ochiladi.
    tab.value = _tabs.any((t) => t.$1 == target) ? target : HomeTab.cars;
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
              _SideRail(current: _tab, overdue: overdue, onSelect: _open, onSell: () => _open(HomeTab.sell)),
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
        body: const _TabPages(),
        // Klaviatura ochiq bo'lsa menyu yashiriladi. Klaviaturani faqat shu kichik vidjet kuzatadi —
        // sahifalar har kadrda qayta qurilmaydi.
        bottomNavigationBar: _HideWhenKeyboard(
          child: _BottomNav(current: _tab, overdue: overdue, onSelect: _open),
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
    return Column(
      children: [
        // Server bilan aloqa bo'lmasa: aniq xabar va "Qayta urinish" (aks holda ro'yxatlar shunchaki bo'sh ko'rinardi).
        const _LoadErrorBanner(),
        Expanded(
          child: ValueListenableBuilder<HomeTab>(
            valueListenable: HomeShell.tab,
            // Bo'limlar animatsiyasiz almashadi: har biri o'z holatini saqlaydi, almashish sezilmaydi.
            builder: (context, tab, _) => IndexedStack(
              index: switch (tab) {
                HomeTab.sell => 1,
                HomeTab.clients => 2,
                HomeTab.profit => 3,
                HomeTab.profile => 4,
                _ => 0,
              },
              children: [
                const CarsScreen(),
                const SellTab(),
                const ClientsScreen(),
                // Foyda sahifasi birinchi ochilganda quriladi: xarajatlar keraksiz yuklanmasin.
                _LazyTab(visible: tab == HomeTab.profit, child: const ProfitScreen()),
                const ProfileScreen(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Mobil ilova: mashina olish, sotish, mijozlar va foyda. To'liq hisobot — veb-saytda ([AppInfo.webUrl]).
const _tabs = [
  (HomeTab.cars, Icons.directions_car_outlined, Icons.directions_car_rounded, 'Mashinalar'),
  (HomeTab.sell, Icons.handshake_outlined, Icons.handshake_rounded, 'Sotish'),
  (HomeTab.clients, Icons.people_outline_rounded, Icons.people_rounded, 'Mijozlar'),
  (HomeTab.profit, Icons.insights_outlined, Icons.insights_rounded, 'Foyda'),
  (HomeTab.profile, Icons.person_outline_rounded, Icons.person_rounded, 'Profil'),
];

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.current, required this.overdue, required this.onSelect});

  final HomeTab current;
  final int overdue;
  final ValueChanged<HomeTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final bottomMargin = bottomInset > 0 ? bottomInset + 4 : 14.0;
    // Planshetda menyu butun kenglikka cho'zilmaydi — o'rtada, qo'l yetadigan o'lchamda.
    final width = MediaQuery.sizeOf(context).width;
    final side = width > 600 ? (width - 560) / 2 : 16.0;

    return Container(
      margin: EdgeInsets.fromLTRB(side, 0, side, bottomMargin),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.10),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: c.accent.withValues(alpha: isDark ? 0.12 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: RepaintBoundary(
          child: Container(
            height: 66,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF131920).withValues(alpha: 0.98) : Colors.white.withValues(alpha: 0.98),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.12) : const Color(0xFFE2E8F0), width: 1.0),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                final itemWidth = totalWidth / _tabs.length;
                final activeIndex = _tabs.indexWhere((t) => t.$1 == current);
                final safeIndex = activeIndex >= 0 ? activeIndex : 0;
                final pillLeft = safeIndex * itemWidth;

                return Stack(
                  children: [
                    // Silliq harakatlanuvchi premium indikator pill
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 280),
                      curve: Curves.fastEaseInToSlowEaseOut,
                      left: pillLeft + 4,
                      top: 5,
                      bottom: 5,
                      width: itemWidth - 8,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: isDark
                                ? [c.accent.withValues(alpha: 0.22), c.accent.withValues(alpha: 0.10)]
                                : [c.accent.withValues(alpha: 0.14), c.accent.withValues(alpha: 0.06)],
                          ),
                          border: Border.all(color: c.accent.withValues(alpha: isDark ? 0.38 : 0.22), width: 1.0),
                          boxShadow: [
                            BoxShadow(
                              color: c.accent.withValues(alpha: isDark ? 0.20 : 0.08),
                              blurRadius: 10,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Bo'limlar qatori
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _tabs.length; i++)
                          Expanded(
                            child: _NavItem(
                              tab: _tabs[i].$1,
                              icon: _tabs[i].$1 == current ? _tabs[i].$3 : _tabs[i].$2,
                              label: _tabs[i].$4,
                              selected: _tabs[i].$1 == current,
                              badge: _tabs[i].$1 == HomeTab.clients ? overdue : 0,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                onSelect(_tabs[i].$1);
                              },
                            ),
                          ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({required this.current, required this.overdue, required this.onSelect, required this.onSell});

  final HomeTab current;
  final int overdue;
  final ValueChanged<HomeTab> onSelect;
  final VoidCallback onSell;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? c.card : Colors.white;

    return Container(
      width: 116,
      color: bgColor,
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SizedBox(height: 16),
            // Brand mark & logo
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.accent.withValues(alpha: isDark ? 0.18 : 0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.accent.withValues(alpha: 0.25)),
              ),
              child: Column(
                children: [
                  Icon(Icons.directions_car_filled_rounded, color: c.accent, size: 24),
                  const SizedBox(height: 2),
                  Text(
                    'AvtoSavdo',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.accent, letterSpacing: -0.2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // Sotish tugmasi
            Tooltip(
              message: 'Yangi sotuv',
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: c.accent.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4))],
                ),
                child: FilledButton.icon(
                  onPressed: onSell,
                  style: FilledButton.styleFrom(
                    backgroundColor: c.accent,
                    foregroundColor: c.onAccent,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  icon: const Icon(Icons.handshake_rounded, size: 18),
                  label: const Text('Sotish', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
            const SizedBox(height: 18),
            // Asosiy bo'limlar
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final (tab, icon, activeIcon, label) in _tabs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _NavItem(
                        tab: tab,
                        icon: tab == current ? activeIcon : icon,
                        label: label,
                        selected: tab == current,
                        badge: tab == HomeTab.clients ? overdue : 0,
                        onTap: () => onSelect(tab),
                        isVerticalRail: true,
                      ),
                    ),
                ],
              ),
            ),
            // Pastki tezkor boshqaruv: Xabarlar. Sozlamalar — Profil bo'limida, mavzu tugmasi — Sotishda.
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Column(children: [NotificationBellButton()]),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.tab,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
    this.isVerticalRail = false,
  });

  final HomeTab tab;
  final IconData icon;
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;
  final bool isVerticalRail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final activeColor = c.accent;
    final isSell = tab == HomeTab.sell;
    final inactiveColor = isSell
        ? c.accent.withValues(alpha: isDark ? 0.75 : 0.65)
        : (isDark ? const Color(0xFF8B949E) : const Color(0xFF64748B));
    final activeTextColor = isDark ? Colors.white : c.ink;

    if (isVerticalRail) {
      return Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            splashColor: c.accent.withValues(alpha: 0.12),
            highlightColor: Colors.transparent,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              decoration: BoxDecoration(
                color: selected ? c.accent.withValues(alpha: isDark ? 0.22 : 0.12) : Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                border: selected ? Border.all(color: c.accent.withValues(alpha: isDark ? 0.40 : 0.25), width: 1.0) : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedScale(
                        scale: selected ? 1.10 : 1.0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutBack,
                        child: Icon(icon, size: 24, color: selected ? activeColor : inactiveColor),
                      ),
                      if (badge > 0)
                        Positioned(
                          top: -4,
                          right: -8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: c.bad,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [BoxShadow(color: c.bad.withValues(alpha: 0.4), blurRadius: 4, offset: const Offset(0, 1))],
                            ),
                            child: Text(
                              badge > 99 ? '99+' : '$badge',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white, height: 1.0),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: -0.2,
                      fontFamily: AppTheme.fontFamily,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? activeTextColor : inactiveColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          splashColor: c.accent.withValues(alpha: 0.10),
          highlightColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  // O'lcham va qalinlik bo'lim tanlanganda o'zgarmaydi — faqat rang: yozuvlar joyidan siljimaydi.
                  Icon(icon, size: 24, color: selected ? activeColor : inactiveColor),
                  if (badge > 0)
                    Positioned(
                      top: -3,
                      right: -7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: c.bad,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: isDark ? const Color(0xFF131920) : Colors.white, width: 1.5),
                          boxShadow: [BoxShadow(color: c.bad.withValues(alpha: 0.45), blurRadius: 4, offset: const Offset(0, 1))],
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white, height: 1.0),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: -0.2,
                  fontFamily: AppTheme.fontFamily,
                  fontWeight: FontWeight.w600,
                  color: selected ? activeTextColor : inactiveColor,
                ),
                child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ma'lumot yuklanmasa ko'rinadigan banner.
class _LoadErrorBanner extends StatelessWidget {
  const _LoadErrorBanner();

  @override
  Widget build(BuildContext context) {
    final inventory = context.select<InventoryBloc, ({LoadStatus status, String? error})>(
      (b) => (status: b.state.status, error: b.state.error),
    );
    final sales = context.select<SalesBloc, ({LoadStatus status, String? error})>((b) => (status: b.state.status, error: b.state.error));
    final error = inventory.status == LoadStatus.failure
        ? inventory.error
        : sales.status == LoadStatus.failure
        ? sales.error
        : null;
    final c = context.colors;
    if (error == null) return const _OfflineBanner();
    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      child: SafeArea(
        bottom: false,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
          decoration: BoxDecoration(color: c.badBg, borderRadius: BorderRadius.circular(14)),
          child: Row(
            children: [
              Icon(Icons.cloud_off_rounded, size: 20, color: c.badInk),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  error,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.badInk),
                ),
              ),
              TextButton(
                onPressed: () {
                  context.read<InventoryBloc>().add(const InventoryRefreshed());
                  context.read<SalesBloc>().add(const SalesRefreshed());
                },
                child: Text(
                  'Qayta urinish',
                  style: TextStyle(fontWeight: FontWeight.w700, color: c.badInk),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bo'lim birinchi marta ko'ringanda quriladi, keyin holati saqlanadi.
class _LazyTab extends StatefulWidget {
  const _LazyTab({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  State<_LazyTab> createState() => _LazyTabState();
}

class _LazyTabState extends State<_LazyTab> {
  late bool _built = widget.visible;

  @override
  Widget build(BuildContext context) {
    if (widget.visible) _built = true;
    return _built ? widget.child : const SizedBox.shrink();
  }
}

/// Klaviatura ochilganda bolasini yashiradi.
class _HideWhenKeyboard extends StatelessWidget {
  const _HideWhenKeyboard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery.viewInsetsOf(context).bottom > 0 ? const SizedBox.shrink() : child;
}

/// Internet yo'q, ma'lumot telefondagi nusxadan: qachon yuklangani va "Yangilash".
class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<DateTime?>(
      valueListenable: OfflineCache.offlineSince,
      builder: (context, since, _) {
        if (since == null) return const SizedBox(width: double.infinity);
        final t = '${since.hour.toString().padLeft(2, '0')}:${since.minute.toString().padLeft(2, '0')}';
        return SafeArea(
          bottom: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
            decoration: BoxDecoration(color: c.warnBg, borderRadius: BorderRadius.circular(14)),
            child: Row(
              children: [
                Icon(Icons.wifi_off_rounded, size: 20, color: c.warnInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Internet yo‘q · ${formatDate(since)} $t dagi ma’lumot',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.warnInk),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    context.read<InventoryBloc>().add(const InventoryRefreshed());
                    context.read<SalesBloc>().add(const SalesRefreshed());
                  },
                  child: Text(
                    'Yangilash',
                    style: TextStyle(fontWeight: FontWeight.w700, color: c.warnInk),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
