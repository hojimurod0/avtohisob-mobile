import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../../cars/domain/entities/car.dart';
import '../entities/car_expense.dart';
import '../entities/overhead.dart';
import '../logic/costs.dart';
import '../repositories/costs_repositories.dart';

/// Bitta mashina xarajatlari (olingan narx bilan).
class GetCarExpenses {
  const GetCarExpenses(this._repository);

  final CarExpensesRepository _repository;

  Future<List<CarExpense>> call(int carId, {bool refresh = false}) => _repository.getExpenses(carId, refresh: refresh);
}

/// Bir nechta mashina xarajatlarini yuklaydi (foyda hisoboti uchun).
///
/// Xarajat yozuvi yo'q mashinalarga ([needsExpenses]) so'rov yuborilmaydi; [known] da yangi (eskirmagan) ro'yxati
/// bor mashinalar ham o'tkazib yuboriladi. Bir vaqtda bir nechta so'rov: server daqiqasiga so'rovlar sonini cheklaydi.
/// Yuklanmagan mashina natijada bo'lmaydi (tannarxi "noma'lum" bo'lib qoladi).
class LoadCarsExpenses {
  const LoadCarsExpenses(this._repository);

  final CarExpensesRepository _repository;

  static const _parallel = 4;

  Future<Map<int, List<CarExpense>>> call(
    Iterable<Car> cars, {
    Map<int, List<CarExpense>> known = const {},
    bool refresh = false,
  }) async {
    final queue = [
      for (final car in cars)
        if (car.id != null && needsExpenses(car) && (refresh || known[car.id] == null || expensesStale(car, known[car.id]!))) car,
    ];
    final result = <int, List<CarExpense>>{};
    var next = 0;
    Future<void> worker() async {
      while (next < queue.length) {
        final car = queue[next++];
        try {
          result[car.id!] = await _repository.getExpenses(car.id!, refresh: refresh || known[car.id] != null);
        } catch (_) {
          // Internet yoki server xatosi: shu mashina keyingi yangilashda qayta so'raladi.
        }
      }
    }

    await Future.wait([for (var i = 0; i < _parallel; i++) worker()]);
    return result;
  }
}

/// Mashinaga xarajat qo'shadi (ta'mir, hujjat...).
class AddCarExpense {
  const AddCarExpense(this._repository);

  final CarExpensesRepository _repository;

  Future<void> call({required int carId, required String title, required int amount, required DateTime date}) async {
    final t = title.trim();
    if (t.isEmpty) throw const AppFailure('Nima uchun xarajat qilinganini yozing');
    if (amount <= 0) throw const AppFailure('Summani kiriting');
    if (dateOnly(date).isAfter(today())) throw const AppFailure('Kelgusi sanani tanlab bo‘lmaydi');
    await _repository.addExpense(carId: carId, date: dateOnly(date), title: t, amount: amount);
  }
}

class DeleteCarExpense {
  const DeleteCarExpense(this._repository);

  final CarExpensesRepository _repository;

  Future<void> call(CarExpense expense) => _repository.deleteExpense(expense);
}

/// Olingan narxni almashtiradi: eski "olingan narx" yozuvlari o'chiriladi, yangisi qo'shiladi (0 — faqat o'chiriladi).
class SetPurchasePrice {
  const SetPurchasePrice(this._repository);

  final CarExpensesRepository _repository;

  Future<void> call({required int carId, required int amount, required DateTime date}) async {
    if (amount < 0) throw const AppFailure('Summani to‘g‘ri kiriting');
    final current = await _repository.getExpenses(carId, refresh: true);
    final old = current.where((e) => e.isPurchase).toList();
    if (old.length == 1 && old.single.amount == amount) return;
    for (final e in old) {
      await _repository.deleteExpense(e);
    }
    if (amount > 0) {
      final d = dateOnly(date);
      await _repository.addExpense(carId: carId, date: d.isAfter(today()) ? today() : d, title: purchaseExpenseTitle, amount: amount);
    }
  }
}

class GetOverheads {
  const GetOverheads(this._repository);

  final OverheadsRepository _repository;

  Future<List<Overhead>> call() => _repository.getOverheads();
}

/// Umumiy xarajat qo'shadi (ijara, oylik, reklama...).
class AddOverhead {
  const AddOverhead(this._repository);

  final OverheadsRepository _repository;

  Future<void> call({required String category, required int amount, required DateTime date, String note = ''}) async {
    if (category.trim().isEmpty) throw const AppFailure('Xarajat turini tanlang');
    if (amount <= 0) throw const AppFailure('Summani kiriting');
    if (dateOnly(date).isAfter(today())) throw const AppFailure('Kelgusi sanani tanlab bo‘lmaydi');
    await _repository.addOverhead(Overhead(id: '', date: dateOnly(date), category: category.trim(), note: note.trim(), amount: amount));
  }
}

class DeleteOverhead {
  const DeleteOverhead(this._repository);

  final OverheadsRepository _repository;

  Future<void> call(String id) => _repository.deleteOverhead(id);
}
