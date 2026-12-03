part of 'contract_screen.dart';

/// Xaridor ID-karta raqami va JShShIR (bosilsa tahrirlanadi).
class _PassportIds extends StatelessWidget {
  const _PassportIds({required this.sale});

  final Sale sale;

  Future<void> _edit(BuildContext context) async {
    final cubit = context.read<ContractCubit>();
    final result = await editPassportIds(context, number: sale.passportNumber, pinfl: sale.passportPinfl);
    if (result != null) await cubit.updatePassportIds(number: result.$1, pinfl: result.$2);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final number = sale.passportNumber.isEmpty ? 'Kiritilmagan' : formatDocNumber(sale.passportNumber);
    return InkWell(
      onTap: () => _edit(context),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            Icon(Icons.badge_outlined, size: 22, color: c.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ID: $number', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  // JShShIR endi so'ralmaydi: faqat avval kiritilgan bo'lsa ko'rinadi.
                  if (sale.passportPinfl.isNotEmpty) Text('JShShIR: ${sale.passportPinfl}', style: TextStyle(fontSize: 12, color: c.muted)),
                ],
              ),
            ),
            Icon(Icons.edit_outlined, size: 18, color: c.icon),
          ],
        ),
      ),
    );
  }
}

/// Xato to'lovni bekor qilish: sababi so'raladi (controller dialog ichida yashaydi).
class _VoidDialog extends StatefulWidget {
  const _VoidDialog({required this.payment});

  final Payment payment;

  @override
  State<_VoidDialog> createState() => _VoidDialogState();
}

class _VoidDialogState extends State<_VoidDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payment;
    return AlertDialog(
      title: const Text('To‘lovni bekor qilish', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${formatDate(p.date)}: ${formatSom(p.effectiveAmount)}. Yozuv tarixda qoladi, qarz qayta tiklanadi.',
            style: TextStyle(fontSize: 14, color: context.colors.muted),
          ),
          const SizedBox(height: 12),
          LabeledField(label: 'Sababi', controller: _reason, hint: 'Masalan: xato kiritildi', autofocus: true),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Yo‘q')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _reason.text.trim().isEmpty ? 'Xato kiritildi' : _reason.text.trim()),
          child: const Text('Bekor qilish'),
        ),
      ],
    );
  }
}

/// Oyma-oy to'lovlar: kechikkan oylar va navbatdagi oy; qolganlari "Barcha oylar" bosilganda.
class _ScheduleSection extends StatefulWidget {
  const _ScheduleSection({required this.schedule, required this.now});

  final List<ScheduleItem> schedule;
  final DateTime now;

  @override
  State<_ScheduleSection> createState() => _ScheduleSectionState();
}

class _ScheduleSectionState extends State<_ScheduleSection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final schedule = widget.schedule;
    final nextIndex = schedule.indexWhere((e) => e.state != InstallmentState.paid && e.state != InstallmentState.overdue);
    final short = [
      for (final e in schedule)
        if (e.state == InstallmentState.overdue || (nextIndex >= 0 && e.number == schedule[nextIndex].number)) e,
    ];
    final visible = _all || short.isEmpty ? schedule : short;
    final hidden = schedule.length - visible.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: SectionTitle('Oyma-oy to‘lovlar', size: 16)),
            if (short.isNotEmpty && short.length < schedule.length)
              TextButton(
                onPressed: () => setState(() => _all = !_all),
                style: TextButton.styleFrom(foregroundColor: c.accent),
                child: Text(_all ? 'Kamroq' : 'Barcha oylar (${schedule.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Panel(
          radius: 16,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Column(
            children: [
              for (var i = 0; i < visible.length; i++)
                _MonthRow(
                  item: visible[i],
                  current: visible[i].dueDate.year == widget.now.year && visible[i].dueDate.month == widget.now.month,
                  last: i == visible.length - 1,
                ),
            ],
          ),
        ),
        if (!_all && hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Yana $hidden oy — "Barcha oylar" ni bosing',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: c.muted),
            ),
          ),
      ],
    );
  }
}

/// Mijoz sahifasi yangilanayotganda: pul kartasi va to'lovlar o'rnida shimmer.
class _ContractSkeleton extends StatelessWidget {
  const _ContractSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget panel(double height, Widget child) => Container(
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.line),
      ),
      child: Shimmer(child: child),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        panel(
          132,
          const Row(
            children: [
              Expanded(child: SkeletonBox(height: 100, radius: 12)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 100, radius: 12)),
              SizedBox(width: 10),
              Expanded(child: SkeletonBox(height: 100, radius: 12)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        panel(
          190,
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 140, height: 16),
              SizedBox(height: 16),
              SkeletonBox(height: 34, radius: 10),
              SizedBox(height: 10),
              SkeletonBox(height: 34, radius: 10),
              SizedBox(height: 10),
              SkeletonBox(height: 34, radius: 10),
            ],
          ),
        ),
      ],
    );
  }
}

/// Avtosalon nomi (bo'sh bo'lishi mumkin).
String _dealership(BuildContext context) => context.read<AuthBloc>().state.user?.dealershipName.trim() ?? '';

/// "Eslatma yuborish": salon, kechikish, keyingi to'lov, qoldiq va qarz havolasi (bo'lsa) — SMS, Telegram yoki nusxa.
void _sendReminder(BuildContext context, Sale sale, SaleSummary summary, String carModel) {
  final link = AppInfo.publicDebtUrl(sale.publicLinkToken);
  showShareMessageSheet(
    context,
    title: 'Eslatma yuborish',
    phone: sale.buyerPhone,
    message: SmsTemplates.debtReminder(
      sale: sale,
      summary: summary,
      carModel: carModel,
      dealership: _dealership(context),
      link: link.isEmpty ? null : link,
    ),
  );
}
