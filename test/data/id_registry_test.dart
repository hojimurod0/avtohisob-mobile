import 'package:avtohisob/core/constants/app_info.dart';
import 'package:avtohisob/core/network/json_parsers.dart';
import 'package:avtohisob/features/sales/data/repositories/passport_photo_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const a = '3f2b8c1e-9d4a-4e7b-8c21-5a6f7e8d9c01';
  const b = '7a1c2d3e-4f5a-4b6c-9d7e-8f9a0b1c2d3e';

  setUp(IdRegistry.clear);

  test('bir UUID ilova qayta ochilganda ham bir xil raqam oladi (tartibga bog‘liq emas)', () {
    final first = (IdRegistry.toInt(a), IdRegistry.toInt(b));
    IdRegistry.clear(); // ilovani qayta ochish
    final second = (IdRegistry.toInt(b), IdRegistry.toInt(a));
    expect(second.$2, first.$1);
    expect(second.$1, first.$2);
    expect(first.$1, isNot(first.$2));
    expect(IdRegistry.toUuid(first.$1), a);
  });

  test('raqamli server ID o‘zgarmaydi', () {
    expect(IdRegistry.toInt('42'), 42);
    expect(IdRegistry.toUuid(42), '42');
  });

  test('eski (v2) pasport yozuvlari o‘qilmaydi, yangilari UUID bo‘yicha saqlanadi', () async {
    SharedPreferences.setMockInitialValues({'passport_photos_v2': '{"1":"/old/boshqa_mijoz.jpg"}'});
    final id = IdRegistry.toInt(a);
    final store = PassportPhotoStore();
    expect((await store.pathsFor(1)).front, isEmpty);

    await store.save(id, '/new/pasport.jpg');
    IdRegistry.clear();
    final reopened = PassportPhotoStore();
    expect((await reopened.pathsFor(IdRegistry.toInt(a))).front, '/new/pasport.jpg');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey('passport_photos_v2'), isFalse);
    expect(prefs.getString('passport_photos_v3'), contains(a));
  });

  test('saytdagi shartnoma havolasi server UUID si bilan', () {
    final id = IdRegistry.toInt(a);
    const site = 'https://sayt.example/';
    expect(AppInfo.saleUrl(id, site: site), 'https://sayt.example/clients/$a');
    expect(AppInfo.saleUrl(999, site: site), site); // noma'lum ID — bosh sahifa
    expect(AppInfo.saleUrl(id, site: ''), ''); // sayt manzili sozlanmagan
  });
}
