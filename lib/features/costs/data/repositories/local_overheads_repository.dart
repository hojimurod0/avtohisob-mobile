import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/overhead.dart';
import '../../domain/repositories/costs_repositories.dart';

/// Umumiy xarajatlar (ijara, oylik, reklama...) — SharedPreferences da, har bir avtosalon hisobi uchun alohida.
///
/// DIQQAT: serverda bunday bo'lim hozircha yo'q, shuning uchun yozuvlar faqat SHU TELEFONDA saqlanadi
/// (boshqa telefon yoki saytda ko'rinmaydi). Server qo'llab-quvvatlagach, shu interfeysni API orqali amalga
/// oshiruvchi klass yoziladi va `core/di/injection.dart` da almashtiriladi.
class LocalOverheadsRepository implements OverheadsRepository {
  LocalOverheadsRepository({required Future<String> Function() owner}) : _owner = owner;

  /// Joriy hisob kaliti (avtosalon yoki foydalanuvchi ID si); bo'sh — oxirgi ma'lum hisob.
  final Future<String> Function() _owner;

  static const _prefix = 'avtosavdo.overheads.';
  static const _lastOwnerKey = 'avtosavdo.overheads.lastOwner';

  final _controller = StreamController<void>.broadcast();
  final _random = Random();

  /// Yozuvlar ketma-ket: bir vaqtda ikki amal bir-birining natijasini yozib yubormasin.
  Future<void> _writes = Future.value();

  @override
  Stream<void> get changes => _controller.stream;

  Future<String> _key(SharedPreferences prefs) async {
    var owner = '';
    try {
      owner = (await _owner()).trim();
    } catch (_) {}
    if (owner.isNotEmpty) {
      await prefs.setString(_lastOwnerKey, owner);
    } else {
      owner = prefs.getString(_lastOwnerKey) ?? 'default';
    }
    return '$_prefix$owner';
  }

  Future<List<Overhead>> _read(SharedPreferences prefs, String key) async {
    try {
      final raw = prefs.getString(key);
      if (raw == null) return [];
      return (jsonDecode(raw) as List)
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (j) => Overhead(
              id: strFrom(j['id']),
              date: dateFrom(j['date']),
              category: strFrom(j['category']),
              note: strFrom(j['note']),
              amount: intFrom(j['amount']),
            ),
          )
          .where((o) => o.id.isNotEmpty && o.amount > 0)
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _write(SharedPreferences prefs, String key, List<Overhead> list) async {
    list.sort((a, b) => b.date.compareTo(a.date));
    await prefs.setString(
      key,
      jsonEncode([
        for (final o in list) {'id': o.id, 'date': apiDate(o.date), 'category': o.category, 'note': o.note, 'amount': o.amount},
      ]),
    );
    _controller.add(null);
  }

  Future<void> _update(List<Overhead> Function(List<Overhead> list) change) {
    final done = _writes.then((_) async {
      final prefs = await SharedPreferences.getInstance();
      final key = await _key(prefs);
      await _write(prefs, key, change(await _read(prefs, key)));
    });
    _writes = done.catchError((_) {});
    return done;
  }

  @override
  Future<List<Overhead>> getOverheads() async {
    await _writes;
    final prefs = await SharedPreferences.getInstance();
    return (await _read(prefs, await _key(prefs)))..sort((a, b) => b.date.compareTo(a.date));
  }

  @override
  Future<void> addOverhead(Overhead overhead) => _update((list) {
    final id = 'o${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_random.nextInt(1 << 20).toRadixString(36)}';
    return [
      Overhead(id: id, date: overhead.date, category: overhead.category, note: overhead.note, amount: overhead.amount),
      ...list,
    ];
  });

  @override
  Future<void> deleteOverhead(String id) => _update((list) => list.where((o) => o.id != id).toList());
}
