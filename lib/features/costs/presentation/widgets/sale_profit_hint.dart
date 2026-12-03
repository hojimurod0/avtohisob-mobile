import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../cars/domain/entities/car.dart';
import '../bloc/car_costs_cubit.dart';

/// Sotish formasida: tanlangan mashina tannarxi ma'lum bo'lsa — "Shu narxda foyda +1 200" (zarar — qizil). Foizsiz.
class SaleProfitHint extends StatelessWidget {
  const SaleProfitHint({super.key, required this.car, required this.price});

  final Car car;
  final int price;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(car.id),
      create: (context) {
        final cubit = CarCostsCubit(carId: car.id!, getExpenses: context.read());
        // v3 server tannarxni mashina bilan beradi (`cost_total`) — xarajatlar ro'yxati so'ralmaydi.
        if (car.costTotal == null) cubit.load();
        return cubit;
      },
      child: _Hint(car: car, price: price),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.car, required this.price});

  final Car car;
  final int price;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final profit = context.select<CarCostsCubit, int?>((cubit) => cubit.state.costOf(car).profitAt(price));
    if (profit == null) return const SizedBox(width: double.infinity);
    final loss = profit < 0;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: loss ? c.badBg : c.okBg, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Icon(loss ? Icons.trending_down_rounded : Icons.trending_up_rounded, size: 18, color: loss ? c.badInk : c.okInk),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                loss ? 'Shu narxda zarar −${formatMoney(-profit)}' : 'Shu narxda foyda +${formatMoney(profit)}',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: loss ? c.badInk : c.okInk),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
