part of 'contract_screen.dart';

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value, this.highlight = false});

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: c.muted)),
        Text(
          value,
          style: TextStyle(fontSize: 13, fontWeight: highlight ? FontWeight.w700 : FontWeight.w600, color: highlight ? c.accent : c.ink),
        ),
      ],
    );
  }
}

class _MoneyCard extends StatelessWidget {
  const _MoneyCard({required this.sale, required this.summary});

  final Sale sale;
  final SaleSummary summary;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Panel(
      radius: 18,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 3 ta alohida, maxsus ajratilgan summalar: Narxi, To'landi, Qoldi
          Row(
            children: [
              // 1. Narxi (Jami summa)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  decoration: BoxDecoration(
                    color: c.track.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.receipt_long_rounded, size: 14, color: c.muted),
                          const SizedBox(width: 4),
                          Text(
                            'Narxi',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          formatMoney(summary.total),
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.ink,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: c.muted),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // 2. To'landi (Muvaffaqiyatli to'langan summa)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  decoration: BoxDecoration(
                    color: c.okBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: c.okInk.withValues(alpha: 0.25), width: 1.2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.check_circle_rounded, size: 14, color: c.okInk),
                          const SizedBox(width: 4),
                          Text(
                            'To‘landi',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.okInk),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AnimatedMoney(
                          value: summary.paid,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: c.okInk,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${(summary.progress * 100).round()}% yig‘ildi',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: c.okInk),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),

              // 3. Qoldi (Qolgan to'lanmagan summa)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                  decoration: BoxDecoration(
                    color: summary.isClosed ? c.okBg : (summary.isOverdue ? c.badBg : c.warnBg),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: summary.isClosed
                          ? c.okInk.withValues(alpha: 0.25)
                          : (summary.isOverdue ? c.bad.withValues(alpha: 0.4) : c.warnInk.withValues(alpha: 0.3)),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            summary.isClosed
                                ? Icons.verified_rounded
                                : (summary.isOverdue ? Icons.warning_amber_rounded : Icons.schedule_rounded),
                            size: 14,
                            color: summary.isClosed ? c.okInk : (summary.isOverdue ? c.bad : c.warnInk),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              'Qoldi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: summary.isClosed ? c.okInk : (summary.isOverdue ? c.bad : c.warnInk),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: AnimatedMoney(
                          value: summary.isClosed ? 0 : summary.remaining,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: summary.isClosed ? c.okInk : (summary.isOverdue ? c.bad : c.warnInk),
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        summary.isClosed
                            ? 'Yopilgan ✓'
                            : (sale.isPlan
                                  ? '${sale.months > summary.paidMonths ? sale.months - summary.paidMonths : 0} oy qoldi'
                                  : 'Qoldiq summa'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: summary.isClosed ? c.okInk : (summary.isOverdue ? c.bad : c.warnInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            // To'lovdan keyin chiziq asta to'ladi.
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: summary.progress),
              duration: Motion.of(context, const Duration(milliseconds: 500)),
              curve: Motion.curve,
              builder: (context, v, _) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: c.track,
                color: summary.isClosed ? c.okInk : c.accent,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            sale.isPlan ? '${summary.paidMonths} / ${sale.months} oy to‘landi' : 'Naqd sotuv · to‘liq to‘langan',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: c.muted),
          ),
          if (summary.isOverdue) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.badBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.bad.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, size: 20, color: c.bad),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${formatSom(summary.overdueAmount)} kechikdi · ${summary.overdueDays} kun o‘tdi',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.bad),
                    ),
                  ),
                ],
              ),
            ),
          ],
          // M-2: boshlang'ich to'lov qisman olingan — qoldiqqa kiradi, kechikkan emas (backend va veb bilan bir xil).
          if (summary.downShortfall > 0) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: c.warnBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.warnInk.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.timelapse_rounded, size: 20, color: c.warnInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Boshlang‘ich to‘lov qisman · qoldig‘i ${formatSom(summary.downShortfall)}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.warnInk),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Bitta oy: "3-oy · 14-avgust" — summa — holat (To'landi / Kechikdi / Kutilmoqda).
class _MonthRow extends StatelessWidget {
  const _MonthRow({required this.item, required this.current, required this.last});

  final ScheduleItem item;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (IconData icon, Color color, String status) = switch (item.state) {
      InstallmentState.paid => (Icons.check_circle_rounded, c.accent, 'To‘landi'),
      InstallmentState.overdue => (Icons.error_rounded, c.bad, item.covered > 0 ? '${formatMoney(item.left)} qoldi' : 'Kechikdi'),
      InstallmentState.partial => (Icons.timelapse_rounded, c.warnInk, '${formatMoney(item.left)} qoldi'),
      InstallmentState.upcoming => (Icons.radio_button_unchecked_rounded, c.field, current ? 'Bu oy' : 'Kutilmoqda'),
    };
    return Container(
      constraints: const BoxConstraints(minHeight: 52),
      decoration: BoxDecoration(
        border: last ? null : Border(bottom: BorderSide(color: c.divider)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${item.number}-oy · ${formatDayMonth(item.dueDate)}',
              style: TextStyle(fontSize: 14, fontWeight: current ? FontWeight.w700 : FontWeight.w500),
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(formatMoney(item.amount), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              Text(
                status,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: item.state == InstallmentState.upcoming ? (current ? c.accent : c.muted) : color,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// To'lovlar tarixi (yig'ilgan). Xato to'lov bekor qilinadi, lekin tarixda qoladi.
class _History extends StatelessWidget {
  const _History({required this.payments, required this.owner});

  final List<Payment> payments;

  /// Egasi: to'lovni bekor qilish va kim qabul qilgani.
  final bool owner;

  Future<void> _void(BuildContext context, Payment p) async {
    final cubit = context.read<ContractCubit>();
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _VoidDialog(payment: p),
    );
    if (reason != null) await cubit.voidPayment(p, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      padding: EdgeInsets.zero,
      radius: 16,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 4, 8),
          title: Text('To‘lovlar tarixi (${payments.length})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          iconColor: c.ink,
          collapsedIconColor: c.icon,
          children: [
            for (final p in payments)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            formatDate(p.date),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              decoration: p.isVoided ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          Text(
                            p.isVoided
                                ? 'Bekor qilingan'
                                : [p.kind.label, p.method.label, if (p.createdByName.isNotEmpty) 'kiritdi: ${p.createdByName}'].join(' · '),
                            style: TextStyle(fontSize: 12, color: p.isVoided ? c.bad : c.muted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '+${formatMoney(p.effectiveAmount)}',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: p.isVoided ? c.muted : c.accent,
                        decoration: p.isVoided ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (p.isDeletable && owner)
                      IconButton(
                        tooltip: 'Bekor qilish',
                        onPressed: () => _void(context, p),
                        icon: Icon(Icons.undo_rounded, color: c.icon, size: 20),
                      )
                    else
                      const SizedBox(width: 48),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
