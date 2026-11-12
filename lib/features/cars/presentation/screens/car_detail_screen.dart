import '../../../../core/widgets/shimmer.dart';
import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../sales/presentation/screens/contract_screen.dart';
import '../../../sales/presentation/screens/sell_screen.dart';
import '../../../sales/domain/logic/passport_validation.dart' show formatDocNumber;
import '../../../sales/presentation/widgets/passport_id_fields.dart' show editPassportIds;
import '../../../sales/presentation/widgets/passport_photo.dart' show PassportUploadProgress;
import '../widgets/seller_passport_card.dart';
import '../bloc/car_detail_cubit.dart';
import '../widgets/car_actions_menu.dart';
import './car_form_screen.dart';
import './cars_screen.dart' show PlateBadge;
import '../../../../core/utils/launchers.dart';
import '../../../costs/domain/logic/costs.dart' show expensesStale;
import '../../../costs/presentation/bloc/car_costs_cubit.dart';
import '../../../costs/presentation/widgets/car_costs_card.dart';

/// Mashina: nomi, yili, davlat raqami. Omborda bo'lsa — "Sotish", sotilgan bo'lsa — kimga sotilgani.
class CarDetailScreen extends StatelessWidget {
  const CarDetailScreen({super.key, required this.carId});

  final int carId;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => CarDetailCubit(
            carId: carId,
            deleteCar: context.read(),
            updateSellerIds: context.read(),
            attachSellerPhoto: context.read(),
            passportImages: context.read(),
          ),
        ),
        BlocProvider(
          create: (context) => CarCostsCubit(
            carId: carId,
            getExpenses: context.read(),
            addExpense: context.read(),
            deleteExpense: context.read(),
            setPurchasePrice: context.read(),
          )..load(),
        ),
      ],
      child: ActionFeedback<CarCostsCubit, CarCostsState>(
        select: (s) => s.action,
        child: ActionFeedback<CarDetailCubit, ActionState>(
          select: (s) => s,
          onSuccess: (context, action) {
            if (action.result == CarDetailCubit.deleted) Navigator.pop(context);
          },
          child: _CarDetailView(carId: carId),
        ),
      ),
    );
  }
}

class _CarDetailView extends StatelessWidget {
  const _CarDetailView({required this.carId});

  final int carId;

  Future<void> _editSellerIds(BuildContext context, Car car) async {
    final cubit = context.read<CarDetailCubit>();
    final result = await editPassportIds(context, number: car.sellerPassportNumber, pinfl: car.sellerPassportPinfl);
    if (result != null) await cubit.updateSellerIds(number: result.$1, pinfl: result.$2);
  }

  Future<void> _captureSellerPhoto(BuildContext context, bool back) async {
    final cubit = context.read<CarDetailCubit>();
    if (cubit.state.isBusy) return;
    final source = await askPhotoSource(context);
    if (source != null) await cubit.attachSellerPhoto(source, back: back);
  }

  Future<void> _delete(BuildContext context, Car car) async {
    final cubit = context.read<CarDetailCubit>();
    final ok = await confirmAction(
      context,
      title: 'Mashinani o‘chirish',
      message: '${car.model} ombordan butunlay o‘chiriladi.',
      confirmLabel: 'O‘chirish',
      destructive: true,
    );
    if (ok) await cubit.deleteCar();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final car = context.select<InventoryBloc, Car?>((b) => b.state.carById(carId));
    final carSale = context.select<SalesBloc, Sale?>((b) => b.state.saleForCar(carId));
    if (car == null) {
      return const Scaffold(
        body: SafeArea(
          child: EmptyHint(icon: Icons.search_off, title: 'Mashina topilmadi'),
        ),
      );
    }
    final sale = car.inStock ? null : carSale;
    final days = daysBetween(car.createdAt, today());
    // Shimmer uchun taxminiy qatorlar soni.
    const skeletonRows = 4;
    return Scaffold(
      body: AppRefresh(
        onRefresh: () => context.read<CarCostsCubit>().load(refresh: true),
        child: Column(
          children: [
            ScreenHeader(
              title: 'Mashina',
              actions: [
                if (car.inStock)
                  CarActionsMenu(
                    color: c.ink,
                    onEdit: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CarFormScreen(car: car))),
                    onDelete: () => _delete(context, car),
                  ),
              ],
            ),
            Expanded(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  ContentWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Tepada: nomi, holati, raqami va yirik narx.
                        _Hero(car: car),
                        const SizedBox(height: 12),
                        RefreshSkeleton(
                          skeleton: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: c.line),
                            ),
                            child: Shimmer(
                              child: Column(
                                children: [
                                  for (var i = 0; i < skeletonRows; i++) ...[
                                    if (i > 0) const SizedBox(height: 18),
                                    const Row(
                                      children: [SkeletonBox(width: 90, height: 13), Spacer(), SkeletonBox(width: 110, height: 15)],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Ikki ixcham plitka: qachon keldi va necha kundan beri turibdi (yoki qachon sotildi).
                              Row(
                                children: [
                                  Expanded(
                                    child: _Stat(
                                      icon: Icons.event_available_outlined,
                                      label: 'Omborga kelgan',
                                      value: formatDate(car.createdAt),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: sale != null
                                        ? _Stat(icon: Icons.sell_outlined, label: 'Sotilgan sana', value: formatDate(sale.saleDate))
                                        : _Stat(
                                            icon: Icons.schedule_rounded,
                                            label: 'Omborda turibdi',
                                            value: days == 0 ? 'Bugundan' : '$days kun',
                                            warn: days >= 60,
                                          ),
                                  ),
                                ],
                              ),
                              // Eski (rasmiy) egasi — kimdan olingan. Ma'lumot bo'lmasa ham blok turadi: shu yerdan qo'shiladi.
                              const SizedBox(height: 14),
                              Text(
                                'Kimdan olindi — pasport',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
                              ),
                              const SizedBox(height: 8),
                              const PassportUploadProgress<CarDetailCubit>(),
                              SellerPassportCard(
                                car: car,
                                onEditIds: () => _editSellerIds(context, car),
                                onCapture: (back) => _captureSellerPhoto(context, back),
                              ),
                              if (sale != null) ...[
                                const SizedBox(height: 10),
                                _Person(
                                  title: 'Kimga sotildi — yangi egasi',
                                  name: sale.buyerName,
                                  phone: sale.buyerPhone,
                                  passport: [
                                    if (sale.passportNumber.isNotEmpty) 'Pasport: ${formatDocNumber(sale.passportNumber)}',
                                    if (sale.passportPinfl.isNotEmpty) 'JShShIR: ${sale.passportPinfl}',
                                  ].join('\n'),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        // Tannarx va foyda: saytda (yoki boshqa telefonda) xarajat o'zgarsa — ro'yxat qayta yuklanadi.
                        BlocListener<InventoryBloc, InventoryState>(
                          listenWhen: (a, b) => a.carById(carId)?.totalExpenses != b.carById(carId)?.totalExpenses,
                          listener: (context, inventory) {
                            final costs = context.read<CarCostsCubit>();
                            final fresh = inventory.carById(carId);
                            final list = costs.state.expenses;
                            if (fresh != null && list != null && expensesStale(fresh, list)) costs.load(refresh: true);
                          },
                          child: CarCostsCard(car: car, sale: sale),
                        ),
                        if (car.inStock) ...[
                          const SizedBox(height: 18),
                          // O'chirish — kichik va e'tiborni tortmaydi (asosiy amal — "Sotish"). Uch nuqtada ham bor.
                          Center(
                            child: TextButton.icon(
                              onPressed: () => _delete(context, car),
                              style: TextButton.styleFrom(
                                foregroundColor: c.muted,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                minimumSize: const Size(0, 36),
                                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                              ),
                              icon: const Icon(Icons.delete_outline_rounded, size: 16),
                              label: const Text('Ombordan o‘chirish'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomBar(
        child: car.inStock
            ? BigButton(
                label: 'Shu mashinani sotish',
                icon: Icons.sell_outlined,
                large: true,
                onPressed: () => startSale(context, carId: carId),
              )
            : BigButton(
                label: 'Mijoz sahifasi',
                onPressed: sale == null
                    ? null
                    : () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContractScreen(saleId: sale.id!))),
              ),
      ),
    );
  }
}

/// Tepadagi qora karta: nomi, holati, davlat raqami, yili va narxi.
class _Hero extends StatelessWidget {
  const _Hero({required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.directions_car_rounded, size: 26, color: c.onHero),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      car.model,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.onHero, height: 1.2),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: car.inStock ? c.heroUp : Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        car.inStock ? 'Omborda' : 'Sotilgan',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: car.inStock ? c.hero : c.onHero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (car.plate.isNotEmpty) PlateBadge(plate: car.plate),
              if (car.year != null)
                Text(
                  '${car.year}-yil',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.heroMuted),
                ),
            ],
          ),
          if (car.price > 0) ...[
            const SizedBox(height: 14),
            Text('Narxi', style: TextStyle(fontSize: 12.5, color: c.heroMuted)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMoney(car.price),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: c.onHero,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Kichik ma'lumot plitkasi: belgi, yorliq va qiymat.
class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value, this.warn = false});

  final IconData icon;
  final String label;
  final String value;

  /// Uzoq turib qolgan mashina — qiymat ogohlantirish rangida.
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: warn ? c.warnInk : c.accent),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12.5, color: c.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: warn ? c.warnInk : c.ink),
          ),
        ],
      ),
    );
  }
}

/// Sotuvchi yoki xaridor: ismi, telefoni va bir bosishda qo'ng'iroq.
class _Person extends StatelessWidget {
  const _Person({required this.title, required this.name, required this.phone, this.passport = ''});

  final String title;
  final String name;
  final String phone;

  /// Hujjat qatorlari (pasport raqami, JShShIR); bo'sh — ko'rsatilmaydi.
  final String passport;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.accentBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.person_outline_rounded, size: 22, color: c.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12.5, color: c.muted)),
                const SizedBox(height: 2),
                Text(
                  name.isEmpty ? '—' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink),
                ),
                if (phone.isNotEmpty) Text(formatPhoneNumber(phone), style: TextStyle(fontSize: 13.5, color: c.muted)),
                if (passport.isNotEmpty) Text(passport, style: TextStyle(fontSize: 13.5, color: c.muted)),
              ],
            ),
          ),
          if (phone.isNotEmpty)
            IconButton(
              tooltip: 'Qo‘ng‘iroq',
              onPressed: () => callPhone(context, phone),
              style: IconButton.styleFrom(backgroundColor: c.accentBg, foregroundColor: c.accent),
              icon: const Icon(Icons.phone_rounded, size: 20),
            ),
        ],
      ),
    );
  }
}
