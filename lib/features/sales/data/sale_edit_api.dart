import '../../../core/events/data_changes.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_guard.dart';

/// `PATCH /sales/:id` — shartnomani tuzatish (faqat egasi). To'lovlar saqlanadi, jadval serverda qayta hisoblanadi.
/// Saqlangach faqat shu shartnoma qayta o'qiladi.
class SaleEditApi {
  const SaleEditApi(this._client, this._changes);

  final ApiClient _client;
  final DataChanges _changes;

  Future<void> update(int saleId, Map<String, Object?> patch) => guardApi(() async {
    await _client.patch(ApiEndpoints.sale(saleId), body: patch);
    _changes.notify(DataChange.sale(saleId));
  });
}
