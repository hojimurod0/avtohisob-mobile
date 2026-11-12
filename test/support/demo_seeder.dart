import 'package:avtohisob/core/utils/dates.dart';
import 'package:avtohisob/core/utils/format.dart';
import 'package:avtohisob/features/cars/domain/entities/car.dart';
import 'package:avtohisob/features/sales/domain/entities/payment.dart';
import 'package:avtohisob/features/sales/domain/entities/sale.dart';
import 'package:avtohisob/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtohisob/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtohisob/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtohisob/features/sales/domain/usecases/sales_usecases.dart';

/// Namuna ma'lumotlar: 7 ta mashina, nomlari "Chevrolet" so'zisiz. Batafsil — [call].
///
/// Joriy rejimdagi repozitoriylarga yozadi: tizimga kirilgan bo'lsa — serverga
/// (telefonda ham, webda ham ko'rinadi).
class DemoSeeder {
  const DemoSeeder({required this.inventory, required this.sales, required this.saveCar, required this.sellCar, required this.addPayment});

  final InventoryRepository inventory;
  final SalesRepository sales;
  final SaveCar saveCar;
  final SellCar sellCar;
  final AddPayment addPayment;

  /// - Naqd: Lacetti.
  /// - Nasiya, o'z vaqtida to'layapti: Onix (2 oy to'lagan), Cobalt (1-to'lov hali kelmagan).
  /// - Nasiya, kechikkan (1 qarzdor): Gentra (10 kun, qisman to'lagan).
  /// - Omborda: Damas, Labo.
  ///
  /// Narxlar yaxlit, oylik to'lovlar qoldiqsiz (qoldiq − oylar soni × oylik = 0).
  /// Sanalar bugungi kunga nisbatan hisoblanadi. Qayta chaqirilsa dublikat yaratmaydi
  /// (davlat raqami bo'yicha tekshiriladi), yarmida uzilgan bo'lsa — qolganini to'ldiradi.
  /// Boshqa xaridorga sotilgan yoki nomi boshqa mashinaga (haqiqiy ma'lumotga) tegmaydi.
  /// Xato bo'lsa (internet, server) — yashirilmaydi, chaqiruvchiga qaytadi.
  Future<void> call() async {
    final now = today();
    DateTime daysAgo(int d) => now.subtract(Duration(days: d));

    // Server daqiqasiga 100 ta so'rovga ruxsat beradi: ro'yxatlar bir marta o'qiladi.
    var cars = await inventory.getCars();
    final salesByCar = {for (final s in await sales.getSales()) s.carId: s};

    /// Mashina id si; shu raqamli boshqa (haqiqiy) mashina bo'lsa — null.
    Future<int?> ensureCar(String model, int year, String plate, {required int price, required DateTime arrived}) async {
      final key = normalizePlate(plate);
      final found = cars.where((c) => normalizePlate(c.plate) == key).firstOrNull;
      if (found != null) return found.model == model ? found.id : null;
      await saveCar(Car(model: model, year: year, plate: plate, price: price, createdAt: arrived));
      cars = await inventory.getCars();
      return cars.firstWhere((c) => normalizePlate(c.plate) == key).id;
    }

    /// Sotuv id si; mashina boshqa xaridorga sotilgan bo'lsa — null.
    Future<int?> sold({
      required String model,
      required int year,
      required String plate,
      required String buyer,
      required String phone,
      required DateTime saleDate,
      required int price,
      int down = 0,
      int months = 0,
      DateTime? firstDue,
    }) async {
      final carId = await ensureCar(model, year, plate, price: price, arrived: saleDate.subtract(const Duration(days: 12)));
      if (carId == null) return null;
      final existing = salesByCar[carId];
      if (existing != null) return existing.buyerName == buyer ? existing.id : null;
      final plan = months > 0;
      return sellCar(
        SaleDraft(
          carId: carId,
          buyerName: buyer,
          buyerPhone: phone,
          type: plan ? SaleType.plan : SaleType.cash,
          saleDate: saleDate,
          price: price,
          downPayment: plan ? down : price,
          months: months,
          firstDueDate: firstDue,
        ),
      );
    }

    Future<void> payment(int? saleId, {required int amount, required DateTime date, required String note}) async {
      if (saleId == null) return;
      final paid = await sales.getPaymentsOf(saleId);
      final exists = paid.any((p) => !p.isVoided && p.kind == PaymentKind.installment && dateOnly(p.date) == date);
      if (!exists) await addPayment(saleId: saleId, amount: amount, date: date, note: note);
    }

    // ---------------- NAQD ----------------
    await sold(
      model: 'Lacetti',
      year: 2020,
      plate: '01 L 111 LA',
      buyer: 'Sardor Rahimov',
      phone: '+998 90 777 88 99',
      saleDate: daysAgo(34),
      price: 9500,
    );

    // ---------------- NASIYA: o'z vaqtida to'layapti ----------------

    // Onix — Jasur Aliyev: 14 000, boshlang'ich 4 000, 10 oyga 1 000 dan; 2 oy to'lagan.
    final onixSale = daysAgo(70);
    final onixDue1 = addMonths(onixSale, 1);
    final onix = await sold(
      model: 'Onix',
      year: 2024,
      plate: '01 O 111 OA',
      buyer: 'Jasur Aliyev',
      phone: '+998 90 123 45 67',
      saleDate: onixSale,
      price: 14000,
      down: 4000,
      months: 10,
      firstDue: onixDue1,
    );
    await payment(onix, amount: 1000, date: onixDue1, note: '1-oy to‘lovi');
    await payment(onix, amount: 1000, date: addMonths(onixDue1, 1), note: '2-oy to‘lovi');

    // Cobalt — Abror Toshmatov: 10 000, boshlang'ich 2 000, 8 oyga 1 000 dan; 1-to'lov ~10 kundan keyin.
    final cobaltSale = daysAgo(20);
    await sold(
      model: 'Cobalt',
      year: 2023,
      plate: '01 C 222 CA',
      buyer: 'Abror Toshmatov',
      phone: '+998 93 555 44 11',
      saleDate: cobaltSale,
      price: 10000,
      down: 2000,
      months: 8,
      firstDue: addMonths(cobaltSale, 1),
    );

    // ---------------- NASIYA: kechikkan (qarzdor) ----------------

    // Gentra — Shohruh Ergashev: 11 000, boshlang'ich 2 000, 9 oyga 1 000 dan; 1-to'lov 10 kun kechikkan, 500 to'lagan.
    final gentraDue1 = daysAgo(10);
    final gentra = await sold(
      model: 'Gentra',
      year: 2022,
      plate: '01 G 555 GA',
      buyer: 'Shohruh Ergashev',
      phone: '+998 99 410 20 30',
      saleDate: addMonths(gentraDue1, -1),
      price: 11000,
      down: 2000,
      months: 9,
      firstDue: gentraDue1,
    );
    await payment(gentra, amount: 500, date: daysAgo(5), note: '1-oy to‘lovining bir qismi');

    // ---------------- OMBORDA ----------------
    await ensureCar('Damas', 2019, '01 D 666 DA', price: 12000, arrived: daysAgo(6));
    await ensureCar('Labo', 2018, '01 B 777 BA', price: 6500, arrived: daysAgo(4));
  }
}
