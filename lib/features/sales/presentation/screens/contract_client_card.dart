part of 'contract_screen.dart';

/// Mijoz: batafsil ma'lumotlar — ism, telefon, holat, mashina ma'lumotlari, shartnoma shartlari.
class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.sale, required this.summary, required this.car});

  final Sale sale;
  final SaleSummary summary;
  final Car? car;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final carModel = car?.model ?? 'Mashina';
    final plate = car?.plate ?? '';
    // Yili, rangi, probegi: "2020-yil · Oq · 85 000 km" (borlari).
    final carDetails = [car?.details ?? '', car?.color ?? '', car?.mileageText ?? ''].where((s) => s.isNotEmpty).join(' · ');

    // M-1: bekor qilingan sotuvda qarz va kechikish yo'q.
    final (String statusText, Color statusBg, Color statusInk) = sale.isCancelled
        ? ('Bekor qilingan', c.badBg, c.bad)
        : summary.isClosed
        ? ('To‘liq yopilgan', c.okBg, c.okInk)
        : summary.isOverdue
        ? ('Kechikkan', c.badBg, c.bad)
        : ('To‘lab bormoqda', c.track, c.ink);

    return Panel(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Mijoz ismi, telefon va qo'ng'iroq/sms tugmalari
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: c.okBg, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Text(
                  sale.buyerName.trim().isEmpty ? '?' : sale.buyerName.trim()[0].toUpperCase(),
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c.accent),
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
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sale.buyerPhone.isEmpty ? 'Telefon kiritilmagan' : formatPhoneNumber(sale.buyerPhone),
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Holat va shartnoma sanasi
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: statusBg, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  statusText,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: statusInk),
                ),
              ),
            ],
          ),
          if (sale.buyerPhone.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => callPhone(context, sale.buyerPhone),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.accent,
                      foregroundColor: c.onAccent,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.phone_rounded, size: 18),
                    label: const Text('Qo‘ng‘iroq', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _sendReminder(context, sale, summary, carModel),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: c.accent,
                      side: BorderSide(color: c.accent, width: 1.5),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.sms_rounded, size: 18),
                    label: const Text('Eslatma', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Divider(height: 1, color: c.divider),
          const SizedBox(height: 12),

          // Yangi egasi (xaridor) pasporti: raqam va JShShIR (bosilsa tahrirlanadi); telefonda — oldi va orqasi rasmi
          // (bosilsa kattalashadi), yo'q tomonni shu yerda olish, borini almashtirish mumkin.
          Text(
            'Pasport — yangi egasi',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
          ),
          const SizedBox(height: 8),
          _PassportIds(sale: sale),
          if (!kIsWeb) ...[
            const SizedBox(height: 8),
            const PassportUploadProgress<ContractCubit>(),
            PassportSidesRow(
              front: sale.passportPhoto,
              back: sale.passportPhotoBack,
              onCapture: (back) async {
                final cubit = context.read<ContractCubit>();
                if (cubit.state.isBusy) return;
                final source = await askPhotoSource(context);
                if (source != null) await cubit.attachPassport(source, back: back);
              },
            ),
          ],
          // Eski egasi — mashina kimdan olingan (mashina kartasidagi ma'lumot).
          if (car case final owner? when owner.sellerName.isNotEmpty || owner.sellerPhone.isNotEmpty || owner.hasSellerPassport) ...[
            const SizedBox(height: 12),
            Text(
              'Eski egasi — kimdan olingan',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted),
            ),
            const SizedBox(height: 8),
            SellerPassportCard(car: owner),
          ],

          const SizedBox(height: 12),

          // 2. Mashina ma'lumotlari
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                Icon(Icons.directions_car_rounded, size: 22, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plate.isEmpty ? carModel : '$carModel · $plate',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      if (carDetails.isNotEmpty)
                        Text(
                          carDetails,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: c.muted),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. Shartnoma shartlari
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line),
            ),
            child: Column(
              children: [
                _DetailRow(label: 'Shartnoma turi', value: sale.isPlan ? 'Nasiya (${sale.months} oy)' : 'Naqd sotuv'),
                const SizedBox(height: 8),
                _DetailRow(label: 'Sotilgan sana', value: formatDate(sale.saleDate)),
                if (sale.isPlan) ...[
                  const SizedBox(height: 8),
                  _DetailRow(label: 'Boshlang‘ich to‘lov', value: formatSom(sale.downPayment)),
                  const SizedBox(height: 8),
                  _DetailRow(
                    label: 'Oylik to‘lov',
                    value: sale.hasCustomSchedule ? 'Qo‘lda kiritilgan reja (jadvalda)' : '${formatSom(sale.monthlyPayment)} / oy',
                    highlight: true,
                  ),
                  const SizedBox(height: 8),
                  _DetailRow(label: 'Birinchi to‘lov kuni', value: formatDate(sale.firstDue)),
                  if (sale.ratePercent > 0) ...[
                    const SizedBox(height: 8),
                    _DetailRow(label: 'Ustama foiz', value: formatPercent(sale.ratePercent)),
                  ],
                ],
              ],
            ),
          ),

          // 5. Izoh agar bo'lsa
          if (sale.note.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: c.track.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(10)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.notes_rounded, size: 16, color: c.muted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(sale.note, style: TextStyle(fontSize: 12, color: c.muted)),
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
