import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/car_photo_dto.dart';

/// Mashina rasmlari API si (`/cars/:id/photos`).
abstract interface class CarPhotosRemoteDataSource {
  Future<List<CarPhotoDto>> getPhotos(int carId);

  /// Multipart, maydon nomi `photo` (JPEG/PNG/WebP, ≤ 8 MB).
  Future<CarPhotoDto> addPhoto(int carId, String filePath);

  Future<void> deletePhoto(int carId, String photoId);

  /// Rasm fayli (token bilan).
  Future<Uint8List> getImage(int carId, String photoId);
}

class CarPhotosRemoteDataSourceImpl implements CarPhotosRemoteDataSource {
  const CarPhotosRemoteDataSourceImpl(this._client);

  final ApiClient _client;

  @override
  Future<List<CarPhotoDto>> getPhotos(int carId) async =>
      ApiClient.extractList(await _client.get(ApiEndpoints.carPhotos(carId))).map(CarPhotoDto.fromJson).toList();

  @override
  Future<CarPhotoDto> addPhoto(int carId, String filePath) async {
    final extension = p.extension(filePath).isEmpty ? '.jpg' : p.extension(filePath);
    final form = FormData.fromMap({'photo': await MultipartFile.fromFile(filePath, filename: 'car-photo$extension')});
    return CarPhotoDto.fromJson(ApiClient.extractMap(await _client.upload(ApiEndpoints.carPhotos(carId), form: form)));
  }

  @override
  Future<void> deletePhoto(int carId, String photoId) => _client.delete(ApiEndpoints.carPhoto(carId, photoId));

  @override
  Future<Uint8List> getImage(int carId, String photoId) async {
    try {
      final response = await _client.dio.get<List<int>>(
        ApiEndpoints.carPhoto(carId, photoId),
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (e) {
      throw ApiClient.mapError(e);
    }
  }
}
