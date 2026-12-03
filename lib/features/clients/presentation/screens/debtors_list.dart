import '../../../../core/widgets/shimmer.dart';
import '../../../../core/constants/app_info.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../sales/domain/logic/sms_templates.dart';
import '../../../sales/presentation/widgets/share_message_sheet.dart';
import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/utils/launchers.dart';
import '../../../sales/presentation/screens/contract_screen.dart';
import 'clients_query.dart';

/// Qarzdorlar: oddiy ro'yxat — kim, qaysi mashina, qancha va necha kun kechikdi.
/// Pastida bugun to'lov kuni kelganlar.
class DebtorsList extends StatefulWidget {
  const DebtorsList({super.key});

  @override
  State<DebtorsList> createState() => _DebtorsListState();
}

class _DebtorsListState extends State<DebtorsList> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  String _query = '';

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = context.colors;
    final sales = context.watch<SalesBloc>().state;
    final inventory = context.watch<InventoryBloc>().state;
    // Jami summa va soni — hamma kechikkanlar bo'yicha; qidiruv faqat kartalarni saralaydi.
    final total = sales.overdue.fold(0, (sum, s) => sum + sales.summaryOf(s).overdueAmount);
    final overdue = sales.overdue.where((s) => clientMatches(_query, inventory, s)).toList();
    final today = sales.dueToday.where((s) => clientMatches(_query, inventory, s)).toList();
    final firstLoad = sales.status == LoadStatus.loading && sales.sales.isEmpty;

    // Birinchi yuklanishda yoki pastga tortib yangilanayotganda — qarzdor kartalari o'rnida shimmer.
    final skeleton = AppRefresh(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [SkeletonColumn(count: (overdue.length + today.length).clamp(3, 6), tileHeight: 76, leading: 0)],
      ),
    );
    if (firstLoad) return skeleton;
    final body = ValueListenableBuilder<bool>(
      valueListenable: appRefreshing,
      builder: (context, refreshing, _) => refreshing ? skeleton : _debtorsBody(c, sales, overdue, today, total),
    );
    if (sales.overdue.isEmpty && sales.dueToday.isEmpty) return body;
    // Qidiruv ro'yxatdan tashqarida: yangilanayotganda ham joyida turadi va yozilgan matn yo'qolmaydi.
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SearchBox(hint: 'Ism, telefon, mashina yoki pasport', onChanged: (v) => setState(() => _query = v.trim())),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _debtorsBody(AppColors c, SalesState sales, List<Sale> overdue, List<Sale> today, int total) {
    if (sales.overdue.isEmpty && sales.dueToday.isEmpty) {
      return AppRefresh(
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SizedBox(height: 60),
            EmptyHint(icon: Icons.check_circle_outline_rounded, title: 'Qarzdor yo‘q', message: 'Hamma mijozlar o‘z vaqtida to‘layapti'),
          ],
        ),
      );
    }
    return AppRefresh(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (sales.overdue.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: c.badBg, borderRadius: BorderRadius.circular(14)),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: c.badInk, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${sales.overdue.length} kishi kechiktirgan',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.badInk),
                    ),
                  ),
                  Text(
                    formatSom(total),
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.badInk),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            for (final s in overdue) ...[DebtorCard(saleId: s.id!, late: true), const SizedBox(height: 10)],
          ],
          if (today.isNotEmpty) ...[
            const SizedBox(height: 8),
            const SectionTitle('Bugun to‘lov kuni', size: 16),
            const SizedBox(height: 8),
            for (final s in today) ...[DebtorCard(saleId: s.id!, late: false), const SizedBox(height: 10)],
          ],
          if (overdue.isEmpty && today.isEmpty) const EmptyHint(icon: Icons.search_off_rounded, title: 'Hech kim topilmadi'),
        ],
      ),
    );
  }
}

class DebtorCard extends StatelessWidget {
  const DebtorCard({super.key, required this.saleId, required this.late});

  final int saleId;
  final bool late;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sales = context.read<SalesBloc>().state;
    final sale = sales.saleById(saleId)!;
    final s = sales.summaryOf(sale);
    // watch: mashinalar ro'yxati keyinroq yuklansa ham karta yangilanadi.
    final car = context.select<InventoryBloc, Car?>((b) => b.state.carById(sale.carId));
    final carLine = [car?.model ?? 'Mashina', if ((car?.plate ?? '').isNotEmpty) car!.plate].join(' · ');
    final amount = late ? s.overdueAmount : (s.next?.left ?? 0);

    return Panel(
      radius: 16,
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ContractScreen(saleId: saleId))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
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
                    const SizedBox(height: 2),
                    Text(
                      carLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13, color: c.muted),
                    ),
                    if (sale.buyerPhone.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        formatPhoneNumber(sale.buyerPhone),
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.muted),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatMoney(amount),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: late ? c.bad : c.ink,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: late ? c.bad.withValues(alpha: 0.12) : c.track,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      late ? '${s.overdueDays} kun kechikdi' : 'bugun to‘laydi',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: late ? c.bad : c.accent),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (sale.buyerPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  // Katta tugmalar: barmoq bilan oson bosiladi.
                  child: FilledButton.icon(
                    onPressed: () => callPhone(context, sale.buyerPhone),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.phone_rounded, size: 22),
                    label: const Text('Qo‘ng‘iroq', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    // Eslatma: SMS, Telegram yoki nusxa (salon, kechikish, keyingi to'lov, qoldiq, havola).
                    onPressed: () {
                      final link = AppInfo.publicDebtUrl(sale.publicLinkToken);
                      showShareMessageSheet(
                        context,
                        title: 'Eslatma yuborish',
                        phone: sale.buyerPhone,
                        message: SmsTemplates.debtReminder(
                          sale: sale,
                          summary: s,
                          carModel: car?.model ?? 'Avtomobil',
                          dealership: context.read<AuthBloc>().state.user?.dealershipName ?? '',
                          link: link.isEmpty ? null : link,
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.ink,
                      side: BorderSide(color: c.accent, width: 1.5),
                      minimumSize: const Size(0, 52),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: Icon(Icons.sms_rounded, size: 22, color: c.accent),
                    label: const Text('Eslatma', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
