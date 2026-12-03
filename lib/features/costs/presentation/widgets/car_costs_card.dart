import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../auth/presentation/user_access.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../domain/entities/car_expense.dart';
import '../bloc/car_costs_cubit.dart';
import 'expense_sheets.dart';

/// Mashina sahifasidagi "Tannarx va foyda": olingan narxi, xarajatlar, keyin hisob —
/// Olingan narxi → Qilingan xarajatlar → Sotilgan narxi → Foyda/Zarar. Foizlar yo'q.
/// v3: xodim ham individual olingan narx, xarajatlar, tannarx va foydani ko'radi (salonning umumiy foydasi — yo'q).
/// Faqat egasi: xarajatni o'chirish va kiritilgan olingan narxni almashtirish (eski yozuv o'chiriladi —
/// `DELETE /expenses` egasiga). Xodim olingan narxni faqat hali kiritilmagan bo'lsa qo'ya oladi.
/// [CarCostsCubit] yuqorida berilgan bo'lishi kerak.
class CarCostsCard extends StatelessWidget {
  const CarCostsCard({super.key, required this.car, this.sale});

  final Car car;
  final Sale? sale;

  Future<void> _editPurchase(BuildContext context, int current) async {
    final cubit = context.read<CarCostsCubit>();
    final amount = await showPurchasePriceSheet(context, current: current);
    if (amount != null && amount != current) await cubit.setPurchasePrice(amount, date: car.createdAt);
  }

  Future<void> _add(BuildContext context) async {
    final cubit = context.read<CarCostsCubit>();
    final input = await showCarExpenseSheet(context);
    if (input != null) await cubit.addExpense(title: input.title, amount: input.amount, date: input.date);
  }

  Future<void> _delete(BuildContext context, CarExpense e) async {
    final cubit = context.read<CarCostsCubit>();
    final ok = await confirmAction(
      context,
      title: 'Xarajatni o‘chirish',
      message: '${e.title} — ${formatMoney(e.amount)}',
      confirmLabel: 'O‘chirish',
      destructive: true,
    );
    if (ok) await cubit.deleteExpense(e);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.watch<CarCostsCubit>().state;
    final cost = state.costOf(car);
    final extras = state.extras;
    final owner = context.isOwner;
    final canDelete = owner;
    // Ro'yxat yuklangach: xodim faqat kiritilmagan olingan narxni qo'ya oladi.
    final canEditPurchase = state.expenses != null && (owner || cost.purchase == 0);
    final price = sale?.price ?? car.price;
    final profit = cost.profitAt(price);
    final busy = state.action.isBusy;

    return Panel(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.payments_outlined, size: 20, color: c.accent),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Tannarx va foyda', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
              if (state.loading || busy)
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (state.expenses == null && state.error != null)
            Row(
              children: [
                Expanded(
                  child: Text(state.error!, style: TextStyle(fontSize: 13.5, color: c.badInk)),
                ),
                TextButton(onPressed: () => context.read<CarCostsCubit>().load(refresh: true), child: const Text('Qayta urinish')),
              ],
            ),
          _CostRow(
            icon: Icons.shopping_cart_outlined,
            title: 'Olingan narxi',
            subtitle: car.sellerName.isNotEmpty ? '${car.sellerName}dan' : 'Mashina necha pulga olingani',
            amount: cost.purchase > 0 ? formatMoney(cost.purchase) : null,
            emptyText: state.expenses == null ? '…' : 'Kiritilmagan',
            trailing: canEditPurchase
                ? IconButton(
                    tooltip: cost.purchase > 0 ? 'Olingan narxini o‘zgartirish' : 'Olingan narxini kiritish',
                    onPressed: busy ? null : () => _editPurchase(context, cost.purchase),
                    icon: Icon(Icons.edit_outlined, size: 19, color: c.muted),
                  )
                : const SizedBox(width: 12),
          ),
          for (final e in extras)
            _CostRow(
              icon: Icons.build_outlined,
              warn: true,
              title: e.title,
              subtitle: formatDate(e.date),
              amount: formatMoney(e.amount),
              trailing: canDelete
                  ? IconButton(
                      tooltip: 'O‘chirish',
                      onPressed: busy ? null : () => _delete(context, e),
                      icon: Icon(Icons.delete_outline_rounded, size: 19, color: c.muted),
                    )
                  : const SizedBox(width: 12),
            ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              onPressed: busy || state.expenses == null ? null : () => _add(context),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.accent,
                side: BorderSide(color: c.line),
                minimumSize: const Size(0, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Xarajat qo‘shish'),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: cost.known
                ? Container(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
                    decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(14)),
                    child: Column(
                      children: [
                        _CalcRow(label: 'Olingan narxi', value: formatMoney(cost.purchase)),
                        _CalcRow(label: 'Qilingan xarajatlar', value: formatMoney(cost.extra), color: c.warnInk),
                        if (price > 0) _CalcRow(label: sale != null ? 'Sotilgan narxi' : 'Sotish narxi', value: formatMoney(price)),
                        if (profit != null)
                          _CalcRow(
                            label: profit < 0 ? 'Zarar' : (sale != null ? 'Foyda' : 'Kutilgan foyda'),
                            value: formatMoney(profit),
                            color: profit < 0 ? c.bad : c.okInk,
                            total: true,
                            // Foyda sahifasidagi oylik foydadan farqi: ijara, maosh kabi umumiy xarajatlar bu yerda ayrilmaydi.
                            note: 'umumiy xarajatlarsiz',
                          )
                        else
                          _CalcRow(label: 'Jami ketgan pul', value: formatMoney(cost.total), total: true),
                      ],
                    ),
                  )
                : Text(
                    state.expenses == null ? '' : 'Olingan narxini kiriting — foyda avtomatik hisoblanadi.',
                    style: TextStyle(fontSize: 13.5, color: c.muted),
                  ),
          ),
        ],
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.trailing,
    this.emptyText = '',
    this.warn = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// null — kiritilmagan ([emptyText]).
  final String? amount;
  final String emptyText;
  final Widget trailing;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: warn ? c.warnBg : c.accentBg, borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, size: 18, color: warn ? c.warnInk : c.accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            amount ?? emptyText,
            style: amount == null
                ? TextStyle(fontSize: 13, color: c.muted)
                : const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
          ),
          trailing,
        ],
      ),
    );
  }
}

class _CalcRow extends StatelessWidget {
  const _CalcRow({required this.label, required this.value, this.color, this.total = false, this.note});

  final String label;

  /// Yorliq ostidagi kichik izoh (masalan, "umumiy xarajatlarsiz").
  final String? note;
  final String value;
  final Color? color;
  final bool total;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: total ? Border(top: BorderSide(color: c.divider)) : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: total ? 15 : 14,
                    fontWeight: total ? FontWeight.w700 : FontWeight.w500,
                    color: total ? c.ink : c.muted,
                  ),
                ),
                if (note != null) Text(note!, style: TextStyle(fontSize: 12, color: c.muted)),
              ],
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: total ? 17 : 15,
              fontWeight: FontWeight.w700,
              color: color ?? c.ink,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
