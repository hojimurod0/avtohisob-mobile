import 'package:equatable/equatable.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/profit_report.dart';
import '../../domain/usecases/get_profit_report.dart';

/// Bir davr hisobotining ekrandagi holati.
///
/// BL-01 qoidasi: raqamlar faqat server javobidan. Xato bo'lsa [report] null — eski (boshqa holatdagi) raqam
/// ko'rsatilmaydi. Internet yo'q bo'lsa — shu davrning oxirgi server javobi ([savedAt] — qachon olingani).
class ReportView extends Equatable {
  const ReportView({this.report, this.savedAt, this.loading = false, this.error});

  /// Hali so'ralmagan / birinchi javob kutilmoqda.
  static const pending = ReportView(loading: true);

  final ProfitReport? report;

  /// Internetsiz: telefondagi nusxa saqlangan vaqt. Serverdan yangi kelgan bo'lsa null.
  final DateTime? savedAt;

  /// So'rov ketmoqda (bor [report] — shu davrning oldingi server javobi, yangisi kelguncha).
  final bool loading;

  /// Xato matni (bunda [report] null).
  final String? error;

  bool get offline => savedAt != null;

  @override
  List<Object?> get props => [report, savedAt, loading, error];
}

const _unexpected = 'Hisobotni yuklab bo‘lmadi. Qayta urinib ko‘ring';

/// Davr hisobotlarini serverdan yuklaydi: bir davr uchun bir vaqtda bitta so'rov (yuklash davomida yana so'ralsa —
/// tugagach bir marta qayta), natija [onUpdate] orqali cubit holatiga yoziladi.
///
/// Bo'lim ekranda ko'rinmaguncha ([active] false) so'rov yuborilmaydi: ma'lumot o'zgarsa faqat belgilanadi
/// va bo'lim ochilganda yangilanadi (server daqiqasiga so'rovlar sonini tejaydi).
class ReportLoader {
  ReportLoader(this._get, this._onUpdate);

  final GetProfitReport _get;
  final void Function(ReportRange range, ReportView view) _onUpdate;

  final _views = <ReportRange, ReportView>{};
  final _busy = <ReportRange>{};
  final _again = <ReportRange>{};
  bool _closed = false;

  /// Bo'lim ko'rinib turibdi.
  bool active = false;

  /// Ko'rinmay turganda ma'lumot o'zgardi — ochilganda qayta so'raladi.
  bool dirty = false;

  ReportView viewOf(ReportRange range) => _views[range] ?? ReportView.pending;

  /// Hali so'ralmagan davrlarni so'raydi. [force] — bor javob (yoki xato) ham qayta so'raladi.
  Future<void> ensure(Iterable<ReportRange> ranges, {bool force = false}) async {
    if (!active) {
      if (force) dirty = true;
      return;
    }
    if (dirty) {
      dirty = false;
      force = true;
    }
    await Future.wait([
      for (final r in ranges.toSet())
        if (force || !_views.containsKey(r)) _load(r),
    ]);
  }

  /// Ma'lumot o'zgardi: ko'rinib turgan davrlar qayta so'raladi, qolganlari (boshqa davrlar) unutiladi.
  Future<void> invalidate(Iterable<ReportRange> visible) {
    final keep = visible.toSet();
    _views.removeWhere((r, _) => !keep.contains(r));
    return ensure(keep, force: true);
  }

  Future<void> _load(ReportRange range) async {
    if (_busy.contains(range)) {
      _again.add(range);
      return;
    }
    _busy.add(range);
    try {
      do {
        _again.remove(range);
        final old = _views[range];
        _set(range, ReportView(report: old?.report, savedAt: old?.savedAt, loading: true));
        ReportView next;
        try {
          final snap = await _get(range);
          next = ReportView(report: snap.report, savedAt: snap.savedAt);
        } on AppFailure catch (e) {
          next = ReportView(error: e.message.isEmpty ? _unexpected : e.message);
        } catch (_) {
          next = const ReportView(error: _unexpected);
        }
        if (_closed) return;
        _set(range, _again.contains(range) ? ReportView(report: next.report, savedAt: next.savedAt, loading: true) : next);
      } while (_again.contains(range) && !_closed);
    } finally {
      _busy.remove(range);
    }
  }

  void _set(ReportRange range, ReportView view) {
    if (_closed) return;
    _views[range] = view;
    _onUpdate(range, view);
  }

  void close() => _closed = true;
}
