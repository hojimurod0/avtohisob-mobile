part of 'car_detail_screen.dart';

/// Tepadagi qora karta: nomi, holati, davlat raqami, yili va narxi.
class _Hero extends StatelessWidget {
  const _Hero({required this.car});

  final Car car;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                child: Icon(Icons.directions_car_rounded, size: 26, color: c.onHero),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      car.model,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.onHero, height: 1.2),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: car.inStock ? c.heroUp : Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        car.inStock ? 'Omborda' : 'Sotilgan',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: car.inStock ? c.hero : c.onHero),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (car.plate.isNotEmpty) PlateBadge(plate: car.plate),
              if (car.year != null)
                Text(
                  '${car.year}-yil',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.heroMuted),
                ),
              if (car.color.isNotEmpty)
                Text(
                  'Rangi: ${car.color}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.heroMuted),
                ),
              if (car.mileage != null)
                Text(
                  'Probegi: ${car.mileageText}',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.heroMuted),
                ),
            ],
          ),
          if (car.price > 0) ...[
            const SizedBox(height: 14),
            Text('Narxi', style: TextStyle(fontSize: 12.5, color: c.heroMuted)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatMoney(car.price),
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: c.onHero,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Kichik ma'lumot plitkasi: belgi, yorliq va qiymat.
class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.label, required this.value, this.warn = false});

  final IconData icon;
  final String label;
  final String value;

  /// Uzoq turib qolgan mashina — qiymat ogohlantirish rangida.
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: warn ? c.warnInk : c.accent),
          const SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12.5, color: c.muted)),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: warn ? c.warnInk : c.ink),
          ),
        ],
      ),
    );
  }
}

/// Sotuvchi yoki xaridor: ismi, telefoni va bir bosishda qo'ng'iroq.
class _Person extends StatelessWidget {
  const _Person({required this.title, required this.name, required this.phone, this.passport = ''});

  final String title;
  final String name;
  final String phone;

  /// Hujjat qatorlari (pasport raqami, JShShIR); bo'sh — ko'rsatilmaydi.
  final String passport;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: c.accentBg, borderRadius: BorderRadius.circular(12)),
            child: Icon(Icons.person_outline_rounded, size: 22, color: c.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12.5, color: c.muted)),
                const SizedBox(height: 2),
                Text(
                  name.isEmpty ? '—' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: c.ink),
                ),
                if (phone.isNotEmpty) Text(formatPhoneNumber(phone), style: TextStyle(fontSize: 13.5, color: c.muted)),
                if (passport.isNotEmpty) Text(passport, style: TextStyle(fontSize: 13.5, color: c.muted)),
              ],
            ),
          ),
          if (phone.isNotEmpty)
            IconButton(
              tooltip: 'Qo‘ng‘iroq',
              onPressed: () => callPhone(context, phone),
              style: IconButton.styleFrom(backgroundColor: c.accentBg, foregroundColor: c.accent),
              icon: const Icon(Icons.phone_rounded, size: 20),
            ),
        ],
      ),
    );
  }
}

/// "Kim olgan va kim sotgan" (v3): omborga qo'shgan foydalanuvchi va sana; sotgan foydalanuvchi, sana, narx, xaridor,
/// naqd/nasiya va holat. Ismlar serverda auth'dagi foydalanuvchidan yoziladi; eski yozuvlarda "—".
class _WhoBlock extends StatelessWidget {
  const _WhoBlock({required this.car, this.sale, this.closed = false});

  final Car car;
  final Sale? sale;

  /// Sotuv to'liq to'langan (yopilgan).
  final bool closed;

  static String _name(String v) => v.trim().isEmpty ? '—' : v.trim();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = sale;
    final soldBy = car.soldByName.isNotEmpty ? car.soldByName : (s?.createdByName ?? '');
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Kim olgan va kim sotgan', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: c.muted)),
          const SizedBox(height: 8),
          _WhoRow(
            icon: Icons.login_rounded,
            label: 'Mashinani olgan',
            value: _name(car.createdByName),
            detail: formatDate(car.createdAt),
          ),
          if (s != null) ...[
            Divider(height: 16, color: c.divider),
            _WhoRow(
              icon: Icons.sell_outlined,
              label: 'Mashinani sotgan',
              value: _name(soldBy),
              detail: [
                formatDate(s.saleDate),
                formatMoney(s.price),
                if (s.buyerName.trim().isNotEmpty) 'xaridor: ${s.buyerName.trim()}',
                s.isPlan ? 'nasiya' : 'naqd',
                closed ? 'yopilgan' : 'faol',
              ].join(' · '),
            ),
          ],
        ],
      ),
    );
  }
}

class _WhoRow extends StatelessWidget {
  const _WhoRow({required this.icon, required this.label, required this.value, required this.detail});

  final IconData icon;
  final String label;
  final String value;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: c.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12.5, color: c.muted)),
              Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              Text(detail, style: TextStyle(fontSize: 12.5, color: c.muted)),
            ],
          ),
        ),
      ],
    );
  }
}

