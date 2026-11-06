import 'package:avtosavdo/features/sales/data/repositories/remote_passport_image_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const base = 'https://avtosavdo.uz/api/v1';
  String? url(String path) => RemotePassportImageRepository.serverUrl(path, base);

  test('API yo‘li baza manziliga qo‘shiladi', () {
    expect(url('/sales/abc/passport-photo'), 'https://avtosavdo.uz/api/v1/sales/abc/passport-photo');
  });

  test('/uploads va /api/ — domen ildizidan', () {
    expect(url('/uploads/p.jpg'), 'https://avtosavdo.uz/uploads/p.jpg');
    expect(url('/api/v1/cars/1/passport-photo'), 'https://avtosavdo.uz/api/v1/cars/1/passport-photo');
  });

  test('to‘liq URL o‘zgarmaydi, telefon fayli serverdan so‘ralmaydi', () {
    expect(url('https://cdn.example/p.jpg'), 'https://cdn.example/p.jpg');
    expect(url('/data/user/0/app/p.jpg'), isNull);
    expect(url('p.jpg'), isNull);
  });
}
