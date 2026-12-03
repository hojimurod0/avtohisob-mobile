part of 'auth_bloc.dart';

enum AuthStatus { unauthenticated, submitting, authenticated }

class AuthState extends Equatable {
  const AuthState({
    this.status = AuthStatus.unauthenticated,
    this.user,
    this.error,
    this.errorId = 0,
    this.retryAt,
    this.pinLocked = false,
  });

  final AuthStatus status;
  final AppUser? user;

  /// Ko'rsatiladigan xato (noto'g'ri parol, internet yo'q, sessiya tugadi).
  final String? error;

  /// Bir xil xato qayta kelganda ham ekran yangilanishi uchun.
  final int errorId;

  /// 429: shu vaqtgacha qayta urinib bo'lmaydi ("Kirish" tugmasi yopiq, qolgan vaqt ko'rinadi).
  final DateTime? retryAt;

  /// 429 `TOO_MANY_ATTEMPTS`: shu raqamga kirish PIN xatolari sababli bloklangan (oddiy so'rovlar chegarasi emas).
  final bool pinLocked;

  bool get isSubmitting => status == AuthStatus.submitting;
  bool get isAuthenticated => status == AuthStatus.authenticated;

  /// [clearError] xato bilan birga blok vaqtini ham tozalaydi.
  AuthState copyWith({
    AuthStatus? status,
    AppUser? user,
    String? error,
    bool clearError = false,
    bool bumpError = false,
    DateTime? retryAt,
    bool? pinLocked,
  }) => AuthState(
    status: status ?? this.status,
    user: user ?? this.user,
    error: clearError ? null : (error ?? this.error),
    errorId: bumpError ? errorId + 1 : errorId,
    retryAt: clearError ? retryAt : (retryAt ?? this.retryAt),
    pinLocked: clearError ? (pinLocked ?? false) : (pinLocked ?? this.pinLocked),
  );

  @override
  List<Object?> get props => [status, user, error, errorId, retryAt, pinLocked];
}
