import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/sale_dto.dart';

abstract interface class SalesRemoteDataSource {
  /// Hamma shartnomalar (bekor qilinganlar ham), barcha sahifalar.
  Future<List<SaleDto>> getSales();

  Future<SaleDto> getSale(int id);

  /// Sotuv: server mashinani "sold" qiladi va boshlang'ich/naqd to'lovni o'zi yozadi.
  Future<SaleDto> createSale(SaleRequestDto request);

  Future<void> cancelSale(int id, {required String reason, int? refundAmount});

  /// `POST /sales/:id/public-link` — havola tokeni (bor bo'lsa — o'sha).
  Future<String> createPublicLink(int saleId);

  /// `DELETE /sales/:id/public-link` — eski token darhol ishlamaydi.
  Future<void> revokePublicLink(int saleId);


  /// Pasport rasmini yuklaydi: oldi ([back] = false) yoki orqa tomoni. Server saqlagan manzilni qaytaradi.
  Future<String?> uploadPassportPhoto(int saleId, String filePath, {bool back = false});

  /// `PUT /sales/:id/passport` — karta raqami va JShShIR ni tahrirlash.
  Future<SaleDto> updatePassport(int saleId, {required String number, required String pinfl});

  /// Barcha to'lovlar (kassa uchun), bekor qilinganlar ham.
  Future<List<PaymentDto>> getAllPayments({required String from, required String to});

  Future<List<PaymentDto>> getPayments(int saleId);

  /// To'lov qabul qilish. Server bergan kvitansiya raqamini qaytaradi.
  /// [idempotencyKey] — bir urinishning qayta yuborilishi serverda ikkinchi to'lov yaratmasin
  /// (`Idempotency-Key` sarlavhasi; uni qo'llamaydigan server e'tiborsiz qoldiradi).
  Future<String?> addPayment(int saleId, PaymentRequestDto request, {String? idempotencyKey, String? deviceToken});

  Future<void> voidPayment(int paymentId, {required String reason});
}

class SalesRemoteDataSourceImpl implements SalesRemoteDataSource {
  const SalesRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<List<SaleDto>> getSales() async =>
      (await _client.getAll(ApiEndpoints.sales, query: {'status': 'all'})).map(SaleDto.fromJson).toList();

  @override
  Future<SaleDto> getSale(int id) async => SaleDto.fromJson(ApiClient.extractMap(await _client.get(ApiEndpoints.sale(id))));

  @override
  Future<SaleDto> createSale(SaleRequestDto request) async {
    final data = ApiClient.extractMap(await _client.post(ApiEndpoints.sales, body: request.toJson()));
    // Javob shartnomaning o'zi yoki { sale: {...} } bo'lishi mumkin.
    return SaleDto.fromJson(data['sale'] is Map ? Map<String, dynamic>.from(data['sale'] as Map) : data);
  }

  @override
  Future<void> cancelSale(int id, {required String reason, int? refundAmount}) => _client.post(
    ApiEndpoints.saleCancel(id),
    body: {'reason': reason, 'refund_amount': ?refundAmount},
  );

  @override
  Future<String> createPublicLink(int saleId) async =>
      (ApiClient.extractMap(await _client.post(ApiEndpoints.salePublicLink(saleId)))['token'] ?? '').toString();

  @override
  Future<void> revokePublicLink(int saleId) => _client.delete(ApiEndpoints.salePublicLink(saleId));


  @override
  Future<String?> uploadPassportPhoto(int saleId, String filePath, {bool back = false}) async {
    // Oldi: POST /sales/:id/passport-photo (v1.4). Orqasi: POST /sales/:id/passport-photo-back (v1.4.1).
    final form = FormData.fromMap({'photo': await MultipartFile.fromFile(filePath, filename: back ? 'passport-back.jpg' : 'passport.jpg')});
    final path = back ? ApiEndpoints.salePassportPhotoBack(saleId) : ApiEndpoints.salePassportPhoto(saleId);
    final data = ApiClient.extractMap(await _client.upload(path, form: form));
    final field = back ? 'passport_photo_back' : 'passport_photo';
    final url = (data['sale'] is Map ? (data['sale'] as Map)[field] : data[field])?.toString();
    return (url == null || url.isEmpty) ? null : url;
  }

  @override
  Future<SaleDto> updatePassport(int saleId, {required String number, required String pinfl}) async {
    final data = ApiClient.extractMap(
      await _client.put(ApiEndpoints.salePassport(saleId), body: {'passport_number': number, 'passport_pinfl': pinfl}),
    );
    return SaleDto.fromJson(data['sale'] is Map ? Map<String, dynamic>.from(data['sale'] as Map) : data);
  }

  @override
  Future<List<PaymentDto>> getAllPayments({required String from, required String to}) async =>
      (await _client.getAll(ApiEndpoints.payments, query: {'from': from, 'to': to})).map(PaymentDto.fromJson).toList();

  @override
  Future<List<PaymentDto>> getPayments(int saleId) async =>
      ApiClient.extractList(await _client.get(ApiEndpoints.salePayments(saleId))).map(PaymentDto.fromJson).toList();

  @override
  Future<String?> addPayment(int saleId, PaymentRequestDto request, {String? idempotencyKey, String? deviceToken}) async {
    final data = ApiClient.extractMap(
      await _client.post(
        ApiEndpoints.salePayments(saleId),
        body: request.toJson(),
        headers: {'Idempotency-Key': ?idempotencyKey, if (deviceToken != null && deviceToken.isNotEmpty) 'X-Device-Token': deviceToken},
      ),
    );
    final payment = data['payment'] is Map ? data['payment'] as Map : data;
    final receipt = payment['receipt_number']?.toString();
    return (receipt == null || receipt.isEmpty) ? null : receipt;
  }

  @override
  Future<void> voidPayment(int paymentId, {required String reason}) =>
      _client.post(ApiEndpoints.paymentVoid(paymentId), body: {'reason': reason});
}
