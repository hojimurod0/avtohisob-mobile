import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/api_guard.dart';
import '../../domain/entities/staff_member.dart';
import '../../domain/repositories/staff_repository.dart';
import '../models/staff_dto.dart';

/// Xodimlar — backend API orqali (`/staff`, faqat egasi tokeni bilan).
class RemoteStaffRepository implements StaffRepository {
  const RemoteStaffRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<StaffMember>> list() =>
      guardApi(() async => ApiClient.extractList(await _client.get(ApiEndpoints.staff, cache: false)).map(StaffDto.fromJson).toList());

  @override
  Future<StaffMember> add({required String name, required String phone, required String pin, String position = ''}) => guardApi(
    () async => StaffDto.fromJson(
      ApiClient.extractMap(
        await _client.post(
          ApiEndpoints.staff,
          body: {'name': name, 'phone': phone, 'pin': pin, if (position.isNotEmpty) 'position': position},
        ),
      ),
    ),
  );

  @override
  Future<StaffMember> update(String id, {String? name, String? position, bool? isActive}) => guardApi(
    () async => StaffDto.fromJson(
      ApiClient.extractMap(
        await _client.patch(ApiEndpoints.staffMember(id), body: {'name': ?name, 'position': ?position, 'is_active': ?isActive}),
      ),
    ),
  );

  @override
  Future<void> resetPin(String id, String pin) => guardApi(() => _client.post(ApiEndpoints.staffResetPin(id), body: {'pin': pin}));

  @override
  Future<void> remove(String id) => guardApi(() => _client.delete(ApiEndpoints.staffMember(id)));
}
