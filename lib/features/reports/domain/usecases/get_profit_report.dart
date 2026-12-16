import '../entities/profit_report.dart';
import '../repositories/profit_report_repository.dart';

/// Davr bo'yicha foyda, sof foyda va kassa — serverdan (BL-01: ilova o'zi hisoblamaydi).
class GetProfitReport {
  const GetProfitReport(this._repository);

  final ProfitReportRepository _repository;

  Future<ProfitReportSnapshot> call(ReportRange range) => _repository.get(range);
}
