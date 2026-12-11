import 'package:avtohisob/core/di/injection.dart';
import 'package:avtohisob/core/theme/app_theme.dart';
import 'package:avtohisob/features/cars/domain/entities/car_photo.dart';
import 'package:avtohisob/features/cars/presentation/widgets/car_photos_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

/// Ro'yxatdagi kichik rasmdan mashina sahifasidagi katta asosiy rasmga "uchib o'tish" (Hero).
void main() {
  late FakeCarPhotos photos;

  setUp(() async {
    await sl.reset();
    photos = registerFakeCarPhotos(sl);
    // Serverda asosiy rasm birinchi emas — sahifada baribir u birinchi (katta) bo'lishi kerak.
    photos.photos[1] = [
      const CarPhoto(id: 'other', carId: 1),
      const CarPhoto(id: 'cover', carId: 1, position: 1),
    ];
  });

  final hero = find.byWidgetPredicate((w) => w is Hero && w.tag == 'h');
  final mainPhoto = find.descendant(of: hero, matching: find.byType(CarPhotoImage));
  String mainPhotoId(WidgetTester tester) => tester.widget<CarPhotoImage>(mainPhoto).photoId;

  Widget section({String cover = 'cover'}) => MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(
      body: ListView(children: [CarPhotosSection(carId: 1, coverPhotoId: cover, heroTag: 'h')]),
    ),
  );

  testWidgets('rasmlar kelguncha asosiy rasm katta ramkada (Hero bilan), kelgach ham u birinchi', (tester) async {
    await tester.pumpWidget(section());

    // Birinchi kadr — ro'yxat hali kelmagan, lekin Hero qo'nadigan katta ramka allaqachon bor.
    expect(find.text('Rasmlar · 2 ta'), findsNothing);
    expect(hero, findsOneWidget);
    expect(mainPhotoId(tester), 'cover');
    final frame = tester.getRect(hero);
    expect(frame.width / frame.height, moreOrLessEquals(16 / 10, epsilon: 0.01));
    final photoState = tester.state(mainPhoto);

    await tester.pumpAndSettle();

    expect(find.text('Rasmlar · 2 ta'), findsOneWidget);
    expect(mainPhotoId(tester), 'cover');
    expect(tester.getRect(hero), frame, reason: 'ramka joyidan siljimaydi');
    expect(identical(tester.state(mainPhoto), photoState), isTrue, reason: 'asosiy rasm qayta yuklanmaydi');
  });

  testWidgets('asosiy rasmi yo‘q mashina — yuklanayotganda bo‘lim (va Hero) chiqmaydi', (tester) async {
    await tester.pumpWidget(section(cover: ''));
    // Bo'lim bor, lekin bo'sh (0 px) — shuning uchun skipOffstage: false.
    expect(find.byType(CarPhotosSection, skipOffstage: false), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Hero && w.tag == 'h', skipOffstage: false), findsNothing);
    expect(find.text('Rasmlar'), findsNothing);
  });

  testWidgets('ro‘yxatdagi kichik rasm sahifadagi katta rasmga uchib o‘tadi va orqaga qaytadi', (tester) async {
    final car = testCar(id: 1).copyWith(coverPhotoId: 'cover');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: ListView(
                        padding: const EdgeInsets.all(16),
                        children: const [CarPhotosSection(carId: 1, coverPhotoId: 'cover', heroTag: 'h')],
                      ),
                    ),
                  ),
                ),
                child: CarThumbnail(car: car, heroTag: 'h'),
              ),
            ),
          ),
        ),
      ),
    );
    final start = tester.getRect(find.byType(CarThumbnail));

    await tester.tap(find.byType(CarThumbnail));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    // Uchish paytida ikkala uchdagi rasm yashiringan — ekranda faqat uchayotgan nusxa bor, o'lchami oraliqda.
    final cover = find.byWidgetPredicate((w) => w is CarPhotoImage && w.photoId == 'cover');
    expect(cover, findsOneWidget);
    final mid = tester.getRect(cover);

    await tester.pumpAndSettle();
    final end = tester.getRect(mainPhoto);
    expect(mainPhotoId(tester), 'cover');
    expect(mid.width, greaterThan(start.width));
    expect(mid.width, lessThan(end.width));

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    expect(find.byType(CarPhotosSection), findsNothing);
    expect(tester.getRect(find.byType(CarThumbnail)), start);
  });
}
