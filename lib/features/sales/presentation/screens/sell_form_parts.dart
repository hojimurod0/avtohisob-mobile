part of 'sell_screen.dart';

// Sotish formasining umumiy bo'laklari: sarlavha, karta, yig'iladigan bo'lim, sana, nasiya natijasi.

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
  const DateTile({super.key, required this.label, required this.date, required this.onTap, required this.onChanged, this.first});

  final String label;
  final DateTime date;

  /// Eng erta ruxsat etilgan sana (kalendar bilan bir xil). Null: 2015-yil 1-yanvar.
  final DateTime? first;

  /// Kalendar tugmasi.
  final VoidCallback onTap;

  /// Matn bilan kiritilgan (kk.oo.yyyy) to'g'ri sana.
  final ValueChanged<DateTime> onChanged;

  @override
  State<DateTile> createState() => _DateTileState();
}

class _DateTileState extends State<DateTile> {
  late final TextEditingController _text = TextEditingController(text: _fmt(widget.date));

  /// To'liq yozilgan, lekin qabul qilinmagan sana sababi. Jimgina eski sanaga qaytmaslik uchun ko'rsatiladi.
  String? _error;

  static String _fmt(DateTime d) => '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  void didUpdateWidget(covariant DateTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.date != widget.date && _fmt(widget.date) != _text.text) {
      _text.text = _fmt(widget.date);
      _error = null;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _typed(String v) {
    final error = dateTileError(v, first: widget.first);
    if (error != _error) setState(() => _error = error);
    if (error != null) return;
    final d = parseTypedDate(v);
    if (d != null) widget.onChanged(d);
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
          width: 172,
          child: TextField(
            controller: _text,
            keyboardType: TextInputType.number,
            maxLength: 10,
            decoration: InputDecoration(
              isDense: true,
              counterText: '',
              hintText: 'kk.oo.yyyy',
              helperText: formatDate(widget.date),
              errorText: _error,
              errorMaxLines: 2,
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

/// `kk.oo.yyyy` ko'rinishidagi to'liq va mavjud sana. Aks holda null (masalan, 31.02.2026).
DateTime? parseTypedDate(String v) {
  final m = RegExp(r'^(\d{2})\.(\d{2})\.(\d{4})$').firstMatch(v.trim());
  if (m == null) return null;
  final day = int.parse(m.group(1)!), month = int.parse(m.group(2)!), year = int.parse(m.group(3)!);
  final d = DateTime(year, month, day);
  if (d.day != day || d.month != month || d.year != year) return null;
  return d;
}

/// Sotuv sanasi maydonidagi xato matni. Yozish tugamagan bo'lsa (10 belgidan kam) — null, xato ko'rsatilmaydi.
String? dateTileError(String v, {DateTime? first}) {
  final text = v.trim();
  if (text.length < 10) return null;
  if (!RegExp(r'^\d{2}\.\d{2}\.\d{4}$').hasMatch(text)) return 'kk.oo.yyyy ko‘rinishida yozing';
  final d = parseTypedDate(text);
  if (d == null) return 'Bunday sana yo‘q';
  if (d.isAfter(today())) return 'Kelgusi sana bo‘lmaydi';
  if (d.isBefore(first ?? DateTime(2015))) return 'Sana juda eski';
  return null;
}

/// Sarlavhaga bosilganda ochiladigan bo'lim (ixtiyoriy pasport ma'lumotlari).
/// Ochilgandan keyin yopilmaydi — kiritilgan ma'lumot ko'zdan yo'qolmasin.
class _CollapsibleSection extends StatelessWidget {
  const _CollapsibleSection({required this.title, required this.initiallyExpanded, required this.onExpanded, required this.child});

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
                Expanded(
                  child: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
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
