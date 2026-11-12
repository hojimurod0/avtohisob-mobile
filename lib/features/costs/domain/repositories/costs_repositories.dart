import '../entities/car_expense.dart';
import '../entities/overhead.dart';

/// Mashina xarajatlari (olingan narx ham shu yerda — "Mashina olingan narxi" yozuvi).
abstract interface class CarExpensesRepository {
  /// Xarajat qo'shilganda yoki o'chirilganda signal beradi.
  Stream<void> get changes;

  /// Mashina xarajatlari. [refresh] — xotiradagi nusxa emas, serverdan qayta.
  Future<List<CarExpense>> getExpenses(int carId, {bool refresh = false});

  Future<void> addExpense({required int carId, required DateTime date, required String title, required int amount});

  Future<void> deleteExpense(CarExpense expense);
}

/// Umumiy xarajatlar (ijara, oylik maosh, reklama...) — serverda.
abstract interface class OverheadRepository {
  /// [refresh] — xotiradagi nusxa emas, serverdan qayta.
  Future<List<Overhead>> list({bool refresh = false});

  Future<void> add({required DateTime date, required String category, required String note, required int amount});

  Future<void> delete(String id);
}
