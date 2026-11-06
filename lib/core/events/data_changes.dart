import 'dart:async';

/// Lokal repozitoriylar umumiy o'zgarish signali.
/// Bitta yozuv (masalan, sotuv) ham ombor, ham sotuvlar ro'yxatiga ta'sir qiladi.
class DataChanges {
  final _controller = StreamController<void>.broadcast();

  Stream<void> get stream => _controller.stream;

  /// Har [notify] da sinxron oshadi: shu raqam o'zgarmagan bo'lsa, orada hech narsa yozilmagan.
  int get generation => _generation;
  int _generation = 0;

  void notify() {
    _generation++;
    _controller.add(null);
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
