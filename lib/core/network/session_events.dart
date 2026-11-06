import 'dart:async';

/// Sessiya tugadi (refresh token ham eskirgan): ilova login sahifasiga qaytishi kerak.
/// Tarmoq qatlami signal beradi, AuthBloc tinglaydi — qatlamlar bir-biriga bog'lanmaydi.
class SessionEvents {
  final _expired = StreamController<void>.broadcast();

  Stream<void> get expired => _expired.stream;

  void notifyExpired() => _expired.add(null);
}
