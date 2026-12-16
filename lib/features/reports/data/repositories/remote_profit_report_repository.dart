import 'dart:async';

import '../../../../core/error/app_failure.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_guard.dart';
import '../../../../core/network/offline_cache.dart';
import '../../domain/entities/profit_report.dart';
import '../../domain/repositories/profit_report_repository.dart';
import '../datasources/reports_remote_data_source.dart';
import '../models/profit_report_dto.dart';

/// Davr hisoboti serverdan. Internet yo'q bo'lsa — shu davrning OXIRGI SERVER JAVOBI (telefondagi nusxa, sanasi bilan);
/// ilova raqamlarni o'zi qayta hisoblamaydi. Server xatosida (5xx, 403, 429...) eski nusxa ko'rsatilmaydi — xato.
class RemoteProfitReportRepository implements ProfitReportRepository {
  RemoteProfitReportRepository(
    this._remote, {
    Future<void> Function(String key, Object? data)? save,
    Future<Object?> Function(String key)? load,
  }) : _save = save ?? OfflineCache.saveRaw,
       _load = load ?? OfflineCache.loadRaw;

  final ReportsRemoteDataSource _remote;
  final Future<void> Function(String key, Object? data) _save;
  final Future<Object?> Function(String key) _load;

  /// Telefondagi nusxa kaliti (davr bo'yicha). Tizimdan chiqishda [OfflineCache.clear] o'chiradi.
  static String cacheKey(ReportRange range) {
    final q = ReportsRemoteDataSourceImpl.query(range);
    return 'reports/profit|${q['from'] ?? ''}|${q['to'] ?? ''}';
  }

  @override
  Future<ProfitReportSnapshot> get(ReportRange range) async {
    final key = cacheKey(range);
    var offline = false;
    try {
      return await guardApi(() async {
        final Map<String, dynamic> json;
        try {
          json = await _remote.getProfitReport(range);
        } on NetworkException {
          offline = true;
          rethrow;
        }
        final report = ProfitReportDto.fromJson(json).toEntity();
        unawaited(_save(key, {'saved_at': DateTime.now().toIso8601String(), 'report': json}));
        return ProfitReportSnapshot(report);
      });
    } on AppFailure {
      if (!offline) rethrow;
      final cached = await _cached(key);
      if (cached == null) rethrow;
      return cached;
    }
  }

  Future<ProfitReportSnapshot?> _cached(String key) async {
    try {
      final raw = await _load(key);
      if (raw is! Map) return null;
      final report = raw['report'];
      final at = DateTime.tryParse('${raw['saved_at']}');
      if (report is! Map || at == null) return null;
      return ProfitReportSnapshot(ProfitReportDto.fromJson(Map<String, dynamic>.from(report)).toEntity(), savedAt: at);
    } catch (_) {
      return null;
    }
  }
}
