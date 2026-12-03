part of 'sold_screen.dart';

/// "SMS yuborilsinmi?" — xaridorga ketadigan ma'lumot va matn ko'rinib turadi.
class _SmsOfferSheet extends StatelessWidget {
  const _SmsOfferSheet({required this.sale, required this.summary, required this.message});

  final Sale sale;
  final SaleSummary summary;
  final String message;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cur = currencyLabel(sale.currency);
    final rows = <(String, String, Color?)>[
      ('Narxi', '${formatMoney(sale.contractTotal)} $cur', null),
      ('To‘ladi', '${formatMoney(summary.paid)} $cur', c.okInk),
      if (sale.isPlan) ...[
        ('Qoldi', '${formatMoney(summary.remaining)} $cur', c.warnInk),
        ('Muddat', '${sale.months} oy', null),
        ('Har oy', '${formatMoney(sale.monthlyPayment)} $cur', null),
        ('1-to‘lov', formatDate(sale.firstDue), null),
      ],
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.line, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.sms_outlined, color: c.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Xaridorga SMS yuborilsinmi?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    Text('${sale.buyerName} · ${formatPhoneNumber(sale.buyerPhone)}', style: TextStyle(fontSize: 13, color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Panel(
            radius: 14,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: [
                for (final r in rows)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(r.$1, style: TextStyle(fontSize: 14, color: c.muted)),
                        ),
                        Text(
                          r.$2,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: r.$3 ?? c.ink),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'SMS matni',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
            child: Text(message, style: const TextStyle(fontSize: 13, height: 1.4)),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: BigButton(label: 'Keyinroq', outline: true, onPressed: () => Navigator.pop(context, false)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BigButton(label: 'Yuborish', icon: Icons.send_rounded, onPressed: () => Navigator.pop(context, true)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
