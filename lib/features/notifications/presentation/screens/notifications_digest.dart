part of 'notifications_screen.dart';

/// Bugungi holat: kechikkanlar, bugun va ertaga to'laydiganlar (telefondagi ma'lumotdan).
/// Faqatgina SalesBloc o'zgarganda qayta chiziladi (bildirishnoma ro'yxati scroll qilinganda emas).
class _TodayDigest extends StatelessWidget {
  const _TodayDigest({required this.onOpenDebtors});

  final VoidCallback onOpenDebtors;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return BlocBuilder<SalesBloc, SalesState>(
      buildWhen: (prev, curr) => prev.sales != curr.sales || prev.summaries != curr.summaries || prev.asOf != curr.asOf,
      builder: (context, s) {
        final overdue = s.overdue;
        final dueToday = s.dueToday;
        final todaySales = dueToday.where((x) => !s.summaryOf(x).isOverdue).toList();
        final tomorrow = s.dueInOneDay;

        String names(List<Sale> list) {
          final shown = list.take(3).map((x) => x.buyerName.split(' ').first).join(', ');
          return list.length > 3 ? '$shown va yana ${list.length - 3} kishi' : shown;
        }

        var todaySum = 0;
        for (final x in todaySales) {
          todaySum += s.summaryOf(x).next?.left ?? 0;
        }

        var tomorrowSum = 0;
        for (final x in tomorrow) {
          tomorrowSum += s.summaryOf(x).next?.left ?? 0;
        }

        final rows = [
          if (overdue.isNotEmpty)
            (
              Icons.warning_amber_rounded,
              c.bad,
              '${overdue.length} kishining to‘lovi kechikyapti',
              '${formatSom(s.overdueTotal)} · ${names(overdue)}',
            ),
          if (todaySales.isNotEmpty)
            (
              Icons.today_rounded,
              c.warn,
              'Bugun ${todaySales.length} kishi to‘lashi kerak',
              '${formatSom(todaySum)} · ${names(todaySales)}',
            ),
          if (tomorrow.isNotEmpty)
            (Icons.event_rounded, c.accent, 'Ertaga ${tomorrow.length} kishi to‘laydi', '${formatSom(tomorrowSum)} · ${names(tomorrow)}'),
        ];

        if (rows.isEmpty) {
          return Panel(
            color: c.okBg,
            border: false,
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: c.okInk),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Bugun kechikkan va to‘lov kuni kelgan mijoz yo‘q',
                    style: TextStyle(fontWeight: FontWeight.w600, color: c.okInk),
                  ),
                ),
              ],
            ),
          );
        }

        return Panel(
          onTap: onOpenDebtors,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'Bugungi holat',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
                  ),
                  const Spacer(),
                  Text(
                    'Qarzdorlar',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.accent),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 18, color: c.accent),
                ],
              ),
              for (final r in rows) ...[
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(color: r.$2.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(11)),
                      child: Icon(r.$1, size: 20, color: r.$2),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.$3, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                          const SizedBox(height: 2),
                          Text(
                            r.$4,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Kun guruhi sarlavhasi va soni.
class _DayHeaderView extends StatelessWidget {
  const _DayHeaderView({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted, letterSpacing: -0.2),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
            decoration: BoxDecoration(color: c.line.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(10)),
            child: Text(
              '$count',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: c.muted),
            ),
          ),
        ],
      ),
    );
  }
}
