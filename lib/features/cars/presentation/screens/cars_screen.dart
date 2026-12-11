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
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/shimmer.dart';
import './car_detail_screen.dart';
import './car_form_screen.dart';
import '../widgets/car_actions_menu.dart';
import '../widgets/car_photos_section.dart';
import '../../../sales/presentation/screens/sell_screen.dart' show startSale;
import '../../../auth/presentation/user_access.dart';

/// Ro'yxat yoki katakcha (grid) ko'rinishi — foydalanuvchi "Mashinalar" sahifasida almashtiradi.
enum CarViewMode { list, grid }

/// Birinchi sahifa: ombordagi mashinalar ro'yxati. "+" tugmasi bilan yangi mashina qo'shiladi.
class CarsScreen extends StatefulWidget {
  const CarsScreen({super.key});

  @override
  State<CarsScreen> createState() => _CarsScreenState();
}

class _CarsScreenState extends State<CarsScreen> {
  String _query = '';
  CarViewMode _viewMode = CarViewMode.list;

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
                  _ViewModeToggle(mode: _viewMode, onChanged: (m) => setState(() => _viewMode = m)),
                  const SizedBox(width: 6),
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
                          tileHeight: 104,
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
                        // ekranga yaqin kartalar quriladi. Kalit ko'rinish + qidiruvga bog'liq: almashtirilganda
                        // yoki qidirilganda ro'yxat boshidan quriladi va kartalar ketma-ket silliq chiqadi.
                        sliver: _viewMode == CarViewMode.list
                            ? LazySliverList(
                                key: ValueKey('list-$_query'),
                                itemCount: visible.length,
                                spacing: 10,
                                tileHeight: 104,
                                // O'chirish — faqat egasiga (xodimda menyuda bu band yo'q).
                                itemBuilder: (context, i) => CarCard(
                                  car: visible[i],
                                  heroTag: 'car-cover-list-${visible[i].id}',
                                  onDelete: owner ? () => _deleteCar(visible[i]) : null,
                                ),
                              )
                            : LazySliverGrid(
                                key: ValueKey('grid-$_query'),
                                itemCount: visible.length,
                                spacing: 10,
                                // Haqiqiy kenglik (chetdagi bo'shliqlarsiz): 360 px telefonda 2 ustun, planshetda 3.
                                minTileWidth: 155,
                                childAspectRatio: 0.8,
                                itemBuilder: (context, i) => CarGridCard(
                                  car: visible[i],
                                  heroTag: 'car-cover-grid-${visible[i].id}',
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

  /// Ro'yxat va katakcha ko'rinishida bir xil mashina uchun Hero teglari to'qnashmasligi uchun har xil bo'ladi.
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      radius: 16,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => CarDetailScreen(carId: car.id!, heroTag: heroTag))),
      child: Row(
        children: [
          CarThumbnail(car: car, heroTag: heroTag),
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
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                // Saytdagidek: davlat raqami (bayroq bilan) va yili. Narx kartada ko'rsatilmaydi.
                // Tor ekranda yil keyingi qatorga tushadi — raqam ham, yil ham to'liq ko'rinadi.
                Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (car.plate.isNotEmpty) PlateBadge(plate: car.plate),
                    if (car.year != null) Text('${car.year}-yil', style: TextStyle(fontSize: 14, color: c.muted)),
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

/// Mashina kartasi — katakcha ko'rinishida: tepada katta rasm, pastida nomi va davlat raqami.
class CarGridCard extends StatelessWidget {
  const CarGridCard({super.key, required this.car, this.onDelete, this.heroTag});

  final Car car;
  final VoidCallback? onDelete;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      radius: 16,
      padding: const EdgeInsets.all(10),
      onTap: () =>
          Navigator.push(context, MaterialPageRoute(builder: (_) => CarDetailScreen(carId: car.id!, heroTag: heroTag))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Rasm katakchaning butun enini egallaydi (planshetdagi keng katakchada ham chapga yopishib qolmaydi).
          Expanded(child: CarThumbnail(car: car, size: 200, expand: true, heroTag: heroTag)),
          const SizedBox(height: 8),
          Text(
            car.model,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              if (car.plate.isNotEmpty) Expanded(child: PlateBadge(plate: car.plate)),
              if (car.year != null && car.plate.isEmpty) Text('${car.year}-yil', style: TextStyle(fontSize: 13, color: c.muted)),
              const Spacer(),
              CarActionsMenu(
                onSell: car.inStock ? () => startSale(context, carId: car.id) : null,
                onEdit: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CarFormScreen(car: car))),
                onDelete: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Ro'yxat/katakcha almashtirish tugmasi: tanlangan tomon ostidagi fon ichimlik (pill) silliq siljiydi
/// (implicit animatsiya — [AnimatedAlign]).
class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({required this.mode, required this.onChanged});

  final CarViewMode mode;
  final ValueChanged<CarViewMode> onChanged;

  static const _size = 32.0;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(13)),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: Motion.of(context, Motion.fast),
            curve: Motion.curve,
            alignment: mode == CarViewMode.list ? Alignment.centerLeft : Alignment.centerRight,
            child: Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(10)),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _button(context, icon: Icons.view_agenda_rounded, selected: mode == CarViewMode.list, onTap: () => onChanged(CarViewMode.list)),
              _button(context, icon: Icons.grid_view_rounded, selected: mode == CarViewMode.grid, onTap: () => onChanged(CarViewMode.grid)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _button(BuildContext context, {required IconData icon, required bool selected, required VoidCallback onTap}) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: _size,
        height: _size,
        child: Icon(icon, size: 19, color: selected ? c.accent : c.muted),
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
