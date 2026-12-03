import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'bloc/auth_bloc.dart';

/// Rolga qarab ko'rsatish (v3): xodimga umumiy hisobot/foyda, umumiy xarajatlar, xodimlar, sozlamalar, bekor qilish va
/// o'chirish ko'rinmaydi. Individual mashina tannarxi, xarajatlari va foydasi — xodimga ham ochiq.
/// Server baribir o'zi taqiqlaydi (`403 FORBIDDEN_FOR_STAFF`) — bu faqat ekranni tozalaydi.
extension UserAccess on BuildContext {
  /// Joriy foydalanuvchi salon egasimi. AuthBloc yo'q yoki foydalanuvchi noma'lum (testlar) — egasi deb olinadi.
  bool get isOwner {
    try {
      return read<AuthBloc>().state.user?.isOwner ?? true;
    } catch (_) {
      return true;
    }
  }

  /// [isOwner] ning kuzatuvchi varianti: rol serverdan yangilansa vidjet qayta quriladi.
  bool watchIsOwner() {
    try {
      return select<AuthBloc, bool>((b) => b.state.user?.isOwner ?? true);
    } catch (_) {
      return true;
    }
  }
}
