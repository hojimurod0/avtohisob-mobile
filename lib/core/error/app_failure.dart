/// Foydalanuvchiga ko'rsatiladigan biznes xatosi.
///
/// Use case'lar va repozitoriylar shu turdagi xato tashlaydi, UI esa
/// [message] ni o'zgarishsiz ko'rsatadi.
class AppFailure implements Exception {
  const AppFailure(this.message);

  final String message;

  @override
  String toString() => message;
}
