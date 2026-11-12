import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:avtohisob/features/auth/domain/usecases/login.dart';
import 'package:avtohisob/features/auth/domain/usecases/get_saved_phone.dart';
import 'package:avtohisob/features/auth/domain/usecases/logout.dart';
import 'package:avtohisob/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/auth/presentation/screens/login_screen.dart';

import 'auth_bloc_test.dart' show FakeAuthRepository;

Widget _login(VoidCallback onSuccess) {
  final repo = FakeAuthRepository();
  return BlocProvider(
    create: (_) => AuthBloc(login: Login(repo), logout: Logout(repo), repository: repo),
    child: MaterialApp(
      theme: AppTheme.light(),
      home: LoginScreen(onSuccess: onSuccess),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Auth Flow Tests', () {
    test('AuthRepository savedPhone and savePhone persist phone correctly', () async {
      final repo = FakeAuthRepository();
      expect(await GetSavedPhone(repo)(), isNull);
      await repo.savePhone('+998940090356');
      expect(await GetSavedPhone(repo)(), equals('+998940090356'));
    });

    test('validateUzPhone checks length and operator code', () {
      expect(validateUzPhone(''), isNotNull);
      expect(validateUzPhone('+998 94 009'), contains('to‘liq emas'));
      expect(validateUzPhone('+998 12 345 67 89'), contains('Operator'));
      expect(validateUzPhone('+998 94 009 03 56'), isNull);
    });

    test('validatePassword: aynan 4 xonali raqam (backend talabi)', () {
      expect(validatePassword(''), isNotNull);
      expect(validatePassword('123'), isNotNull);
      expect(validatePassword('12 34'), isNotNull);
      expect(validatePassword('abcd'), isNotNull);
      expect(validatePassword('12345'), isNotNull);
      expect(validatePassword('7777'), isNull);
    });

    testWidgets('LoginScreen renders phone and password fields', (tester) async {
      await tester.pumpWidget(_login(() {}));
      await tester.pumpAndSettle();

      expect(find.text('Telefon raqami'), findsOneWidget);
      expect(find.text('Parol'), findsOneWidget);
      expect(find.text('Kirish'), findsOneWidget);
    });

    testWidgets('LoginScreen shows validator errors and logs in with valid data', (tester) async {
      var success = false;
      await tester.pumpWidget(_login(() => success = true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Kirish'));
      await tester.pump();
      expect(find.text('Telefon raqamini kiriting'), findsOneWidget);
      expect(find.text('Parolni kiriting'), findsOneWidget);

      await tester.enterText(find.byKey(const ValueKey('login.phone')), '940090356');
      await tester.enterText(find.byKey(const ValueKey('login.password')), '7777');
      await tester.tap(find.text('Kirish'));
      for (var i = 0; i < 10 && !success; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(success, isTrue);
    });
  });
}
