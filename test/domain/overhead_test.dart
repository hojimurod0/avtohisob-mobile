import 'package:avtohisob/features/costs/data/models/overhead_dto.dart';
import 'package:avtohisob/features/costs/domain/entities/overhead.dart';
import 'package:avtohisob/features/costs/domain/logic/costs.dart';
import 'package:avtohisob/features/costs/domain/usecases/costs_usecases.dart';
import 'package:avtohisob/core/error/app_failure.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fakes.dart';

void main() {
  final rent = Overhead(id: '1', date: DateTime(2026, 9, 5), category: 'Ijara', amount: 1000);
  final ads = Overhead(id: '2', date: DateTime(2026, 11, 2), category: 'Reklama', note: 'Instagram', amount: 500);
  final old = Overhead(id: '3', date: DateTime(2025, 12, 30), category: 'Soliq', amount: 70);

  test('davr bo‘yicha yig‘indi: faqat shu davr sanasidagi xarajatlar', () {
    expect(overheadFor(const ProfitPeriod.month(2026, 11), [rent, ads, old]), 500);
    expect(overheadFor(const ProfitPeriod.month(2026, 10), [rent, ads, old]), 0);
    expect(overheadFor(const ProfitPeriod.year(2026), [rent, ads, old]), 1500);
    expect(overheadFor(const ProfitPeriod.all(), [rent, ads, old]), 1570);
  });

  test('server javobi o‘qiladi va so‘rov tanasi backend maydonlariga mos', () {
    final parsed = OverheadDto.fromJson({'id': 'abc', 'date': '2026-11-02', 'category': 'Reklama', 'note': 'Instagram', 'amount': 500, 'created_at': '2026-11-02T10:00:00.000Z'});
    expect(parsed, Overhead(id: 'abc', date: DateTime(2026, 11, 2), category: 'Reklama', note: 'Instagram', amount: 500));
    expect(OverheadDto.request(date: DateTime(2026, 11, 2), category: 'Reklama', note: '', amount: 500), {
      'date': '2026-11-02',
      'category': 'Reklama',
      'note': '',
      'amount': 500,
    });
    expect(OverheadDto.toJson(parsed), {
      'id': 'abc',
      'date': '2026-11-02',
      'category': 'Reklama',
      'note': 'Instagram',
      'amount': 500,
    });
  });

  test('qo‘shish: summa va kelgusi sana tekshiriladi', () async {
    final repo = FakeOverheads();
    final add = AddOverhead(repo);
    await expectLater(add(category: 'Ijara', amount: 0, date: DateTime(2026, 1, 1)), throwsA(isA<AppFailure>()));
    await expectLater(add(category: 'Ijara', amount: 10, date: DateTime.now().add(const Duration(days: 2))), throwsA(isA<AppFailure>()));
    await add(category: ' Ijara ', amount: 10, date: DateTime(2026, 1, 1, 15), note: ' ofis ');
    expect(repo.items.single, Overhead(id: 'o1', date: DateTime(2026, 1, 1), category: 'Ijara', note: 'ofis', amount: 10));
  });
}
