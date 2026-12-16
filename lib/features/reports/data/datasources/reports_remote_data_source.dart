import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/json_parsers.dart';
import '../../domain/entities/profit_report.dart';

abstract interface class ReportsRemoteDataSource {
  /// `GET /reports/profit?from=&to=` — server javobi (`data`) o'zgarishsiz (telefondagi nusxaga shu saqlanadi).
  /// Telefondagi umumiy GET nusxasi ishlatilmaydi: offline holatni repozitoriy o'zi belgilaydi.
  Future<Map<String, dynamic>> getProfitReport(ReportRange range);
}

class ReportsRemoteDataSourceImpl implements ReportsRemoteDataSource {
  const ReportsRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  /// So'rov parametrlari (chegarasi yo'q tomoni yuborilmaydi).
  static Map<String, dynamic> query(ReportRange range) => {
    if (range.from != null) 'from': apiDate(range.from!),
    if (range.to != null) 'to': apiDate(range.to!),
  };

  @override
  Future<Map<String, dynamic>> getProfitReport(ReportRange range) async =>
      ApiClient.extractMap(await _client.get(ApiEndpoints.reportsProfit, query: query(range), cache: false));
}
