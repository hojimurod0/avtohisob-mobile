import 'dart:async';

import 'package:avtohisob/core/error/app_failure.dart';
import 'package:avtohisob/features/auth/domain/entities/app_user.dart';
import 'package:avtohisob/features/auth/domain/repositories/auth_repository.dart';
import 'package:avtohisob/features/auth/domain/usecases/login.dart';
import 'package:avtohisob/features/auth/domain/usecases/logout.dart';
import 'package:avtohisob/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthRepository implements AuthRepository {
  final expired = StreamController<String?>.broadcast();
  String? lastPhone;
  bool loggedOut = false;

  static const user = AppUser(id: 1, name: 'Avto Lux', phone: '+998940090356', dealershipName: 'Avto Lux');

  @override
  Future<AppUser> login({required String phone, required String pin}) async {
    lastPhone = phone;
    if (pin == '9999') {
      throw const AppFailure('Juda ko‘p xato urinish. Bu raqamga kirish 1 soatga bloklandi', code: 'TOO_MANY_ATTEMPTS', retryAfter: 3600);
    }
    if (pin != '7777') throw const AppFailure('Foydalanuvchi topilmadi yoki parol noto‘g‘ri');
    return user;
  }

  @override
  Future<void> logout() async => loggedOut = true;

  /// Saqlangan sessiya (barmoq izi bilan kirish testi uchun).
  AppUser? session;

  @override
  Future<AppUser?> currentUser() async => session;

  @override
  Future<void> changePassword({required String oldPin, required String newPin}) async {}

  @override
  Future<void> saveDealershipName(String name) async {}

  /// Telefonda saqlangan sessiya (PIN'siz kirish testi uchun).
  bool savedSession = false;

  @override
  bool get hasSession => savedSession;

  @override
  Future<String?> savedPhone() async => lastPhone;

  @override
  Future<void> savePhone(String phone) async => lastPhone = phone;

  @override
  Future<AppUser?> savedUser() async => savedSession ? user : null;

  @override
  Stream<String?> get sessionExpired => expired.stream;
}

void main() {
  late FakeAuthRepository repo;

  AuthBloc build() => AuthBloc(login: Login(repo), logout: Logout(repo), repository: repo);

  setUp(() => repo = FakeAuthRepository());

  blocTest<AuthBloc, AuthState>(
    'to‘g‘ri PIN → authenticated, telefon +998XXXXXXXXX ko‘rinishida yuboriladi',
    build: build,
    act: (b) => b.add(const AuthLoginSubmitted(phone: '+998 94 009 03 56', pin: '7777')),
    expect: () => [
      isA<AuthState>().having((s) => s.status, 'status', AuthStatus.submitting),
      isA<AuthState>().having((s) => s.status, 'status', AuthStatus.authenticated).having((s) => s.user, 'user', FakeAuthRepository.user),
    ],
    verify: (_) => expect(repo.lastPhone, '+998940090356'),
  );

  blocTest<AuthBloc, AuthState>(
    'noto‘g‘ri PIN → server xabari ko‘rsatiladi',
    build: build,
    act: (b) => b.add(const AuthLoginSubmitted(phone: '940090356', pin: '1111')),
    expect: () => [
      isA<AuthState>().having((s) => s.isSubmitting, 'submitting', true),
      isA<AuthState>()
          .having((s) => s.status, 'status', AuthStatus.unauthenticated)
          .having((s) => s.error, 'error', 'Foydalanuvchi topilmadi yoki parol noto‘g‘ri'),
    ],
  );

  test('429 PIN bloki: server matni, blok vaqti va pinLocked; keyingi urinishda tozalanadi', () async {
    final bloc = build()..add(const AuthLoginSubmitted(phone: '940090356', pin: '9999'));
    await pumpEventQueue();
    expect(bloc.state.error, contains('1 soatga bloklandi'));
    expect(bloc.state.pinLocked, isTrue);
    final left = bloc.state.retryAt!.difference(DateTime.now()).inSeconds;
    expect(left, inInclusiveRange(3590, 3600));

    bloc.add(const AuthLoginSubmitted(phone: '940090357', pin: '1111'));
    await pumpEventQueue();
    expect(bloc.state.retryAt, isNull);
    expect(bloc.state.pinLocked, isFalse);
    await bloc.close();
  });

  blocTest<AuthBloc, AuthState>(
    'PIN 4 xonali bo‘lmasa serverga so‘rov ketmaydi',
    build: build,
    act: (b) => b.add(const AuthLoginSubmitted(phone: '940090356', pin: '77')),
    expect: () => [
      isA<AuthState>().having((s) => s.isSubmitting, 'submitting', true),
      isA<AuthState>().having((s) => s.error, 'error', 'Parol 4 xonali raqam bo‘lishi kerak'),
    ],
    verify: (_) => expect(repo.lastPhone, isNull),
  );

  blocTest<AuthBloc, AuthState>(
    'sessiya tugasa login sahifasiga qaytiladi',
    build: build,
    seed: () => const AuthState(status: AuthStatus.authenticated, user: FakeAuthRepository.user),
    act: (b) => repo.expired.add(null),
    expect: () => [
      isA<AuthState>()
          .having((s) => s.status, 'status', AuthStatus.unauthenticated)
          .having((s) => s.error, 'error', 'Sessiya tugadi. Qaytadan kiring'),
    ],
  );

  blocTest<AuthBloc, AuthState>(
    'chiqish: server sessiyasi yopiladi',
    build: build,
    seed: () => const AuthState(status: AuthStatus.authenticated, user: FakeAuthRepository.user),
    act: (b) => b.add(const AuthLogoutRequested()),
    expect: () => [const AuthState()],
    verify: (_) => expect(repo.loggedOut, isTrue),
  );

  test('Sessiya bor bo‘lsa PIN so‘ralmaydi, yo‘q bo‘lsa login kerak', () async {
    final withSession = FakeAuthRepository()..savedSession = true;
    final bloc = AuthBloc(login: Login(withSession), logout: Logout(withSession), repository: withSession)..add(const AuthSessionResumed());
    await expectLater(bloc.stream, emits(isA<AuthState>().having((s) => s.isAuthenticated, 'auth', true)));
    await bloc.close();

    final none = FakeAuthRepository();
    final bloc2 = AuthBloc(login: Login(none), logout: Logout(none), repository: none)..add(const AuthSessionResumed());
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc2.state.isAuthenticated, isFalse);
    await bloc2.close();
  });
}
