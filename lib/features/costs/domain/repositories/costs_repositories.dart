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

/// Umumiy xarajatlar (ijara, oylik, reklama...).
abstract interface class OverheadsRepository {
  Stream<void> get changes;

  /// Yangisi birinchi.
  Future<List<Overhead>> getOverheads();

  /// Yangi xarajat ([Overhead.id] e'tiborga olinmaydi — repozitoriy beradi).
  Future<void> addOverhead(Overhead overhead);

  Future<void> deleteOverhead(String id);
}
