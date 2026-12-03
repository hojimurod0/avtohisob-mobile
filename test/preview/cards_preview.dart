// Brauzerda mashina kartasi va Profil sahifasini ko'rish uchun (serversiz):
//   flutter build web -t test/preview/cards_preview.dart
import 'package:avtohisob/app/app_providers.dart';
import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/auth/domain/entities/app_user.dart';
import 'package:avtohisob/features/auth/domain/repositories/auth_repository.dart';
import 'package:avtohisob/features/auth/domain/usecases/change_password.dart';
import 'package:avtohisob/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:avtohisob/features/auth/presentation/screens/login_screen.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/cars/presentation/screens/cars_screen.dart';
import 'package:avtohisob/features/settings/domain/entities/dealer_settings.dart';
import 'package:avtohisob/features/settings/domain/repositories/settings_repository.dart';
import 'package:avtohisob/features/settings/domain/usecases/get_settings.dart';
import 'package:avtohisob/features/settings/domain/usecases/update_settings.dart';
import 'package:avtohisob/features/settings/presentation/screens/profile_screen.dart';
import 'package:avtohisob/core/widgets/kit.dart';
import 'package:avtohisob/core/widgets/top_toast.dart';
import 'package:avtohisob/features/sales/presentation/widgets/passport_photo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class _Settings implements SettingsRepository {
  DealerSettings s = const DealerSettings(dealershipName: 'Avto Lux', accountantPhone: '+998901234567');
  @override
  Future<DealerSettings> getSettings() async => s;
  @override
  Future<DealerSettings> updateSettings(DealerSettings v) async => s = v;
}

class _FakeAuthRepo implements AuthRepository {
  @override
  Stream<String?> get sessionExpired => const Stream.empty();

  @override
  bool get hasSession => false;

  @override
  dynamic noSuchMethod(Invocation invocation) async => null;
}

class _Auth extends Bloc<AuthEvent, AuthState> implements AuthBloc {
  _Auth()
    : super(
        const AuthState(
          status: AuthStatus.authenticated,
          user: AppUser(id: 1, name: 'Avto Lux', phone: '+998940090356', dealershipName: 'Avto Lux'),
        ),
      );

  @override
  Future<String?> loadSavedPhone() async => state.user?.phone;
}

void main() {
  final repo = _Settings();
  final authRepo = _FakeAuthRepo();
  sl
    ..registerFactory(() => GetSettings(repo))
    ..registerFactory(() => UpdateSettings(repo))
    ..registerFactory(() => ChangePassword(authRepo));
  final now = DateTime(2026, 10, 25);
  final cars = [
    Car(id: 1, model: 'Kia Sonet Style', year: 2024, plate: '10J938LJ', price: 18000, createdAt: now),
    Car(id: 2, model: 'Chevrolet Cobalt', year: 2023, plate: '01A123BC', price: 12000, createdAt: now),
    Car(id: 3, model: 'Chevrolet Malibu 2 Turbo Premier', year: 2021, plate: 'RAQAMSIZ', price: 0, createdAt: now),
  ];
  runApp(
    AppScope(
      sl: sl,
      child: BlocProvider<AuthBloc>(
        create: (_) => _Auth(),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: Uri.base.queryParameters['light'] != null ? ThemeMode.light : ThemeMode.dark,
          navigatorKey: appNavigatorKey,
          home: DefaultTabController(
            length: 4,
            child: Scaffold(
              appBar: const TabBar(
                tabs: [
                  Tab(text: 'Ombor'),
                  Tab(text: 'Pasport'),
                  Tab(text: 'Profil'),
                  Tab(text: 'Login'),
                ],
              ),
              body: TabBarView(
                children: [
                  ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      for (final c in cars)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CarCard(car: c),
                        ),
                    ],
                  ),
                  Builder(
                    builder: (context) => ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        PassportSidesRow(front: '', back: '', onCapture: (_) {}),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: () => showMessage(ScaffoldMessenger.of(context), 'Pasport ma’lumotlari saqlandi'),
                          child: const Text('Xabar (tepadan)'),
                        ),
                      ],
                    ),
                  ),
                  const ProfileScreen(),
                  LoginScreen(onSuccess: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
