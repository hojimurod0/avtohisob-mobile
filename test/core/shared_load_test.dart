import 'dart:async';

import 'package:avtosavdo/core/events/data_changes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late DataChanges changes;
  late SharedLoad<int> shared;
  late int calls;
  late Completer<int> server;

  Future<int> load() {
    calls++;
    server = Completer<int>();
    return server.future;
  }

  setUp(() {
    changes = DataChanges();
    shared = SharedLoad(changes);
    calls = 0;
  });

  test('bir vaqtda kelgan so‘rovlar bitta yuklashga qo‘shiladi', () async {
    final a = shared.run(load);
    final b = shared.run(load);
    expect(calls, 1);
    server.complete(7);
    expect(await a, 7);
    expect(await b, 7);
  });

  test('tugagandan keyin keyingi chaqiruv yangi so‘rov yuboradi', () async {
    final a = shared.run(load);
    server.complete(1);
    await a;
    shared.run(load);
    expect(calls, 2);
  });

  test('orada yozuv bo‘lsa (notify) eski so‘rovga qo‘shilmaydi', () async {
    final a = shared.run(load);
    final first = server;
    changes.notify();
    final b = shared.run(load);
    expect(calls, 2);
    first.complete(1);
    server.complete(2);
    expect(await a, 1);
    expect(await b, 2);
  });

  test('xato ikkala chaqiruvchiga ham yetadi, keyingisi qayta uriniladi', () async {
    final a = shared.run(load);
    final b = shared.run(load);
    server.completeError(StateError('internet yo‘q'));
    await expectLater(a, throwsStateError);
    await expectLater(b, throwsStateError);
    shared.run(load);
    expect(calls, 2);
  });
}
