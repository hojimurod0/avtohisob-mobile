import 'dart:async';

/// Sessiya tugadi (refresh token ham eskirgan yoki xodim bloklangan): ilova login sahifasiga qaytishi kerak.
/// Tarmoq qatlami signal beradi, AuthBloc tinglaydi — qatlamlar bir-biriga bog'lanmaydi.
/// Qiymat — kirish sahifasida ko'rsatiladigan sabab (null — odatiy "Sessiya tugadi").
class SessionEvents {
  final _expired = StreamController<String?>.broadcast();

  Stream<String?> get expired => _expired.stream;

  void notifyExpired([String? reason]) => _expired.add(reason);
}
