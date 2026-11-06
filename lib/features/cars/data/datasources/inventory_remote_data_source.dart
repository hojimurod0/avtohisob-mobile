import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/car_dto.dart';

abstract interface class InventoryRemoteDataSource {
  /// Hamma mashinalar (omborda va sotilgan), barcha sahifalar.
  Future<List<CarDto>> getCars();

  Future<CarDto> getCar(int id);

  Future<CarDto> createCar(CarRequestDto request);

  Future<CarDto> updateCar(int id, CarRequestDto request);

  /// Faqat sotuvchi (server sotilgan mashinada ham ruxsat beradi).
  Future<void> updateCarSeller(int id, {required String name, required String phone});

  /// Faqat sotuvchi pasporti: ID-karta raqami va JShShIR (bo'sh satr — o'chirish). Sotilgan mashinada ham.
  Future<void> updateSellerPassport(int id, {required String number, required String pinfl});

  Future<void> deleteCar(int id);

  /// Kimdan olingani pasport rasmi: oldi yoki orqa ([back]) tomoni (multipart, `photo` maydoni).
  Future<void> uploadSellerPassportPhoto(int carId, String filePath, {bool back = false});
}

class InventoryRemoteDataSourceImpl implements InventoryRemoteDataSource {
  const InventoryRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<List<CarDto>> getCars() async => (await _client.getAll(ApiEndpoints.cars, query: {'status': 'all'})).map(CarDto.fromJson).toList();

  @override
  Future<CarDto> getCar(int id) async => CarDto.fromJson(ApiClient.extractMap(await _client.get(ApiEndpoints.car(id))));

  @override
  Future<CarDto> createCar(CarRequestDto request) async =>
      CarDto.fromJson(ApiClient.extractMap(await _client.post(ApiEndpoints.cars, body: request.toJson())));

  @override
  Future<CarDto> updateCar(int id, CarRequestDto request) async =>
      CarDto.fromJson(ApiClient.extractMap(await _client.put(ApiEndpoints.car(id), body: request.toJson())));

  @override
  Future<void> updateCarSeller(int id, {required String name, required String phone}) =>
      _client.put(ApiEndpoints.car(id), body: {'seller_name': name, 'seller_phone': phone});

  @override
  Future<void> updateSellerPassport(int id, {required String number, required String pinfl}) =>
      _client.put(ApiEndpoints.car(id), body: {'seller_passport': number, 'seller_pinfl': pinfl});

  @override
  Future<void> deleteCar(int id) => _client.delete(ApiEndpoints.car(id));

  @override
  Future<void> uploadSellerPassportPhoto(int carId, String filePath, {bool back = false}) async {
    final form = FormData.fromMap({
      'photo': await MultipartFile.fromFile(filePath, filename: back ? 'seller-passport-back.jpg' : 'seller-passport.jpg'),
    });
    await _client.upload(back ? ApiEndpoints.carSellerPassportPhotoBack(carId) : ApiEndpoints.carSellerPassportPhoto(carId), form: form);
  }
}
