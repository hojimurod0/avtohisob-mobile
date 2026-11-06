import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../sales/presentation/screens/contract_screen.dart';
import '../../../sales/presentation/widgets/receive_payment_sheet.dart';

/// Mijozlar sahifasining o'ng pastidagi "Yangi to'lov" tugmasi.
/// Bosiladi → ism yoziladi → mijoz tanlanadi → to'lov oynasi ochiladi.
class QuickPaymentButton extends StatelessWidget {
  const QuickPaymentButton({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return FloatingActionButton.extended(
      heroTag: 'quick-payment',
      onPressed: () => openQuickPayment(context),
      backgroundColor: c.accent,
      foregroundColor: c.onAccent,
      elevation: 3,
      icon: const Icon(Icons.add_card_rounded),
      label: const Text('Yangi to‘lov', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
    );
  }
}

/// Mijoz tanlash oynasi. Tanlangach — to'lov qabul qilish oynasi.
Future<void> openQuickPayment(BuildContext context) async {
  final sale = await showModalBottomSheet<Sale>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _ClientPickerSheet(hostContext: context),
  );
  if (sale != null && context.mounted) await showReceivePayment(context, sale);
}

class _ClientPickerSheet extends StatefulWidget {
  const _ClientPickerSheet({required this.hostContext});

  /// Oyna yopilgach mijoz sahifasini ochish uchun.
  final BuildContext hostContext;

  @override
  State<_ClientPickerSheet> createState() => _ClientPickerSheetState();
}

class _ClientPickerSheetState extends State<_ClientPickerSheet> {
  String _query = '';

  /// Har bir so'z alohida qidiriladi ("ali cobalt", "01 a 123"): ism, telefon, mashina nomi, yili,
  /// davlat raqami, pasport raqami va izoh bo'yicha. Hamma so'z topilsa — mos keladi.
  bool _matches(Sale sale, Car? car) {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final plate = normalizePlate(car?.plate ?? '');
    final phone = sale.buyerPhone.replaceAll(RegExp(r'\D'), '');
    final haystack = [
      sale.buyerName,
      car?.model ?? '',
      if (car?.year != null) '${car!.year}',
      sale.passportNumber,
      sale.note,
      sale.isPlan ? 'nasiya' : 'naqd',
    ].join(' ').toLowerCase();
    // Raqam butunligicha ham qidiriladi: "01A123" yoki "01 A 123 BC".
    if (plate.isNotEmpty && normalizePlate(q).length >= 2 && plate.contains(normalizePlate(q))) return true;
    final digitsAll = q.replaceAll(RegExp(r'\D'), '');
    if (digitsAll.length >= 4 && phone.contains(digitsAll)) return true;
    return q.split(RegExp(r'\s+')).every((word) {
      if (haystack.contains(word)) return true;
      final w = normalizePlate(word);
      if (w.isNotEmpty && plate.contains(w)) return true;
      final d = word.replaceAll(RegExp(r'\D'), '');
      return d.length >= 3 && d.length == word.length && phone.contains(d);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sales = context.watch<SalesBloc>().state;
    final inventory = context.watch<InventoryBloc>().state;

    // Hamma mijozlar: kechikkanlar tepada, keyin to'lov kuni yaqinlari, qarzi yopilganlar — eng pastda.
    final list =
        [
          for (final s in sales.sales)
            if (_matches(s, inventory.carById(s.carId))) s,
        ]..sort((a, b) {
          final sa = sales.summaryOf(a);
          final sb = sales.summaryOf(b);
          if (sa.isClosed != sb.isClosed) return sa.isClosed ? 1 : -1;
          if (sa.isOverdue != sb.isOverdue) return sa.isOverdue ? -1 : 1;
          final da = sa.next?.dueDate ?? DateTime(2100);
          final db = sb.next?.dueDate ?? DateTime(2100);
          return da.compareTo(db);
        });

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Yangi to‘lov', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('Kim to‘lov qildi? Ism, mashina yoki raqamini yozing', style: TextStyle(fontSize: 14, color: c.muted)),
                const SizedBox(height: 12),
                TextField(
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: 'Ism, telefon, mashina, raqam (01 A 123)…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: c.track,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: list.isEmpty
                ? EmptyHint(
                    icon: Icons.person_search_rounded,
                    title: _query.isEmpty ? 'Mijoz yo‘q' : 'Topilmadi',
                    message: _query.isEmpty ? null : 'Boshqacha yozib ko‘ring',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final sale = list[i];
                      final s = sales.summaryOf(sale);
                      final car = inventory.carById(sale.carId);
                      final late = s.isOverdue;
                      final closed = s.isClosed;
                      final amount = late ? s.overdueAmount : (s.next?.left ?? s.remaining);
                      final when = closed
                          ? 'Qarz yopilgan'
                          : late
                          ? '${s.overdueDays} kun kechikdi'
                          : (s.next != null ? formatDate(s.next!.dueDate) : 'Qoldiq');
                      return Panel(
                        radius: 14,
                        // Qarzi yopilgan mijoz — to'lov emas, mijoz sahifasi ochiladi.
                        onTap: () {
                          if (!closed) return Navigator.pop(context, sale);
                          Navigator.pop(context);
                          Navigator.of(widget.hostContext).push(MaterialPageRoute(builder: (_) => ContractScreen(saleId: sale.id!)));
                        },
                        color: late ? c.badBg : null,
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: (late ? c.bad : c.accent).withValues(alpha: 0.15),
                              child: Text(
                                sale.buyerName.trim().isEmpty ? '?' : sale.buyerName.trim()[0].toUpperCase(),
                                style: TextStyle(fontWeight: FontWeight.w800, color: late ? c.bad : c.accent),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    sale.buyerName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    [car?.model ?? 'Mashina', if ((car?.plate ?? '').isNotEmpty) car!.plate].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 13, color: c.muted),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (!closed)
                                  Text(
                                    formatMoney(amount),
                                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: late ? c.bad : c.ink),
                                  ),
                                Text(
                                  when,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: late
                                        ? c.bad
                                        : closed
                                        ? c.okInk
                                        : c.muted,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
