import '../entities/profit_report.dart';

/// Davr foydasi va kassa hisoboti (`GET /reports/profit`, faqat egasi).
abstract interface class ProfitReportRepository {
  /// Serverdan. Internet yo'q bo'lsa — shu davrning oxirgi server javobi telefondagi nusxadan
  /// ([ProfitReportSnapshot.savedAt] bilan); nusxa yo'q yoki boshqa xato bo'lsa — `AppFailure`.
  Future<ProfitReportSnapshot> get(ReportRange range);
}
