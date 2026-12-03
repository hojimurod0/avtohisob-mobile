import 'dart:async';

/// Nima o'zgardi: [cars] / [sales] — faqat shu obyektlarni serverdan qayta o'qish yetadi
/// (butun portfel qayta yuklanmaydi — server daqiqasiga 100 so'rov chegarasini tejaydi, M-1);
/// [all] — to'liq qayta yuklash (masalan, boshqa qurilmada o'zgargani aniqlanganda).
class DataChange {
  const DataChange({this.cars = const {}, this.sales = const {}, this.all = false});

  const DataChange.all() : this(all: true);

  DataChange.car(int id) : this(cars: {id});

  DataChange.sale(int id) : this(sales: {id});

  static const none = DataChange();

  final Set<int> cars;
  final Set<int> sales;
  final bool all;

  bool get isEmpty => !all && cars.isEmpty && sales.isEmpty;

  DataChange merge(DataChange other) =>
      all || other.all ? const DataChange.all() : DataChange(cars: {...cars, ...other.cars}, sales: {...sales, ...other.sales});

  @override
  String toString() => all ? 'DataChange(all)' : 'DataChange(cars: $cars, sales: $sales)';
}

/// Lokal repozitoriylar umumiy o'zgarish signali.
/// Bitta yozuv (masalan, sotuv) ham ombor, ham sotuvlar ro'yxatiga ta'sir qiladi.
class DataChanges {
  final _controller = StreamController<DataChange>.broadcast();

  Stream<DataChange> get stream => _controller.stream;

  /// Har [notify] da sinxron oshadi: shu raqam o'zgarmagan bo'lsa, orada hech narsa yozilmagan.
  int get generation => _generation;
  int _generation = 0;

  /// [change] berilmasa — to'liq qayta yuklash.
  void notify([DataChange change = const DataChange.all()]) {
    _generation++;
    _controller.add(change);
  }

  Future<void> dispose() => _controller.close();
}

/// Bir vaqtda kelgan bir xil o'qish so'rovlarini bitta tarmoq so'roviga birlashtiradi
/// (masalan, ilova ochilganda ro'yxatni ikki joy birdan so'rasa). Orada yozuv bo'lgan bo'lsa
/// ([DataChanges.generation] o'zgargan) — eski so'rovga qo'shilmaydi, yangisi yuboriladi.
class SharedLoad<T> {
  SharedLoad(this._changes);

  final DataChanges _changes;
  ({int generation, Future<T> future})? _current;

  Future<T> run(Future<T> Function() load) {
    final generation = _changes.generation;
    final current = _current;
    if (current != null && current.generation == generation) return current.future;
    final future = load();
    _current = (generation: generation, future: future);
    void done() {
      if (identical(_current?.future, future)) _current = null;
    }

    future.then((_) => done(), onError: (Object _) => done());
    return future;
  }
}
