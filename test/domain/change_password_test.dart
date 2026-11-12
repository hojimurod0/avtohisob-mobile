import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/features/auth/domain/usecases/change_password.dart';
import 'package:flutter_test/flutter_test.dart';

import '../presentation/auth_bloc_test.dart' show FakeAuthRepository;

void main() {
  test('ChangePassword: yangi PIN 4 xonali va eskisidan farqli bo‘lishi kerak', () async {
    final change = ChangePassword(FakeAuthRepository());
    expect(() => change(oldPin: '7777', newPin: '12a4'), throwsA(isA<AppFailure>()));
    expect(() => change(oldPin: '7777', newPin: '123'), throwsA(isA<AppFailure>()));
    expect(() => change(oldPin: '7777', newPin: '7777'), throwsA(isA<AppFailure>()));
    await change(oldPin: '7777', newPin: '8888');
  });
}
