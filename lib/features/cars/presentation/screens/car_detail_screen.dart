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
import '../../../auth/presentation/user_access.dart';
import '../widgets/car_photos_section.dart';

part 'car_detail_widgets.dart';

/// Mashina: nomi, yili, davlat raqami. Omborda bo'lsa — "Sotish", sotilgan bo'lsa — kimga sotilgani.
class CarDetailScreen extends StatelessWidget {
  const CarDetailScreen({super.key, required this.carId, this.heroTag});

  final int carId;

  /// Ro'yxatdagi kartaning Hero tegi — berilsa, shu kartadan uchib kelgandek ochiladi.
  final Object? heroTag;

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
          child: _CarDetailView(carId: carId, heroTag: heroTag),
        ),
      ),
    );
  }
}

class _CarDetailView extends StatelessWidget {
  const _CarDetailView({required this.carId, this.heroTag});

  final int carId;
  final Object? heroTag;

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
    final carSaleClosed = context.select<SalesBloc, bool>(
      (b) => carSale?.id != null && (b.state.summaries[carSale!.id]?.isClosed ?? false),
    );
    if (car == null) {
      return const Scaffold(
        body: SafeArea(
          child: EmptyHint(icon: Icons.search_off, title: 'Mashina topilmadi'),
        ),
      );
    }
    final sale = car.inStock ? null : carSale;
    final days = daysBetween(car.createdAt, today());
    // Mashinani o'chirish — faqat egasiga.
    final owner = context.isOwner;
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
                    onDelete: owner ? () => _delete(context, car) : null,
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
                              // Mashina rasmi hech qayerda qo'shilmaydi (egasining qarori) — borlari ko'rinadi,
                              // rasm bo'lmasa bo'lim chiqmaydi.
                              CarPhotosSection(carId: car.id!, canAdd: false, heroTag: heroTag, coverPhotoId: car.coverPhotoId),
                              const SizedBox(height: 12),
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
                              const SizedBox(height: 10),
                              _WhoBlock(car: car, sale: sale, closed: carSaleClosed),
                              if (sale != null) ...[
                                const SizedBox(height: 10),
                                _Person(
                                  title: 'Kimga sotildi — yangi egasi',
                                  name: sale.buyerName,
                                  phone: sale.buyerPhone,
                                  passport: [
                                    if (sale.passportNumber.isNotEmpty) 'ID: ${formatDocNumber(sale.passportNumber)}',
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
                        if (car.inStock && owner) ...[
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
