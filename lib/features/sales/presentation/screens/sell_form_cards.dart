part of 'sell_screen.dart';

/// "To'lov turi" kartasi: naqd yoki nasiya, narx, boshlang'ich to'lov, muddat va sotuv sanasi.
class _PaymentCard extends StatelessWidget {
  const _PaymentCard({
    required this.car,
    required this.price,
    required this.down,
    required this.months,
    required this.priceError,
    required this.downError,
    required this.monthsError,
    required this.onPickDate,
  });

  final Car? car;
  final TextEditingController price;
  final TextEditingController down;
  final TextEditingController months;
  final String? priceError;
  final String? downError;
  final String? monthsError;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SellCubit>();
    final s = context.watch<SellCubit>().state;
    final plan = s.plan;
    return _FormCard(
      children: [
        // Naqd yoki nasiya. Nasiya: boshlang'ich to'lov va qolgani oylarga teng bo'linadi
        // (masalan, 3 oyga yoki "yarmi hozir, qolgani 2 oyda").
        const _Section('To‘lov turi'),
        Row(
          children: [
            Expanded(
              child: ChoiceButton(label: 'Naqd', height: 44, selected: !s.isPlan, onTap: () => cubit.typeChanged(SaleType.cash)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: ChoiceButton(label: 'Nasiya', height: 44, selected: s.isPlan, onTap: () => cubit.typeChanged(SaleType.plan)),
            ),
          ],
        ),
        const SizedBox(height: 14),
        LabeledField(
          label: 'Narxi',
          required: true,
          controller: price,
          money: true,
          hint: '0',
          errorText: priceError,
          onChanged: (v) => cubit.priceChanged(parseMoney(v)),
        ),
        // "Shu narxda foyda" — v3: egasi va xodim (individual mashina foydasi).
        if (car?.id != null && s.price > 0) SaleProfitHint(car: car!, price: s.price),
        AnimatedSize(
          duration: Motion.of(context, Motion.medium),
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: !s.isPlan
              ? const SizedBox(width: double.infinity)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 3,
                          child: LabeledField(
                            label: 'Boshlang‘ich to‘lov',
                            controller: down,
                            money: true,
                            hint: '0',
                            errorText: downError,
                            onChanged: (v) => cubit.downPaymentChanged(parseMoney(v)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 2,
                          child: LabeledField(
                            label: 'Muddat (oy)',
                            required: true,
                            controller: months,
                            number: true,
                            maxLength: 3,
                            hint: 'Masalan: 6',
                            errorText: monthsError,
                            onChanged: (v) => cubit.monthsChanged(int.tryParse(v) ?? 0),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Tez tanlash: ko'p ishlatiladigan muddatlar.
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final m in const [2, 3, 6, 12])
                          ChoiceChip(
                            label: Text('$m oy'),
                            selected: s.months == m,
                            showCheckmark: false,
                            onSelected: (_) {
                              months.text = '$m';
                              cubit.monthsChanged(m);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _GroupHint(months: s.months),
                    if (s.months > 0 && s.price > 0 && s.downPayment < s.price) ...[
                      const SizedBox(height: 12),
                      _PlanResult(
                        monthly: plan.monthly,
                        last: plan.lastMonthly,
                        remainder: plan.financed,
                        months: s.months,
                        firstDue: s.firstDue,
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: 10),
        DateTile(label: 'Sotuv sanasi', date: s.saleDate, onTap: onPickDate, onChanged: cubit.saleDateChanged),
      ],
    );
  }
}

/// "Xaridor" kartasi: ism, telefon va yig'iladigan pasport bo'limi.
class _BuyerCard extends StatelessWidget {
  const _BuyerCard({
    required this.name,
    required this.phone,
    required this.docNumber,
    required this.pinfl,
    required this.nameError,
    required this.phoneError,
    required this.fieldError,
    required this.passportOpen,
    required this.onPassportOpened,
    required this.onCapturePassport,
  });

  final TextEditingController name;
  final TextEditingController phone;
  final TextEditingController docNumber;
  final TextEditingController pinfl;
  final String? nameError;
  final String? phoneError;

  /// Maydon ostidagi xato faqat "Davom etish" bosilgandan keyin ko'rinadi.
  final String? Function(String?) fieldError;
  final bool passportOpen;
  final VoidCallback onPassportOpened;
  final void Function(bool back) onCapturePassport;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SellCubit>();
    final s = context.watch<SellCubit>().state;
    return _FormCard(
      children: [
        const _Section('Xaridor'),
        LabeledField(
          label: 'Xaridor ismi',
          required: true,
          controller: name,
          capitalize: true,
          hint: 'Masalan: Azizbek',
          maxLength: 60,
          errorText: nameError,
          onChanged: cubit.buyerNameChanged,
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: 'Telefon raqami',
          required: true,
          controller: phone,
          phone: true,
          phoneKeepPrefix: true,
          hint: '+998 90 123 45 67',
          errorText: phoneError,
          onChanged: cubit.buyerPhoneChanged,
        ),
        const SizedBox(height: 20),
        // Pasport: (telefonda) oldi/orqa rasmi, ostida ID.
        _CollapsibleSection(
          title: 'Pasport (ixtiyoriy)',
          initiallyExpanded: passportOpen,
          onExpanded: onPassportOpened,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!kIsWeb) ...[
                PassportSidesRow(
                  front: s.passportPhoto,
                  back: s.passportPhotoBack,
                  onCapture: onCapturePassport,
                  onRemove: (back) => cubit.removePassport(back: back),
                ),
                const SizedBox(height: 8),
              ],
              PassportIdFields(
                number: docNumber,
                pinfl: pinfl,
                numberError: fieldError(validateDocNumber(s.passportNumber)),
                pinflError: fieldError(validatePinfl(s.passportPinfl)),
                onNumberChanged: cubit.passportNumberChanged,
                onPinflChanged: cubit.passportPinflChanged,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
