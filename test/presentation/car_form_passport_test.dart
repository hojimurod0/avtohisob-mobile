import 'package:avtohisob/app/app_providers.dart';
import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/network/api_config.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/core/widgets/kit.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/cars/presentation/screens/car_form_screen.dart';
import 'package:avtohisob/features/sales/domain/repositories/passport_image_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/photo_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  late FakeStore store;
  late FakePhotos photos;

  setUp(() async {
    store = FakeStore();
    photos = FakePhotos();
    await sl.reset();
    sl
      ..registerSingleton(ApiConfig(baseUrl: 'http://test/api/v1'))
      ..registerSingleton<InventoryRepository>(store)
      ..registerSingleton<PhotoRepository>(photos)
      ..registerSingleton<PassportImageRepository>(FakePassportImages())
      ..registerFactory(() => SaveCar(sl()));
    registerFakeCosts(sl);
  });

  /// Forma "Mashinalar" sahifasidan ochilgandek: saqlangach orqaga qaytadi.
  Future<void> openForm(WidgetTester tester) async {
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
              body: Center(
                child: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CarFormScreen())),
                  child: const Text('ochish'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ochish'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) =>
      find.descendant(of: find.byWidgetPredicate((w) => w is LabeledField && w.label == label), matching: find.byType(TextField));

  Future<void> takePhoto(WidgetTester tester, String side, String path) async {
    photos.next = path;
    await tester.tap(find.text(side));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kamera'));
    await tester.pumpAndSettle();
  }

  Future<void> fillRequired(WidgetTester tester) async {
    await tester.tap(find.text('Raqamsiz'));
    await tester.enterText(field('Mashina nomi'), 'Cobalt');
    await tester.enterText(field('Yili'), '2024');
    await tester.enterText(field('Ismi'), 'Azizbek');
    await tester.enterText(field('Uning telefon raqami'), '901234567');
    await tester.pump();
  }

  testWidgets('telefonda: "Kimdan olindi" bo‘limida pasport rasmi bor, rasm bilan saqlanadi', (tester) async {
    await openForm(tester);

    expect(find.text('Kimdan olindi'), findsOneWidget);
    expect(find.text('Pasport (ixtiyoriy)'), findsOneWidget);
    expect(find.text('Old tomoni'), findsOneWidget);
    expect(find.text('Orqa tomoni'), findsOneWidget);

    await fillRequired(tester);
    await takePhoto(tester, 'Old tomoni', '/photos/front.jpg');
    await takePhoto(tester, 'Orqa tomoni', '/photos/back.jpg');

    await tester.tap(find.text('Omborga qo‘shish'));
    await tester.pumpAndSettle();

    final car = store.cars.single;
    expect(car.model, 'Cobalt');
    expect(car.sellerName, 'Azizbek');
    expect(car.sellerPhone, '+998 90 123 45 67');
    expect(car.sellerPassportPhoto, '/photos/front.jpg');
    expect(car.sellerPassportPhotoBack, '/photos/back.jpg');
    // Saqlangan rasmlar o'chirilmaydi, forma yopiladi.
    expect(photos.deleted, isEmpty);
    expect(find.byType(CarFormScreen), findsNothing);
  });

  testWidgets('telefonda ham pasport raqami va JShShIR kiritiladi va saqlanadi', (tester) async {
    await openForm(tester);
    await fillRequired(tester);
    await tester.enterText(field('ID-karta raqami'), 'аd1234567');
    await tester.enterText(field('JShShIR'), '50208037340059');
    await tester.tap(find.text('Omborga qo‘shish'));
    await tester.pumpAndSettle();

    final car = store.cars.single;
    // Kirill "а" lotinchaga o'giriladi.
    expect(car.sellerPassportNumber, 'AD1234567');
    expect(car.sellerPassportPinfl, '50208037340059');
  });

  testWidgets('chala pasport raqami — xato, saqlanmaydi', (tester) async {
    await openForm(tester);
    await fillRequired(tester);
    await tester.enterText(field('ID-karta raqami'), 'AB12');
    await tester.tap(find.text('Omborga qo‘shish'));
    await tester.pumpAndSettle();

    expect(store.cars, isEmpty);
    expect(find.text('2 harf + 7 raqam'), findsOneWidget);
  });

  testWidgets('pasportsiz ham saqlanadi (ixtiyoriy)', (tester) async {
    await openForm(tester);
    await fillRequired(tester);
    await tester.tap(find.text('Omborga qo‘shish'));
    await tester.pumpAndSettle();
    expect(store.cars.single.hasSellerPassport, isFalse);
  });

  testWidgets('rasm almashtirilsa eskisi, forma bekor qilinsa yangi rasmlar telefondan o‘chadi', (tester) async {
    await openForm(tester);
    await takePhoto(tester, 'Old tomoni', '/photos/a.jpg');
    // Rasm bor kartada "Qayta olish" tugmasi.
    photos.next = '/photos/b.jpg';
    await tester.tap(find.byTooltip('Qayta olish'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kamera'));
    await tester.pumpAndSettle();
    expect(photos.deleted, ['/photos/a.jpg']);

    await takePhoto(tester, 'Orqa tomoni', '/photos/c.jpg');
    await tester.tap(find.byTooltip('Olib tashlash').last);
    await tester.pumpAndSettle();
    expect(photos.deleted, ['/photos/a.jpg', '/photos/c.jpg']);
    expect(find.text('Rasmga olish'), findsOneWidget);

    await tester.tap(find.byTooltip('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(store.cars, isEmpty);
    expect(photos.deleted, ['/photos/a.jpg', '/photos/c.jpg', '/photos/b.jpg']);
  });

  testWidgets('tahrirda serverdagi rasm ko‘rinadi va bekor qilinsa o‘chirilmaydi', (tester) async {
    store.cars.add(
      testCar(id: 1).copyWith(
        sellerPassportNumber: 'AD1234567',
        sellerPassportPhoto: '/cars/x/passport-photo',
        sellerPassportPhotoBack: '/cars/x/passport-photo-back',
      ),
    );
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      AppScope(
        sl: sl,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: CarFormScreen(car: store.cars.single),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Old tomoni'), findsOneWidget);

    await tester.tap(find.byTooltip('Bekor qilish'));
    await tester.pumpAndSettle();
    expect(photos.deleted, isEmpty);
  });
}
