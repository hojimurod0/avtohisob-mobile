import 'package:avtohisob/app/app_providers.dart';
import 'package:avtohisob/app/home_navigation.dart';
import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/core/widgets/kit.dart';
import 'package:avtohisob/features/cars/data/models/car_dto.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/cars/domain/entities/car_photo.dart';
import 'package:avtohisob/features/cars/domain/logic/car_validation.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/cars/presentation/screens/car_form_screen.dart';
import 'package:avtohisob/features/cars/presentation/widgets/car_photos_section.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

Map<String, dynamic> _json([Map<String, dynamic> extra = const {}]) => {
  'id': 7,
  'model': 'Gentra',
  'year': 2020,
  'plate': '01A123AA',
  'price': 9000,
  'status': 'stock',
  'note': '',
  ...extra,
};

void main() {
  group('Rang va probeg: DTO', () {
    test('server bersa — o‘qiladi', () {
      final car = CarDto.fromJson(_json({'color': ' Oq ', 'mileage': 85000})).toEntity();
      expect(car.color, 'Oq');
      expect(car.mileage, 85000);
      expect(car.mileageText, '85 000 km');
    });

    test('eski server bermasa (yoki null) — bo‘sh, xato yo‘q', () {
      final old = CarDto.fromJson(_json()).toEntity();
      expect(old.color, '');
      expect(old.mileage, isNull);
      expect(old.mileageText, '');
      final nulls = CarDto.fromJson(_json({'color': null, 'mileage': null})).toEntity();
      expect(nulls.color, '');
      expect(nulls.mileage, isNull);
    });

    test('yangi mashina: bo‘sh rang/probeg yuborilmaydi, kiritilgani yuboriladi', () {
      final base = Car(model: 'Cobalt', year: 2024, plate: '01 A 123 AA', price: 1, createdAt: DateTime(2026));
      final empty = CarRequestDto.fromEntity(base).toJson();
      expect(empty.containsKey('color'), isFalse);
      expect(empty.containsKey('mileage'), isFalse);

      final filled = CarRequestDto.fromEntity(base.copyWith(color: ' Kumush ', mileage: 120000)).toJson();
      expect(filled['color'], 'Kumush');
      expect(filled['mileage'], 120000);
    });

    test('tahrir: bo‘sh rang "" va probeg null yuboriladi (server tozalaydi)', () {
      final edited = CarRequestDto.fromEntity(
        Car(id: 5, model: 'Cobalt', year: 2024, plate: '01 A 123 AA', price: 1, createdAt: DateTime(2026)),
      ).toJson();
      expect(edited['color'], '');
      expect(edited.containsKey('mileage'), isTrue);
      expect(edited['mileage'], isNull);
    });

    test('tekshiruv: rang 30 belgidan uzun va manfiy/juda katta probeg — xato', () {
      final car = Car(model: 'Cobalt', year: 2024, price: 1, createdAt: DateTime(2026));
      expect(validateCar(car.copyWith(color: 'a' * 31)).containsKey(CarField.color), isTrue);
      expect(validateCar(car.copyWith(color: 'a' * 30)).containsKey(CarField.color), isFalse);
      expect(validateCar(car.copyWith(mileage: -1)).containsKey(CarField.mileage), isTrue);
      expect(validateCar(car.copyWith(mileage: carMileageMax + 1)).containsKey(CarField.mileage), isTrue);
      expect(validateCar(car.copyWith(mileage: 0)), isEmpty);
    });
  });

  test('menyuda alohida "Avvalgi mashinalar" bandi yo‘q', () {
    final labels = [for (final t in homeTabs) t.$4];
    expect(labels, isNot(contains('Avvalgi mashinalar')));
    expect(labels, contains('Mashinalar'));
  });

  group('ekranlar', () {
    late FakeStore store;
    late FakeCarPhotos carPhotos;

    setUp(() async {
      store = FakeStore();
      await sl.reset();
      sl
        ..registerSingleton(ApiConfig(baseUrl: 'http://test/api/v1'))
        ..registerSingleton<InventoryRepository>(store)
        ..registerSingleton<PhotoRepository>(FakePhotos())
        ..registerSingleton<PassportImageRepository>(FakePassportImages())
        ..registerFactory(() => SaveCar(sl()));
      registerFakeCosts(sl);
      carPhotos = registerFakeCarPhotos(sl);
    });

    Finder field(String label) =>
        find.descendant(of: find.byWidgetPredicate((w) => w is LabeledField && w.label == label), matching: find.byType(TextField));

    testWidgets('"Mashina olish" formasi: rangi va probegi saqlanadi', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        AppScope(
          sl: sl,
          child: MaterialApp(
            theme: AppTheme.light(),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CarFormScreen())),
                  child: const Text('ochish'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ochish'));
      await tester.pumpAndSettle();

      expect(field('Rangi'), findsOneWidget);
      expect(field('Probegi (km)'), findsOneWidget);

      await tester.tap(find.text('Raqamsiz'));
      await tester.enterText(field('Mashina nomi'), 'Cobalt');
      await tester.enterText(field('Yili'), '2024');
      await tester.enterText(field('Rangi'), 'Oq');
      await tester.enterText(field('Probegi (km)'), '85000');
      await tester.enterText(field('Ismi'), 'Azizbek');
      await tester.enterText(field('Uning telefon raqami'), '901234567');
      await tester.pump();
      await tester.tap(find.text('Omborga qo‘shish'));
      await tester.pumpAndSettle();

      final car = store.cars.single;
      expect(car.color, 'Oq');
      expect(car.mileage, 85000);
    });

    Future<void> pumpPhotos(WidgetTester tester, {required bool canAdd}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(body: CarPhotosSection(carId: 3, canAdd: canAdd)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sotilgan mashina: rasm qo‘shish yo‘q, rasm bo‘lmasa bo‘lim ham yo‘q', (tester) async {
      await pumpPhotos(tester, canAdd: false);
      expect(find.text('Mashina rasmini qo‘shing'), findsNothing);
      expect(find.text('Rasmlar'), findsNothing);
      expect(find.byIcon(Icons.add_a_photo_outlined), findsNothing);
    });

    testWidgets('sotilgan mashina: bor rasmlar ko‘rinadi, "Qo‘shish" tugmasi yo‘q', (tester) async {
      carPhotos.photos[3] = [const CarPhoto(id: 'p1', carId: 3, position: 0)];
      await pumpPhotos(tester, canAdd: false);
      expect(find.text('Rasmlar · 1 ta'), findsOneWidget);
      expect(find.text('Qo‘shish'), findsNothing);
    });

    testWidgets('omborda: avvalgidek rasm qo‘shish bor', (tester) async {
      await pumpPhotos(tester, canAdd: true);
      expect(find.text('Mashina rasmini qo‘shing'), findsOneWidget);
      carPhotos.photos[3] = [const CarPhoto(id: 'p1', carId: 3, position: 0)];
      // Rasmlar qayta o'qilishi uchun bo'lim yangidan quriladi.
      await tester.pumpWidget(const SizedBox());
      await pumpPhotos(tester, canAdd: true);
      expect(find.text('Qo‘shish'), findsOneWidget);
    });
  });
}
