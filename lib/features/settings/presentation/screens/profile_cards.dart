import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/kit.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';

/// Tepada: avtosalon nomi va qisqa holat (omborda / sotilgan / qarzdorlar).
/// O'ngda qalamcha — tahrirlash (karta ham bosiladi). Telefon raqami ko'rsatilmaydi.
class AccountCard extends StatelessWidget {
  const AccountCard({super.key, this.onEdit});

  /// Berilmasa (xodim) — tahrirlash yo'q; o'rniga xodimning ismi va lavozimi ko'rinadi.
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = context.select<AuthBloc, AppUser?>((b) => b.state.user);
    final name = (user?.dealershipName.isNotEmpty ?? false) ? user!.dealershipName : (user?.name ?? 'AvtoHisob');
    final sales = context.watch<SalesBloc>().state;
    final soldIds = sales.sales.map((s) => s.carId).toSet();
    final inStock = context.select<InventoryBloc, int>((b) => b.state.stockCars.where((car) => !soldIds.contains(car.id)).length);
    final overdue = sales.overdue.length;
    // Yorug' rejimda — oq karta (och fonda og'ir qora blok bo'lmasin); qorong'ida — to'q karta.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? c.hero : c.card;
    final ink = isDark ? c.onHero : c.ink;
    final muted = isDark ? c.heroMuted : c.muted;
    final soft = isDark ? c.onHero.withValues(alpha: 0.08) : c.track;

    Widget stat(String value, String label, {bool alert = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: alert ? c.bad : ink),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: muted)),
          ],
        ),
      ),
    );

    return Material(
      color: bg,
      // shape va borderRadius birga berilmaydi (Material assert) — burchak ham, chegara ham shape'da.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: isDark ? BorderSide.none : BorderSide(color: c.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                    child: Text(
                      _initials(name),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.onAccent),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Avtosalon', style: TextStyle(fontSize: 12.5, color: muted)),
                        const SizedBox(height: 2),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink, height: 1.2),
                        ),
                        if (user != null && !user.isOwner) ...[
                          const SizedBox(height: 4),
                          Text(
                            [user.name, if (user.position.trim().isNotEmpty) user.position.trim()].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, color: muted),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (onEdit != null)
                  IconButton(
                    tooltip: 'Tahrirlash',
                    onPressed: onEdit,
                    style: IconButton.styleFrom(backgroundColor: soft, foregroundColor: ink),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  stat('$inStock', 'Omborda'),
                  const SizedBox(width: 8),
                  stat('${sales.sales.length}', 'Sotilgan'),
                  const SizedBox(width: 8),
                  stat('$overdue', 'Qarzdorlar', alert: overdue > 0),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Egasida: "Xodimlar" bo'limiga kirish (qo'shish, bloklash, PIN tiklash).
class StaffEntryCard extends StatelessWidget {
  const StaffEntryCard({super.key, required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      onTap: onOpen,
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.badge_outlined, size: 22, color: c.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Xodimlar', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('Menejer, sotuvchi: kirish, bloklash, PIN', style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ],
      ),
    );
  }
}

/// Parol: nima ekanini tushuntiradi va aniq "O'zgartirish" tugmasi.
class PasswordCard extends StatelessWidget {
  const PasswordCard({super.key, required this.onChange});

  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: c.okBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.lock_outline_rounded, size: 22, color: c.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Kirish paroli', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('4 xonali PIN · ••••', style: TextStyle(fontSize: 13, color: c.muted)),
              ],
            ),
          ),
          FilledButton(
            onPressed: onChange,
            style: FilledButton.styleFrom(
              backgroundColor: c.okBg,
              foregroundColor: c.okInk,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            child: const Text('O‘zgartirish'),
          ),
        ],
      ),
    );
  }
}

/// Guruh sarlavhasi ("Xavfsizlik", "Ko'rinish"...).
class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: context.colors.muted),
    ),
  );
}

/// Yorug' yoki qorong'i — ikki katta tugma: qaysi tanlangani darhol ko'rinadi.
class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget option(String label, IconData icon, bool selected, ThemeMode mode) => Expanded(
      child: Material(
        color: selected ? c.okBg : c.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => updateThemeMode(mode),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 74,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? c.accent : c.line, width: selected ? 1.6 : 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: selected ? c.accent : c.muted),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? c.okInk : c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        option('Yorug‘', Icons.light_mode_rounded, !isDark, ThemeMode.light),
        const SizedBox(width: 10),
        option('Qorong‘i', Icons.dark_mode_rounded, isDark, ThemeMode.dark),
      ],
    );
  }
}

String _initials(String text) {
  final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'AD';
  if (words.length == 1) return words.first.substring(0, words.first.length >= 2 ? 2 : 1).toUpperCase();
  return (words[0][0] + words[1][0]).toUpperCase();
}
