import 'package:avtosavdo/core/utils/dates.dart';
import 'package:avtosavdo/core/utils/format.dart';
import 'package:avtosavdo/features/cars/domain/entities/car.dart';
import 'package:avtosavdo/features/sales/domain/entities/payment.dart';
import 'package:avtosavdo/features/sales/domain/entities/sale.dart';
import 'package:avtosavdo/features/cars/domain/repositories/inventory_repository.dart';
import 'package:avtosavdo/features/sales/domain/repositories/sales_repository.dart';
import 'package:avtosavdo/features/cars/domain/usecases/inventory_usecases.dart';
import 'package:avtosavdo/features/sales/domain/usecases/sales_usecases.dart';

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

  /// - Naqd: Malibu, Monza.
  /// - Nasiya, o'z vaqtida to'layapti: Onix (2 oy to'lagan), Cobalt (1-to'lov hali kelmagan).
  /// - Nasiya, kechikkan: Nexia (45 kun, hech narsa to'lamagan), Gentra (10 kun, qisman to'lagan).
  /// - Omborda: Spark.
  ///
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
      model: 'Malibu',
      year: 2023,
      plate: '01 M 444 MA',
      buyer: 'Sardor Rahimov',
      phone: '+998 90 777 88 99',
      saleDate: daysAgo(34),
      price: 25000,
    );
    await sold(
      model: 'Monza',
      year: 2024,
      plate: '01 M 777 MB',
      buyer: 'Kamol Yusupov',
      phone: '+998 88 123 00 11',
      saleDate: daysAgo(3),
      price: 18900,
    );

    // ---------------- NASIYA: o'z vaqtida to'layapti ----------------

    // Onix — Jasur Aliyev: 2 oy to'lagan, keyingi to'lov ~20 kundan keyin.
    final onixSale = daysAgo(70);
    final onixDue1 = addMonths(onixSale, 1);
    final onix = await sold(
      model: 'Onix',
      year: 2024,
      plate: '01 O 111 OA',
      buyer: 'Jasur Aliyev',
      phone: '+998 90 123 45 67',
      saleDate: onixSale,
      price: 13850,
      down: 4600,
      months: 12,
      firstDue: onixDue1,
    );
    await payment(onix, amount: 770, date: onixDue1, note: '1-oy to‘lovi');
    await payment(onix, amount: 770, date: addMonths(onixDue1, 1), note: '2-oy to‘lovi');

    // Cobalt — Abror Toshmatov: yaqinda olgan, 1-to'lov ~10 kundan keyin.
    final cobaltSale = daysAgo(20);
    await sold(
      model: 'Cobalt',
      year: 2023,
      plate: '01 C 222 CA',
      buyer: 'Abror Toshmatov',
      phone: '+998 93 555 44 11',
      saleDate: cobaltSale,
      price: 9700,
      down: 2800,
      months: 12,
      firstDue: addMonths(cobaltSale, 1),
    );

    // ---------------- NASIYA: kechikkan (qarzdorlar) ----------------

    // Nexia — Dilshod Karimov: 1-to'lov 45 kun oldin bo'lishi kerak edi, hech narsa to'lamagan.
    final nexiaDue1 = daysAgo(45);
    await sold(
      model: 'Nexia',
      year: 2022,
      plate: '01 N 333 NA',
      buyer: 'Dilshod Karimov',
      phone: '+998 97 765 43 21',
      saleDate: addMonths(nexiaDue1, -1),
      price: 8450,
      down: 2300,
      months: 10,
      firstDue: nexiaDue1,
    );

    // Gentra — Shohruh Ergashev: 1-oy (691) dan 450 to'lagan, qolgani qarz, 10 kun kechikkan.
    final gentraDue1 = daysAgo(10);
    final gentra = await sold(
      model: 'Gentra',
      year: 2022,
      plate: '01 G 555 GA',
      buyer: 'Shohruh Ergashev',
      phone: '+998 99 410 20 30',
      saleDate: addMonths(gentraDue1, -1),
      price: 10600,
      down: 2300,
      months: 12,
      firstDue: gentraDue1,
    );
    await payment(gentra, amount: 450, date: daysAgo(5), note: '1-oy to‘lovining bir qismi');

    // ---------------- OMBORDA ----------------
    await ensureCar('Spark', 2022, '01 S 666 SA', price: 6150, arrived: daysAgo(6));
  }
}
