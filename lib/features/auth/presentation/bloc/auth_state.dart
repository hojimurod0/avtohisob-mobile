part of 'auth_bloc.dart';

enum AuthStatus { unauthenticated, submitting, authenticated }

class AuthState extends Equatable {
  const AuthState({this.status = AuthStatus.unauthenticated, this.user, this.error, this.errorId = 0});

  final AuthStatus status;
  final AppUser? user;

  /// Ko'rsatiladigan xato (noto'g'ri parol, internet yo'q, sessiya tugadi).
  final String? error;

  /// Bir xil xato qayta kelganda ham ekran yangilanishi uchun.
  final int errorId;

  bool get isSubmitting => status == AuthStatus.submitting;
  bool get isAuthenticated => status == AuthStatus.authenticated;

  AuthState copyWith({AuthStatus? status, AppUser? user, String? error, bool clearError = false, bool bumpError = false}) => AuthState(
    status: status ?? this.status,
    user: user ?? this.user,
    error: clearError ? null : (error ?? this.error),
    errorId: bumpError ? errorId + 1 : errorId,
  );

  @override
  List<Object?> get props => [status, user, error, errorId];
}
