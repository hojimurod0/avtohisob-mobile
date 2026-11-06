import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/services/voice_service.dart';
import '../../../sales/domain/entities/sale.dart';
import '../../../sales/domain/logic/installment.dart';
import '../../domain/logic/reminders.dart';
import '../../domain/repositories/reminder_repository.dart';

class ReminderState extends Equatable {
  const ReminderState({this.settings = const ReminderSettings(), this.loaded = false, this.scheduled = 0, this.permissionDenied = false});

  final ReminderSettings settings;
  final bool loaded;

  /// Nechta eslatma rejalashtirilgan (keyingi 14 kun).
  final int scheduled;
  final bool permissionDenied;

  ReminderState copyWith({ReminderSettings? settings, bool? loaded, int? scheduled, bool? permissionDenied}) => ReminderState(
    settings: settings ?? this.settings,
    loaded: loaded ?? this.loaded,
    scheduled: scheduled ?? this.scheduled,
    permissionDenied: permissionDenied ?? this.permissionDenied,
  );

  @override
  List<Object?> get props => [settings, loaded, scheduled, permissionDenied];
}

/// Eslatma sozlamalari va rejalashtirish. Sotuvlar o'zgarganda [sync] chaqiriladi.
class ReminderCubit extends Cubit<ReminderState> {
  ReminderCubit({
    required ReminderScheduler scheduler,
    required ReminderSettingsRepository settings,
    VoiceService? voice,
    DateTime Function()? clock,
    bool Function()? serverPushActive,
  }) : _scheduler = scheduler,
       _settings = settings,
       _voice = voice,
       _clock = clock ?? DateTime.now,
       _serverPushActive = serverPushActive ?? (() => false),
       super(const ReminderState());

  final ReminderScheduler _scheduler;
  final ReminderSettingsRepository _settings;
  final VoiceService? _voice;
  final DateTime Function() _clock;

  /// Server bu telefonga push yuboradi (token yozilgan): kunlik eslatmalar serverdan keladi,
  /// telefondagi eslatmalar qo'yilmaydi — aks holda bir xabar ikki marta chiqadi.
  final bool Function() _serverPushActive;
  List<Sale> _sales = const [];
  Map<int, SaleSummary> _summaries = const {};
  Map<int, String> _carModels = const {};

  Future<void> load() async {
    final settings = await _settings.load();
    emit(state.copyWith(settings: settings, loaded: true));
    if (settings.enabled) {
      final granted = await _scheduler.requestPermission();
      emit(state.copyWith(permissionDenied: !granted));
    }
    await _reschedule();
    await _alertOverdueOncePerDay();
  }

  /// Sotuvlar yoki to'lovlar o'zgarganda eslatmalar qayta hisoblanadi.
  Future<void> sync(List<Sale> sales, Map<int, SaleSummary> summaries, {Map<int, String>? carModels}) async {
    _sales = sales;
    _summaries = summaries;
    if (carModels != null) _carModels = carModels;
    if (!state.loaded) return;
    await _reschedule();
    await _alertOverdueOncePerDay();
  }

  /// Push holati o'zgarganda (token serverga yozildi yoki o'chirildi) eslatmalar qayta qo'yiladi.
  Future<void> pushChanged() async {
    if (state.loaded) await _reschedule();
  }

  /// Kechikkanlar bo'lsa, ilova ochilganda kuniga bir marta darhol xabar (server push bo'lmasa).
  Future<void> _alertOverdueOncePerDay() async {
    if (_serverPushActive()) return;
    final now = _clock();
    final last = await _settings.lastInstantAlert();
    if (last != null && last.year == now.year && last.month == now.month && last.day == now.day) return;
    final alert = overdueAlertNow(sales: _sales, summaries: _summaries, settings: state.settings, now: now);
    if (alert == null) return;
    await _settings.saveInstantAlert(now);
    await _scheduler.showNow(alert);
  }

  Future<void> setEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _scheduler.requestPermission();
      emit(state.copyWith(permissionDenied: !granted));
    }
    await _update(state.settings.copyWith(enabled: enabled));
  }

  Future<void> setTime(int hour, int minute) => _update(state.settings.copyWith(hour: hour, minute: minute));

  Future<void> requestPermission() async {
    final granted = await _scheduler.requestPermission();
    emit(state.copyWith(permissionDenied: !granted));
  }

  Future<void> test() async {
    final granted = await _scheduler.requestPermission();
    emit(state.copyWith(permissionDenied: !granted));
    await _scheduler.showTest();
    await _voice?.speak('AvtoSavdo eslatma tizimi sinovi. Bildirishnoma va ovoz muvaffaqiyatli ishlayapti');
  }

  Future<void> _update(ReminderSettings settings) async {
    emit(state.copyWith(settings: settings));
    await _settings.save(settings);
    await _reschedule();
  }

  Future<void> _reschedule() async {
    if (_serverPushActive()) {
      await _scheduler.replaceAll(const []);
      if (!isClosed) emit(state.copyWith(scheduled: 0));
      return;
    }
    final reminders = planReminders(sales: _sales, summaries: _summaries, settings: state.settings, now: _clock(), carModels: _carModels);
    await _scheduler.replaceAll(reminders);
    if (!isClosed) emit(state.copyWith(scheduled: reminders.length));
  }
}
