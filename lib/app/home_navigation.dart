import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme/app_theme.dart';
import './header_actions.dart';
import '../core/widgets/kit.dart' show BrandMark;

enum HomeTab { cars, clients, report, profit }

/// Bo'limlar (saytdagidek): Mashinalar, Sotish, Mijozlar, Hisobot, Foyda. Profil — yuqori paneldagi avatarda.
const homeTabs = [
  (HomeTab.cars, Icons.directions_car_outlined, Icons.directions_car_rounded, 'Mashinalar'),
  (HomeTab.clients, Icons.people_outline_rounded, Icons.people_rounded, 'Mijozlar'),
  (HomeTab.report, Icons.account_balance_wallet_outlined, Icons.account_balance_wallet_rounded, 'Hisobot'),
  (HomeTab.profit, Icons.trending_up_rounded, Icons.trending_up_rounded, 'Foyda'),
];

/// Xodimga Hisobot va Foyda ko'rinmaydi (server ham 403 qaytaradi).
const _staffTabs = [HomeTab.cars, HomeTab.clients];

/// Foydalanuvchi roliga mos bo'limlar.
List<(HomeTab, IconData, IconData, String)> tabsFor({required bool owner}) =>
    owner ? homeTabs : [for (final t in homeTabs) if (_staffTabs.contains(t.$1)) t];

class BottomNav extends StatelessWidget {
  const BottomNav({super.key, required this.current, required this.overdue, required this.onSelect, this.owner = true});

  /// Xodimda faqat Mashinalar va Mijozlar.
  final bool owner;

  final HomeTab current;
  final int overdue;
  final ValueChanged<HomeTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final homeTabs = tabsFor(owner: owner);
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
            color: c.shadow.withValues(alpha: isDark ? 0.55 : 0.10),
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
              color: c.navBg.withValues(alpha: 0.98),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: c.line, width: 1.0),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final totalWidth = constraints.maxWidth;
                final itemWidth = totalWidth / homeTabs.length;
                final activeIndex = homeTabs.indexWhere((t) => t.$1 == current);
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
                        for (var i = 0; i < homeTabs.length; i++)
                          Expanded(
                            child: NavItem(
                              tab: homeTabs[i].$1,
                              icon: homeTabs[i].$1 == current ? homeTabs[i].$3 : homeTabs[i].$2,
                              label: homeTabs[i].$4,
                              selected: homeTabs[i].$1 == current,
                              badge: homeTabs[i].$1 == HomeTab.clients ? overdue : 0,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                onSelect(homeTabs[i].$1);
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

class SideRail extends StatelessWidget {
  const SideRail({super.key, required this.current, required this.overdue, required this.onSelect, this.owner = true});

  /// Xodimda faqat Mashinalar va Mijozlar.
  final bool owner;

  final HomeTab current;
  final int overdue;
  final ValueChanged<HomeTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final homeTabs = tabsFor(owner: owner);
    final bgColor = c.card;

    return Container(
      width: 116,
      color: bgColor,
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SizedBox(height: 16),
            // Brand mark & logo
            const BrandMark(height: 30),
            const SizedBox(height: 18),
            // Asosiy bo'limlar
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final (tab, icon, activeIcon, label) in homeTabs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: NavItem(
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
              child: Column(
                children: [NotificationBellButton(), SizedBox(height: 8), ThemeToggleButton(), SizedBox(height: 8), ProfileAvatarButton()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class NavItem extends StatelessWidget {
  const NavItem({super.key, 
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
    final inactiveColor = c.muted;
    final activeTextColor = c.ink;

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
                              color: c.badge,
                              borderRadius: BorderRadius.circular(10),
                              boxShadow: [BoxShadow(color: c.badge.withValues(alpha: 0.4), blurRadius: 4, offset: const Offset(0, 1))],
                            ),
                            child: Text(
                              badge > 99 ? '99+' : '$badge',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.onBadge, height: 1.0),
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
                      fontSize: 12,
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
                          color: c.badge,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: c.navBg, width: 1.5),
                          boxShadow: [BoxShadow(color: c.badge.withValues(alpha: 0.45), blurRadius: 4, offset: const Offset(0, 1))],
                        ),
                        child: Text(
                          badge > 99 ? '99+' : '$badge',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.onBadge, height: 1.0),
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
                  fontSize: 12,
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
