import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/app_user.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/login.dart';
import '../../domain/usecases/logout.dart';

part 'auth_event.dart';
part 'auth_state.dart';

/// Kirish holati: login, chiqish va sessiya tugashi (401 → refresh ham o'tmasa).
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc({required Login login, required Logout logout, required AuthRepository repository})
    : _login = login,
      _logout = logout,
      _repository = repository,
      super(const AuthState()) {
    on<AuthLoginSubmitted>(_onLogin);
    on<AuthLogoutRequested>(_onLogout);
    on<AuthSessionExpired>(_onExpired);
    on<AuthSessionResumed>(_onResumed);
    on<AuthDealershipRenamed>(_onRenamed);
    _expired = repository.sessionExpired.listen((reason) => add(AuthSessionExpired(reason)));
  }

  final Login _login;
  final Logout _logout;
  final AuthRepository _repository;
  late final StreamSubscription<String?> _expired;

  Future<void> _onLogin(AuthLoginSubmitted event, Emitter<AuthState> emit) async {
    if (state.isSubmitting) return;
    emit(state.copyWith(status: AuthStatus.submitting, clearError: true));
    try {
      final user = await _login(phone: event.phone, pin: event.pin);
      emit(AuthState(status: AuthStatus.authenticated, user: user));
    } on AppFailure catch (e) {
      final wait = e.retryAfter;
      emit(
        state.copyWith(
          status: AuthStatus.unauthenticated,
          error: e.message,
          bumpError: true,
          retryAt: wait != null && wait > 0 ? DateTime.now().add(Duration(seconds: wait)) : null,
          pinLocked: e.code == 'TOO_MANY_ATTEMPTS',
        ),
      );
    } catch (_) {
      emit(state.copyWith(status: AuthStatus.unauthenticated, error: 'Kirishda xatolik yuz berdi. Qayta urinib ko‘ring', bumpError: true));
    }
  }

  /// Login maydonini oldindan to'ldirish uchun oxirgi saqlangan telefon raqami.
  Future<String?> loadSavedPhone() => _repository.savedPhone();

  /// Saqlangan sessiya bilan kirish: PIN faqat birinchi marta (yoki chiqqandan / ilova tozalangandan keyin).
  /// Token eskirgan bo'lsa, birinchi so'rovda refresh qilinadi; u ham o'tmasa — [AuthSessionExpired] → login.
  Future<void> _onResumed(AuthSessionResumed event, Emitter<AuthState> emit) async {
    if (!_repository.hasSession) return;
    final user = await _repository.savedUser() ?? const AppUser(id: 0, name: '', phone: '');
    emit(AuthState(status: AuthStatus.authenticated, user: user));
    // Rol va salon nomi serverdan yangilanadi (egasi xodimni o'zgartirgan bo'lishi mumkin). Internet bo'lmasa — saqlangani qoladi.
    final fresh = await _repository.currentUser();
    if (fresh == null || !state.isAuthenticated || fresh == state.user) return;
    emit(state.copyWith(user: fresh.dealershipName.isEmpty ? fresh.copyWith(dealershipName: user.dealershipName) : fresh));
  }

  Future<void> _onRenamed(AuthDealershipRenamed event, Emitter<AuthState> emit) async {
    final user = state.user;
    final name = event.name.trim();
    if (user == null || name.isEmpty || name == user.dealershipName) return;
    emit(state.copyWith(user: user.copyWith(dealershipName: name)));
    await _repository.saveDealershipName(name);
  }

  Future<void> _onLogout(AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _logout();
    emit(const AuthState());
  }

  void _onExpired(AuthSessionExpired event, Emitter<AuthState> emit) {
    if (!state.isAuthenticated) return;
    emit(AuthState(error: event.reason ?? 'Sessiya tugadi. Qaytadan kiring', errorId: state.errorId + 1));
  }

  @override
  Future<void> close() async {
    await _expired.cancel();
    return super.close();
  }
}
