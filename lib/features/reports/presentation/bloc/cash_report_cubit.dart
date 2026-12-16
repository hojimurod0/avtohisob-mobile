import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/utils/dates.dart';
import '../../domain/entities/profit_report.dart';
import '../../domain/usecases/get_profit_report.dart';
import 'report_loader.dart';

class CashReportState extends Equatable {
  const CashReportState({required this.day, this.reports = const {}});

  /// "Bugun" (so'rov qilingan kun).
  final DateTime day;
  final Map<ReportRange, ReportView> reports;

  /// Butun davr: jami tushum, shu oy va oyma-oy (`by_month`).
  ReportView get all => reports[const ReportRange.all()] ?? ReportView.pending;

  /// Bugungi tushum.
  ReportView get today => reports[ReportRange.day(day)] ?? ReportView.pending;

  @override
  List<Object?> get props => [day, reports];
}

/// "Hisobot" bo'limi: kassa tushumi serverdan (`GET /reports/profit`, BL-01) — butun davr va bugun.
/// "Ko'chadagi pul" va "Kechikkan" (qarz) bu yerda emas — ular [SalesBloc] dan.
class CashReportCubit extends Cubit<CashReportState> {
  CashReportCubit({required GetProfitReport getReport, DateTime Function()? clock})
    : _clock = clock ?? today,
      super(CashReportState(day: (clock ?? today)())) {
    _loader = ReportLoader(getReport, (range, view) {
      if (!isClosed) emit(CashReportState(day: state.day, reports: {...state.reports, range: view}));
    });
  }

  final DateTime Function() _clock;
  late final ReportLoader _loader;

  List<ReportRange> get _visible => [const ReportRange.all(), ReportRange.day(state.day)];

  /// Bo'lim ko'rindi / yashirindi. Ko'rinmaguncha hisobot so'ralmaydi.
  Future<void> setActive(bool value) async {
    _loader.active = value;
    if (value) {
      if (_rollDay()) return _loader.invalidate(_visible);
      await _loader.ensure(_visible);
    }
  }

  Future<void> retry() => _loader.ensure(_visible, force: true);

  /// Sotuv yoki to'lov o'zgardi, pastga tortib yangilash yoki kun almashdi: hisobot qayta so'raladi.
  Future<void> reload() {
    _rollDay();
    final visible = _visible.toSet();
    if (!isClosed) {
      emit(
        CashReportState(
          day: state.day,
          reports: {
            for (final e in state.reports.entries)
              if (visible.contains(e.key)) e.key: e.value,
          },
        ),
      );
    }
    return _loader.invalidate(visible);
  }

  /// Yarim tundan keyin "bugun" yangi kun.
  bool _rollDay() {
    final now = dateOnly(_clock());
    if (now == state.day || isClosed) return false;
    emit(CashReportState(day: now, reports: state.reports));
    return true;
  }

  @override
  Future<void> close() {
    _loader.close();
    return super.close();
  }
}
