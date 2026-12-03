import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../domain/entities/staff_member.dart';
import '../../domain/usecases/staff_usecases.dart';

class StaffState extends Equatable {
  const StaffState({this.members, this.loading = false, this.busy = false, this.error});

  /// null — hali yuklanmagan.
  final List<StaffMember>? members;
  final bool loading;

  /// Amal (qo'shish, bloklash, PIN) bajarilmoqda.
  final bool busy;

  /// Ro'yxatni yuklashdagi xato.
  final String? error;

  /// Faol (bloklanmagan) xodimlar soni.
  int get activeCount => (members ?? const <StaffMember>[]).where((m) => m.isActive).length;

  StaffState copyWith({List<StaffMember>? members, bool? loading, bool? busy, String? error, bool clearError = false}) => StaffState(
    members: members ?? this.members,
    loading: loading ?? this.loading,
    busy: busy ?? this.busy,
    error: clearError ? null : (error ?? this.error),
  );

  @override
  List<Object?> get props => [members, loading, busy, error];
}

/// Xodimlar bo'limi (egasi). Amallar xato matnini qaytaradi (null — muvaffaqiyatli).
class StaffCubit extends Cubit<StaffState> {
  StaffCubit(this._staff) : super(const StaffState());

  final ManageStaff _staff;

  Future<void> load() async {
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final list = await _staff.list();
      if (!isClosed) emit(state.copyWith(members: _sorted(list), loading: false));
    } on AppFailure catch (e) {
      if (!isClosed) emit(state.copyWith(loading: false, error: e.message));
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loading: false, error: 'Xodimlarni yuklab bo‘lmadi'));
    }
  }

  Future<String?> add({required String name, required String phone, required String pin, String position = ''}) =>
      _run(() async => _put(await _staff.add(name: name, phone: phone, pin: pin, position: position)));

  Future<String?> edit(StaffMember m, {required String name, required String position}) =>
      _run(() async => _put(await _staff.edit(m, name: name, position: position)));

  Future<String?> setActive(StaffMember m, bool active) => _run(() async => _put(await _staff.setActive(m, active)));

  Future<String?> resetPin(StaffMember m, String pin) => _run(() => _staff.resetPin(m, pin));

  Future<String?> remove(StaffMember m) => _run(() async {
    await _staff.remove(m);
    if (!isClosed) emit(state.copyWith(members: [...?state.members]..removeWhere((e) => e.id == m.id)));
  });

  Future<String?> _run(Future<void> Function() task) async {
    if (state.busy) return null;
    emit(state.copyWith(busy: true));
    try {
      await task();
      return null;
    } on AppFailure catch (e) {
      return e.message;
    } catch (_) {
      return 'Kutilmagan xatolik. Qaytadan urinib ko‘ring';
    } finally {
      if (!isClosed) emit(state.copyWith(busy: false));
    }
  }

  void _put(StaffMember m) {
    final list = [...?state.members]..removeWhere((e) => e.id == m.id);
    if (!isClosed) emit(state.copyWith(members: _sorted([...list, m])));
  }

  /// Faollar oldin, keyin ism bo'yicha.
  static List<StaffMember> _sorted(List<StaffMember> list) => [...list]
    ..sort((a, b) {
      if (a.isActive != b.isActive) return a.isActive ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
}
