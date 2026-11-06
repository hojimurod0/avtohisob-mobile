part of 'sell_screen.dart';

/// Tasdiqlash: hamma ma'lumot ro'yxat ko'rinishida, keyin "Sotuvni tasdiqlash".
class _ConfirmScreen extends StatelessWidget {
  const _ConfirmScreen({this.onSold});

  final VoidCallback? onSold;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SellCubit>();
    final s = context.watch<SellCubit>().state;
    final car = context.read<InventoryBloc>().state.carById(s.carId ?? -1);
    final phone = cleanPhoneDigits(s.buyerPhone).isEmpty ? '' : s.buyerPhone;
    // Server sotuvni rad etsa (masalan, ism yoki telefon xato) — formaga qaytamiz:
    // xato o'sha yerda, tuzatiladigan maydon yonida ko'rinadi.
    return BlocListener<SellCubit, SellState>(
      listenWhen: (a, b) => a.action.id != b.action.id && b.action.status == ActionStatus.failure,
      listener: (context, _) => Navigator.maybePop(context),
      child: ActionFeedback<SellCubit, SellState>(
        select: (st) => st.action,
        onSuccess: (context, action) {
          final saleId = action.result! as int;
          // Sotuv saqlandi: natija ekraniga o'tamiz.
          Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => SoldScreen(saleId: saleId)));
          // Tab ichidagi formani tozalash (yangi sotuv uchun).
          WidgetsBinding.instance.addPostFrameCallback((_) => onSold?.call());
        },
        child: Scaffold(
          body: Column(
            children: [
              const ScreenHeader(title: 'Tekshirib tasdiqlang'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    ContentWidth(
                      maxWidth: ContentWidth.form,
                      child: _SaleSummary(
                        state: s,
                        car: car,
                        phone: phone,
                        passport: [
                          if (s.passportNumber.isNotEmpty) 'Pasport: ${formatDocNumber(s.passportNumber)}',
                          if (s.passportPinfl.isNotEmpty) 'JShShIR: ${s.passportPinfl}',
                          switch ((s.passportPhoto.isNotEmpty, s.passportPhotoBack.isNotEmpty)) {
                            (true, true) => 'Pasport rasmi: oldi va orqasi',
                            (true, false) => 'Pasport rasmi: faqat oldi',
                            (false, true) => 'Pasport rasmi: faqat orqasi',
                            _ => '',
                          },
                        ].where((l) => l.isNotEmpty).join('\n'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          bottomNavigationBar: BottomBar(
            child: BigButton(
              label: 'Sotuvni tasdiqlash',
              icon: Icons.check_rounded,
              busy: s.action.isBusy,
              busyLabel: 'Sotilmoqda',
              onPressed: cubit.confirm,
            ),
          ),
        ),
      ),
    );
  }
}

/// Tasdiqlash sahifasi — qisqa va tushunarli: kim, qaysi mashina, qancha; nasiya bo'lsa — qanday to'laydi.
/// To'lov jadvali yig'ilgan holda (bosilsa ochiladi).
class _SaleSummary extends StatelessWidget {
  const _SaleSummary({required this.state, required this.car, required this.phone, required this.passport});

  final SellState state;
  final Car? car;
  final String phone;
  final String passport;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = state;
    final plan = s.plan;
    final car = this.car;
    final carLine = [if (car?.year != null) '${car!.year}-yil', if ((car?.plate ?? '').isNotEmpty) car!.plate].join(' · ');

    Widget card({required Widget child, EdgeInsets padding = const EdgeInsets.all(16)}) => Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: child,
    );

    Widget person(IconData icon, String title, String subtitle) => Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(color: c.okBg, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, size: 21, color: c.accent),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              if (subtitle.isNotEmpty) Text(subtitle, style: TextStyle(fontSize: 13.5, color: c.muted)),
            ],
          ),
        ),
      ],
    );

    Widget tile(String label, String value) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 12, color: c.muted)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Kim va qaysi mashina.
        card(
          child: Column(
            children: [
              person(Icons.directions_car_rounded, car?.model ?? '—', carLine),
              Divider(height: 24, color: c.divider),
              person(Icons.person_outline_rounded, s.buyerName.trim(), [phone, passport].where((e) => e.isNotEmpty).join('\n')),
            ],
          ),
        ),
        const SizedBox(height: 12),
        // Qancha va qanday.
        card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Narxi', style: TextStyle(fontSize: 13, color: c.muted)),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: c.okBg, borderRadius: BorderRadius.circular(8)),
                    child: Text(
                      s.isPlan ? 'Nasiya · ${s.months} oy' : 'Naqd',
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: c.okInk),
                    ),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatMoney(s.price),
                  style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
              Text('Sotuv sanasi: ${formatDate(s.saleDate)}', style: TextStyle(fontSize: 13, color: c.muted)),
              if (s.isPlan) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    tile('Boshlang‘ich', formatMoney(s.downPayment)),
                    const SizedBox(width: 8),
                    tile('Qoldiq', formatMoney(plan.financed)),
                    const SizedBox(width: 8),
                    tile('Har oy', formatMoney(plan.monthly)),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  [
                    '1-to‘lov: ${formatDate(s.firstDue)}',
                    if (s.months > 1 && plan.lastMonthly != plan.monthly) 'oxirgi oy: ${formatMoney(plan.lastMonthly)}',
                  ].join(' · '),
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  s.months <= Sale.shortPlanMonths ? 'Mijozlar → Naqd bo‘limida ko‘rinadi' : 'Mijozlar → Nasiya bo‘limida ko‘rinadi',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accent),
                ),
              ] else
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('To‘liq to‘lanadi — qarz qolmaydi', style: TextStyle(fontSize: 13, color: c.muted)),
                ),
            ],
          ),
        ),
        // Jadval — kerak bo'lsa ochiladi.
        if (s.isPlan && s.schedule.isNotEmpty) ...[
          const SizedBox(height: 12),
          card(
            padding: EdgeInsets.zero,
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                shape: const Border(),
                collapsedShape: const Border(),
                title: Text('To‘lov jadvali (${s.schedule.length} oy)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                children: [
                  for (final p in s.schedule)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 44,
                            child: Text('${p.number}-oy', style: TextStyle(fontSize: 13, color: c.muted)),
                          ),
                          Expanded(child: Text(formatDate(p.dueDate), style: const TextStyle(fontSize: 13.5))),
                          Text(formatMoney(p.amount), style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'Ma’lumotlarni tekshirib, pastdagi tugma bilan tasdiqlang.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: c.muted),
        ),
      ],
    );
  }
}
