import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/dates.dart';
import '../utils/format.dart';
import './kit.dart';

/// Ixcham sana tanlash: pastdan chiqadigan oyna, kun / oy / yil g'ildiraklari va "Bugun", "Kecha" tugmalari.
/// Kalendar oynasidan kam joy oladi va bir qo'l bilan tanlash qulay. Bekor qilinsa — null.
Future<DateTime?> pickDate(
  BuildContext context, {
  required DateTime initial,
  required DateTime first,
  required DateTime last,
  String title = 'Sanani tanlang',
}) {
  final min = dateOnly(first);
  final max = dateOnly(last);
  var start = dateOnly(initial);
  if (start.isBefore(min)) start = min;
  if (start.isAfter(max)) start = max;
  return showModalBottomSheet<DateTime>(
    context: context,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 480),
    builder: (_) => _DateSheet(title: title, initial: start, first: min, last: max),
  );
}

class _DateSheet extends StatefulWidget {
  const _DateSheet({required this.title, required this.initial, required this.first, required this.last});

  final String title;
  final DateTime initial;
  final DateTime first;
  final DateTime last;

  @override
  State<_DateSheet> createState() => _DateSheetState();
}

class _DateSheetState extends State<_DateSheet> {
  late DateTime _date = widget.initial;

  /// Tez tanlash tugmalari g'ildirakni ham shu sanaga aylantiradi (key almashadi).
  int _wheelKey = 0;

  bool _allowed(DateTime d) => !d.isBefore(widget.first) && !d.isAfter(widget.last);

  void _jump(DateTime d) => setState(() {
    _date = d;
    _wheelKey++;
  });

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = today();
    final yesterday = now.subtract(const Duration(days: 1));

    Widget quick(String label, DateTime d) {
      final selected = _date == d;
      return ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: _allowed(d) ? (_) => _jump(d) : null,
        showCheckmark: false,
        labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: selected ? c.onAccent : c.ink),
        selectedColor: c.accent,
        backgroundColor: c.card,
        side: BorderSide(color: selected ? c.accent : c.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.ink),
                ),
              ),
              Text(
                formatDate(_date),
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.accent),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [quick('Bugun', now), quick('Kecha', yesterday)]),
          const SizedBox(height: 8),
          SizedBox(
            height: 168,
            child: CupertinoTheme(
              data: CupertinoThemeData(
                brightness: Theme.of(context).brightness,
                textTheme: CupertinoTextThemeData(
                  dateTimePickerTextStyle: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: c.ink),
                ),
              ),
              child: CupertinoDatePicker(
                key: ValueKey(_wheelKey),
                mode: CupertinoDatePickerMode.date,
                dateOrder: DatePickerDateOrder.dmy,
                initialDateTime: _date,
                minimumDate: widget.first,
                maximumDate: widget.last,
                minimumYear: widget.first.year,
                maximumYear: widget.last.year,
                itemExtent: 38,
                onDateTimeChanged: (d) => setState(() => _date = dateOnly(d)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          BigButton(label: 'Tanlash', icon: Icons.check_rounded, onPressed: () => Navigator.pop(context, _date)),
        ],
      ),
    );
  }
}
