part of 'sell_screen.dart';

class _Section extends StatelessWidget {
  const _Section(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
  );
}

/// Tanlangan mashina (katta kartochka: nomi, yili, davlat raqami) yoki "Ombordan tanlash" tugmasi.
class _CarTile extends StatelessWidget {
  const _CarTile({required this.car, required this.onTap, this.error});

  final Car? car;
  final VoidCallback onTap;

  /// Mashina tanlanmagan bo'lsa: qizil chegara va ostida xato matni.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final car = this.car;
    if (car == null) {
      final error = this.error;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: c.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: error != null ? c.bad : c.line, width: error != null ? 1.2 : 1),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline_rounded, color: error != null ? c.bad : c.accent, size: 22),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Ombordan mashina tanlash', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.icon, size: 22),
                  ],
                ),
              ),
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
              child: Text(
                error,
                style: TextStyle(fontSize: 13, color: c.bad, fontWeight: FontWeight.w500),
              ),
            ),
        ],
      );
    }

    Widget chip(IconData icon, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(10)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: c.okInk),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.okInk, letterSpacing: 0.3),
          ),
        ],
      ),
    );

    return AnimatedContainer(
      duration: Motion.of(context, Motion.medium),
      curve: Motion.curve,
      decoration: BoxDecoration(
        color: c.okBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.accent, width: 1.5),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(14)),
                      child: Icon(Icons.directions_car_rounded, size: 28, color: c.onAccent),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tanlangan mashina',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: c.okInk),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            car.model,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c.okInk, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (car.year != null) chip(Icons.calendar_today_rounded, '${car.year}-yil'),
                    if (car.plate.isNotEmpty) chip(Icons.pin_outlined, car.plate),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(Icons.swap_horiz_rounded, size: 18, color: c.accent),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Boshqa mashina tanlash',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.accent),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Ombordagi mashinalar ro'yxati (pastdan chiqadigan oyna).
class _CarPickerSheet extends StatelessWidget {
  const _CarPickerSheet({required this.cars, this.selectedId});

  final List<Car> cars;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        children: [
          const SizedBox(height: 10),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text('Ombordagi mashinalar', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            ),
          ),
          Expanded(
            child: cars.isEmpty
                ? const EmptyHint(icon: Icons.directions_car_outlined, title: 'Omborda mashina yo‘q')
                : ListView.separated(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    itemCount: cars.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final car = cars[i];
                      final selected = car.id == selectedId;
                      return Panel(
                        radius: 14,
                        color: selected ? c.okBg : null,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        onTap: () => Navigator.pop(context, car),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    car.model,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                                  ),
                                  Text(
                                    [if (car.year != null) '${car.year}-yil', if (car.plate.isNotEmpty) car.plate].join(' · '),
                                    style: TextStyle(fontSize: 13, color: c.muted),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                              color: selected ? c.accent : c.field,
                              size: 22,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Muddat ostidagi izoh: sotuv Mijozlarning qaysi bo'limida ko'rinadi.
/// 3 oygacha nasiya "naqd" hisoblanadi (Naqd bo'limi), undan uzoq — Nasiya bo'limi.
class _GroupHint extends StatelessWidget {
  const _GroupHint({required this.months});

  final int months;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final text = months < 1
        ? 'Muddat kiritilmasa — to‘liq to‘lov, Naqd bo‘limida ko‘rinadi.'
        : '$months oy — mijoz Nasiya bo‘limida ko‘rinadi (1 oy ham nasiya).';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(10)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, size: 17, color: c.muted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12.5, height: 1.35, color: c.muted)),
          ),
        ],
      ),
    );
  }
}

/// Nasiya hisobi: har oy qancha, necha oy, birinchi to'lov qachon.
class _PlanResult extends StatelessWidget {
  const _PlanResult({required this.monthly, required this.last, required this.remainder, required this.months, required this.firstDue});

  final int monthly;
  final int last;
  final int remainder;
  final int months;
  final DateTime firstDue;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final muted = TextStyle(fontSize: 13, color: c.heroMuted, height: 1.4);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Har oy to‘laydi', style: TextStyle(fontSize: 13, color: c.heroMuted)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatMoney(monthly),
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: c.onHero,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text('Qoldiq ${formatMoney(remainder)} · $months oyga · foizsiz', style: muted),
          Text('Birinchi to‘lov: ${formatDate(firstDue)}', style: muted),
          if (months > 1 && last != monthly) Text('Oxirgi oy: ${formatMoney(last)}', style: muted),
        ],
      ),
    );
  }
}

/// Sana: yorliq chapda, tanlangan sana o'ngda (bosilsa sana tanlanadi).
class DateTile extends StatefulWidget {
  const DateTile({super.key, required this.label, required this.date, required this.onTap, required this.onChanged});

  final String label;
  final DateTime date;

  /// Kalendar tugmasi.
  final VoidCallback onTap;

  /// Matn bilan kiritilgan (kk.oo.yyyy) to'g'ri sana.
  final ValueChanged<DateTime> onChanged;

  @override
  State<DateTile> createState() => _DateTileState();
}

class _DateTileState extends State<DateTile> {
  late final TextEditingController _text = TextEditingController(text: _fmt(widget.date));

  static String _fmt(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  void didUpdateWidget(covariant DateTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date && _fmt(widget.date) != _text.text) _text.text = _fmt(widget.date);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String v) {
    final m = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(v.trim());
    if (m == null) return;
    final d = DateTime(int.parse(m.group(3)!), int.parse(m.group(2)!), int.parse(m.group(1)!));
    if (d.day != int.parse(m.group(1)!) || d.month != int.parse(m.group(2)!)) return;
    if (d.isAfter(today())) return;
    widget.onChanged(d);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            widget.label,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: c.muted),
          ),
        ),
        SizedBox(
          width: 150,
          child: TextField(
            controller: _text,
            keyboardType: TextInputType.number,
            maxLength: 10,
            decoration: InputDecoration(
              isDense: true,
              counterText: '',
              hintText: 'kk.oo.yyyy',
              helperText: formatDate(widget.date),
              suffixIcon: IconButton(
                tooltip: 'Kalendar',
                icon: Icon(Icons.calendar_month_outlined, color: c.accent, size: 20),
                onPressed: widget.onTap,
              ),
            ),
            onChanged: _typed,
          ),
        ),
      ],
    );
  }
}

/// Sarlavhaga bosilganda ochiladigan bo'lim (ixtiyoriy pasport ma'lumotlari).
/// Ochilgandan keyin yopilmaydi — kiritilgan ma'lumot ko'zdan yo'qolmasin.
class _CollapsibleSection extends StatelessWidget {
  const _CollapsibleSection({
    required this.title,
    required this.initiallyExpanded,
    required this.onExpanded,
    required this.child,
  });

  final String title;
  final bool initiallyExpanded;
  final VoidCallback onExpanded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: initiallyExpanded ? null : onExpanded,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                Expanded(child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
                if (!initiallyExpanded) Icon(Icons.expand_more_rounded, color: c.icon, size: 22),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: Motion.of(context, Motion.medium),
          curve: Motion.curve,
          alignment: Alignment.topCenter,
          child: initiallyExpanded ? child : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// Sotish formasidagi bo'lim kartasi (saytdagidek): Mashina, To'lov, Xaridor.
class _FormCard extends StatelessWidget {
  const _FormCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
  );
}
