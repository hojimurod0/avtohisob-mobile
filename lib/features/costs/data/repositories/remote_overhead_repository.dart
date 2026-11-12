import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_exceptions.dart';
import '../../../../core/network/api_guard.dart';
import '../../domain/entities/overhead.dart';
import '../../domain/repositories/costs_repositories.dart';
import '../models/overhead_dto.dart';

/// Umumiy xarajatlar — backend API orqali (`/overheads`): sayt va ilovada bir xil ro'yxat.
class RemoteOverheadRepository implements OverheadRepository {
  RemoteOverheadRepository(this._client);

  final ApiClient _client;
  List<Overhead>? _cache;

  @override
  Future<List<Overhead>> list({bool refresh = false}) async {
    final cached = _cache;
    if (!refresh && cached != null) return cached;
    try {
      return await guardApi(() async {
        final items = ApiClient.extractList(await _client.get(ApiEndpoints.overheads)).map(OverheadDto.fromJson).toList()
          ..sort((a, b) => b.date.compareTo(a.date));
        return _cache = List.unmodifiable(items);
      });
    } catch (_) {
      // Internet yo'q — oxirgi yuklangan ro'yxat (bo'lsa).
      if (cached != null) return cached;
      rethrow;
    }
  }

  @override
  Future<void> add({required DateTime date, required String category, required String note, required int amount}) => guardApi(() async {
    await _client.post(ApiEndpoints.overheads, body: OverheadDto.request(date: date, category: category, note: note, amount: amount));
    _cache = null;
  });

  @override
  Future<void> delete(String id) => guardApi(() async {
    try {
      await _client.delete(ApiEndpoints.overhead(id));
    } on NotFoundException catch (_) {
      // Serverda allaqachon yo'q — o'chirilgan hisoblanadi.
    }
    _cache = null;
  });
}
