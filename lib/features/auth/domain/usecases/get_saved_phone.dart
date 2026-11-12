import '../repositories/auth_repository.dart';

class GetSavedPhone {
  const GetSavedPhone(this._repository);

  final AuthRepository _repository;

  Future<String?> call() => _repository.savedPhone();
}

