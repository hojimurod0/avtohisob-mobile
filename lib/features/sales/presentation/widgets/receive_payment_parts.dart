part of 'receive_payment_sheet.dart';

/// To'lov sanasi (bosilsa — sana tanlash).
class _PaymentDateField extends StatelessWidget {
  const _PaymentDateField({required this.date, required this.onTap});

  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                border: Border.all(color: c.line),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_today_rounded, size: 18, color: c.icon),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(formatDate(date), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Taqsimot rejasi: summa qaysi oylarga tushadi (eng eskisidan boshlab) va to'lovdan keyingi qarz.
class _DistributionPreview extends StatelessWidget {
  const _DistributionPreview({required this.allocations, required this.remainingAfter});

  final List<PaymentAllocation> allocations;
  final int remainingAfter;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.pie_chart_outline_rounded, size: 16, color: c.accent),
              const SizedBox(width: 6),
              const Text('To‘lov taqsimoti (FIFO)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 8),
          for (final alloc in allocations) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      alloc.displayLabel,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: alloc.isOverdue ? c.bad : c.ink),
                    ),
                  ),
                  Text(
                    formatMoney(alloc.amount),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: alloc.isOverdue ? c.bad : c.ink),
                  ),
                ],
              ),
            ),
          ],
          const Divider(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('To‘lovdan keyingi qarz:', style: TextStyle(fontSize: 12, color: c.muted)),
              Text(
                remainingAfter == 0 ? 'To‘liq yopiladi' : formatMoney(remainingAfter),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: remainingAfter == 0 ? c.okInk : c.ink),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Tasdiqlash qadami: kiritilgan ma'lumotlar va yopiladigan qarzlar.
class _ReviewSummary extends StatelessWidget {
  const _ReviewSummary({
    required this.buyerName,
    required this.date,
    required this.method,
    required this.note,
    required this.amount,
    required this.remainingAfter,
    required this.allocations,
  });

  final String buyerName;
  final DateTime date;
  final PaymentMethod method;
  final String note;
  final int amount;
  final int remainingAfter;
  final List<PaymentAllocation> allocations;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.line),
          ),
          child: Column(
            children: [
              _reviewRow(c, 'Mijoz', buyerName),
              _reviewRow(c, 'Sana', formatDate(date)),
              _reviewRow(c, 'To‘lov usuli', method.label),
              if (note.isNotEmpty) _reviewRow(c, 'Izoh', note),
              const Divider(height: 20),
              _reviewRow(c, 'Qabul qilinadigan summa', formatMoney(amount), highlight: true, color: c.accent),
              const SizedBox(height: 4),
              _reviewRow(
                c,
                'To‘lovdan keyingi qoldiq',
                remainingAfter == 0 ? 'To‘liq yopiladi' : formatMoney(remainingAfter),
                highlight: true,
                color: remainingAfter == 0 ? c.okInk : c.ink,
              ),
            ],
          ),
        ),
        if (allocations.isNotEmpty) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: c.okBg, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  // Qisman to'lanadigan oy "yopiladigan" deb ko'rsatilmaydi.
                  allocations.every((a) => a.isFullyCovered)
                      ? 'Yopiladigan qarzlar (${allocations.length} ta):'
                      : 'To‘lov taqsimoti (${allocations.length} ta):',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.okInk),
                ),
                const SizedBox(height: 6),
                for (final alloc in allocations) ...[
                  Text('• ${alloc.displayLabel}: ${formatMoney(alloc.amount)}', style: TextStyle(fontSize: 12, color: c.okInk)),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

Widget _reviewRow(AppColors c, String label, String value, {bool highlight = false, Color? color}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: c.muted)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: highlight ? 15 : 13,
              fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
              color: color ?? c.ink,
            ),
          ),
        ),
      ],
    ),
  );
}
