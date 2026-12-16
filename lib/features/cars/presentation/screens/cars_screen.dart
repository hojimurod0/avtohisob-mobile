import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../domain/entities/car.dart';
import '../../domain/logic/car_validation.dart' show formatUzPlate, isNoPlate;
import '../bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/shimmer.dart';
import './car_detail_screen.dart';
import './car_form_screen.dart';
import '../widgets/car_actions_menu.dart';
import '../widgets/car_photos_section.dart';
import '../../../sales/presentation/screens/sell_screen.dart' show startSale;
import '../../../auth/presentation/user_access.dart';

/// Birinchi sahifa: ombordagi mashinalar ro'yxati. "+" tugmasi bilan yangi mashina qo'shiladi.
class CarsScreen extends StatefulWidget {
  const CarsScreen({super.key});

  @override
  State<CarsScreen> createState() => _CarsScreenState();
}

class _CarsScreenState extends State<CarsScreen> {
  String _query = '';

  bool _matches(Car car) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return car.model.toLowerCase().contains(q) ||
        normalizePlate(car.plate).contains(normalizePlate(_query)) ||
        '${car.year ?? ''}'.contains(q);
  }

  void _add() => Navigator.push(context, MaterialPageRoute(builder: (_) => const CarFormScreen()));

  Future<void> _deleteCar(Car car) async {
    final bloc = context.read<InventoryBloc>();
    final ok = await confirmAction(
      context,
      title: 'Mashinani o‘chirish',
      message: '${car.model} ombordan butunlay o‘chiriladi.',
      confirmLabel: 'O‘chirish',
      destructive: true,
    );
    if (!ok) return;
    try {
      await bloc.deleteCar(car.id!);
      if (mounted) {
        showMessage(ScaffoldMessenger.of(context), '${car.model} ombordan o‘chirildi');
      }
    } catch (e) {
      if (mounted) {
        showMessage(ScaffoldMessenger.of(context), e.toString(), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final owner = context.isOwner;
    final c = context.colors;
    final inventory = context.watch<InventoryBloc>().state;
    final sales = context.watch<SalesBloc>().state.sales;
    final soldCarIds = sales.map((s) => s.carId).toSet();
    final stock = inventory.stockCars.where((c) => !soldCarIds.contains(c.id)).toList();
    final visible = stock.where(_matches).toList();
    final padding = pagePadding(context);
    // Kichik telefonda (320 px) sarlavha qisqarmasligi uchun tugma matni qisqa.
    final narrow = MediaQuery.sizeOf(context).width < 360;

    // Sarlavha, "Mashina olish" va qidiruv joyida turadi — faqat kartalar ro'yxati aylanadi.
    return Scaffold(
      body: Column(
        children: [
          PageTitle(
            title: 'Mashinalar',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (stock.isNotEmpty) ...[
                  FilledButton.icon(
                    onPressed: _add,
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                      minimumSize: const Size(0, 42),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 22),
                    label: Text(narrow ? 'Olish' : 'Mashina olish'),
                  ),
                ],
              ],
            ),
            subtitle: stock.isEmpty ? null : RichLine(['Omborda ', '${stock.length} ta', ' mashina'], size: 15),
          ),
          if (stock.length > 4)
            Padding(
              padding: padding.copyWith(top: 12, bottom: 4),
              child: SearchBox(hint: 'Nomi, yili yoki raqami', onChanged: (v) => setState(() => _query = v.trim())),
            ),
          Expanded(
            child: AppRefresh(
              // Pastga tortib yangilanayotganda faqat ro'yxat shimmer bo'ladi.
              child: ValueListenableBuilder<bool>(
                valueListenable: appRefreshing,
                builder: (context, refreshing, _) => CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  // Ekrandan pastdagi kartalar oldindan tayyorlanadi — tez skrollda bo'sh joy ko'rinmaydi.
                  cacheExtent: 800,
                  slivers: [
                    if (refreshing || (inventory.status == LoadStatus.loading && inventory.cars.isEmpty))
                      SliverPadding(
                        padding: padding.copyWith(top: 12),
                        sliver: SliverSkeletonList(
                          count: visible.isEmpty ? 4 : visible.length.clamp(2, 6),
                          tileHeight: 76,
                          trailing: false,
                        ),
                      )
                    else if (visible.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: EmptyHint(
                            icon: Icons.directions_car_outlined,
                            title: _query.isNotEmpty ? 'Hech narsa topilmadi' : 'Omborda mashina yo‘q',
                            message: _query.isNotEmpty ? 'Qidiruv so‘zini tekshirib ko‘ring' : 'Boshlash uchun yangi mashina qo‘shing',
                            action: _query.isEmpty
                                ? FilledButton.icon(
                                    onPressed: _add,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: c.accent,
                                      foregroundColor: c.onAccent,
                                      minimumSize: const Size(0, 46),
                                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                      textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                                    ),
                                    icon: const Icon(Icons.add_rounded, size: 22),
                                    label: const Text('Mashina qo‘shish'),
                                  )
                                : null,
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: padding.copyWith(top: 12),
                        // Bo'lib-bo'lib: avval 30 ta, skroll qilinganda yana 30 ta — 150+ mashinada ham faqat
                        // ekranga yaqin kartalar quriladi. Kalit qidiruvga bog'liq: qidirilganda ro'yxat
                        // boshidan quriladi va kartalar ketma-ket silliq chiqadi.
                        sliver: LazySliverList(
                          key: ValueKey('list-$_query'),
                          itemCount: visible.length,
                          spacing: 8,
                          tileHeight: 84,
                          // O'chirish — faqat egasiga (xodimda menyuda bu band yo'q).
                          itemBuilder: (context, i) => CarCard(
                            car: visible[i],
                            heroTag: 'car-cover-list-${visible[i].id}',
                            onDelete: owner ? () => _deleteCar(visible[i]) : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Mashina kartasi: nomi, davlat raqami, narxi va to'g'ridan-to'g'ri amallar (sotish, tahrirlash, o'chirish).
class CarCard extends StatelessWidget {
  const CarCard({super.key, required this.car, this.onDelete, this.heroTag});

  final Car car;
  final VoidCallback? onDelete;

  /// Mashina tafsilotlariga o'tishda asosiy rasm uchun Hero tegi.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => CarDetailScreen(carId: car.id!, heroTag: heroTag))),
      child: Row(
        children: [
          CarThumbnail(car: car, size: 48, heroTag: heroTag),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  car.model,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 5),
                // Saytdagidek: davlat raqami (bayroq bilan) va yili. Narx kartada ko'rsatilmaydi.
                // Tor ekranda yil keyingi qatorga tushadi — raqam ham, yil ham to'liq ko'rinadi.
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Juda tor joyda raqam kesilmaydi — kichrayib to'liq ko'rinadi.
                    if (car.plate.isNotEmpty)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: PlateBadge(plate: car.plate),
                      ),
                    if (car.year != null) Text('${car.year}-yil', style: TextStyle(fontSize: 13, color: c.muted)),
                  ],
                ),
              ],
            ),
          ),
          // Ombordagi mashina shu yerdan ham sotiladi (vebdagi karta "Sotish" tugmasi kabi).
          CarActionsMenu(
            onSell: car.inStock ? () => startSale(context, carId: car.id) : null,
            onEdit: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CarFormScreen(car: car))),
            onDelete: onDelete,
          ),
        ],
      ),
    );
  }
}

/// Davlat raqami — haqiqiy raqam lavhasiga o'xshash belgi: chapda O'zbekiston bayrog'i, keyin "10 J 938 LJ".
/// Raqamsiz mashinada bayroqsiz "Raqamsiz".
class PlateBadge extends StatelessWidget {
  const PlateBadge({super.key, required this.plate});

  final String plate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final text = formatUzPlate(plate);
    final noPlate = isNoPlate(plate);
    // Qorong'i rejimda — to'q lavha, och yozuv; yorug' rejimda — saytdagidek oq lavha, to'q yozuv.
    final ink = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 3, 8, 3),
      decoration: BoxDecoration(
        // To'q fon, och yozuv: qorong'i kartadan chegarasi bilan ajralib turadi, ko'zni qamashtirmaydi.
        color: noPlate ? c.track : (isDark ? const Color(0xFF2A323D) : Colors.white),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: noPlate ? c.line : (isDark ? const Color(0xFF94A3B8) : const Color(0xFF0F172A)), width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!noPlate) ...[const _UzFlag(), const SizedBox(width: 6)],
          Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: noPlate ? c.muted : ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kichik bayroq: ko'k, oq, yashil (qizil chiziqlar bilan).
class _UzFlag extends StatelessWidget {
  const _UzFlag();

  @override
  Widget build(BuildContext context) {
    Widget band(Color color, double h) => Container(height: h, color: color);
    const red = Color(0xFFCE1126);
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: SizedBox(
        width: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            band(const Color(0xFF1EB5E6), 3.6),
            band(red, 0.8),
            band(Colors.white, 3.6),
            band(red, 0.8),
            band(const Color(0xFF1EB53A), 3.6),
          ],
        ),
      ),
    );
  }
}
