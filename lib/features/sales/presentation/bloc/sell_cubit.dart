import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../domain/entities/payment.dart';
import '../../domain/entities/sale.dart';
import '../../domain/logic/installment.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../domain/repositories/passport_image_repository.dart';
import '../../domain/repositories/photo_repository.dart';
import '../../domain/usecases/sales_usecases.dart';

/// Sotish qadamlari: mashina → xaridor → to'lov shartlari → tekshirib tasdiqlash.
enum SellStep { car, buyer, terms, review }

class SellState extends Equatable {
  const SellState({
    required this.step,
    required this.firstStep,
    this.carId,
    this.buyerName = '',
    this.buyerPhone = '',
    this.passportPhoto = '',
    this.passportPhotoBack = '',
    this.passportNumber = '',
    this.passportPinfl = '',
    this.type = SaleType.cash,
    this.price = 0,
    this.downPayment = 0,
    this.actualDownPayment,
    this.months = 12,
    this.method = PaymentMethod.cash,
    this.currency = 'UZS',
    required this.saleDate,
    this.firstDueDate,
    this.action = const ActionState(),
  });

  final SellStep step;

  /// Mashina sahifasidan kelinganda mashina tanlash qadami o'tkazib yuboriladi.
  final SellStep firstStep;
  final int? carId;
  final String buyerName;
  final String buyerPhone;

  /// Pasportning oldi va orqa tomoni (ikkalasi ham olinishi shart).
  final String passportPhoto;
  final String passportPhotoBack;

  /// Ixtiyoriy: ID-karta raqami va JShShIR.
  final String passportNumber;
  final String passportPinfl;
  final SaleType type;
  final int price;
  final int downPayment;
  final int? actualDownPayment;
  final int months;
  final PaymentMethod method;
  final String currency;
  final DateTime saleDate;

  /// Foydalanuvchi tanlagan birinchi to'lov sanasi. Null: sotuvdan bir oy keyin.
  final DateTime? firstDueDate;
  final ActionState action;

  int get stepNumber => step.index + 1;

  static int get totalSteps => SellStep.values.length;

  bool get isPlan => type == SaleType.plan;

  DateTime get firstDue => firstDueDate ?? addMonths(saleDate, 1);

  /// Foizsiz: qoldiq oylarga teng bo'linadi, yaxlitlash qoldig'i oxirgi oyga.
  PlanResult get plan => calculatePlan(price: price, downPayment: downPayment, months: months, ratePercent: 0, currency: currency);

  List<PlannedPayment> get schedule => isPlan ? plannedSchedule(plan: plan, months: months, firstDue: firstDue, saleDate: saleDate) : const [];

  /// To'lov qadamidagi jonli xato (maydon ostida ko'rsatiladi).
  String? get termsError => price > 0 ? SellCar.validateTerms(draft) : null;

  SaleDraft get draft => SaleDraft(
    carId: carId ?? 0,
    buyerName: buyerName,
    buyerPhone: formatPhoneNumber(buyerPhone),
    passportPhoto: passportPhoto,
    passportPhotoBack: passportPhotoBack,
    passportNumber: passportNumber,
    passportPinfl: passportPinfl,
    type: type,
    saleDate: saleDate,
    price: price,
    downPayment: isPlan ? downPayment : price,
    actualDownPayment: isPlan ? (actualDownPayment ?? downPayment) : price,
    months: isPlan ? months : 0,
    firstDueDate: isPlan ? firstDue : null,
    method: method,
    currency: currency,
  );

  SellState copyWith({
    SellStep? step,
    int? carId,
    String? buyerName,
    String? buyerPhone,
    String? passportPhoto,
    String? passportPhotoBack,
    String? passportNumber,
    String? passportPinfl,
    SaleType? type,
    int? price,
    int? downPayment,
    int? Function()? actualDownPayment,
    int? months,
    PaymentMethod? method,
    String? currency,
    DateTime? saleDate,
    DateTime? Function()? firstDueDate,
    ActionState? action,
  }) {
    return SellState(
      step: step ?? this.step,
      firstStep: firstStep,
      carId: carId ?? this.carId,
      buyerName: buyerName ?? this.buyerName,
      buyerPhone: buyerPhone ?? this.buyerPhone,
      passportPhoto: passportPhoto ?? this.passportPhoto,
      passportPhotoBack: passportPhotoBack ?? this.passportPhotoBack,
      passportNumber: passportNumber ?? this.passportNumber,
      passportPinfl: passportPinfl ?? this.passportPinfl,
      type: type ?? this.type,
      price: price ?? this.price,
      downPayment: downPayment ?? this.downPayment,
      actualDownPayment: actualDownPayment != null ? actualDownPayment() : this.actualDownPayment,
      months: months ?? this.months,
      method: method ?? this.method,
      currency: currency ?? this.currency,
      saleDate: saleDate ?? this.saleDate,
      firstDueDate: firstDueDate == null ? this.firstDueDate : firstDueDate(),
      action: action ?? this.action,
    );
  }

  @override
  List<Object?> get props => [
    step,
    carId,
    buyerName,
    buyerPhone,
    passportPhoto,
    passportPhotoBack,
    passportNumber,
    passportPinfl,
    type,
    price,
    downPayment,
    actualDownPayment,
    months,
    method,
    currency,
    saleDate,
    firstDueDate,
    action,
  ];
}

class SellCubit extends Cubit<SellState> {
  SellCubit({
    required SellCar sellCar,
    required PhotoRepository photos,
    PassportPhotosPending? photosPending,
    PassportImageRepository? passportImages,
    int? carId,
    int carPrice = 0,
  }) : _sellCar = sellCar,
       _photos = photos,
       _photosPending = photosPending,
       _passportImages = passportImages,
       super(
         SellState(
           step: carId == null ? SellStep.car : SellStep.buyer,
           firstStep: carId == null ? SellStep.car : SellStep.buyer,
           carId: carId,
           price: carPrice,
           saleDate: today(),
         ),
       );

  final SellCar _sellCar;
  final PhotoRepository _photos;
  final PassportPhotosPending? _photosPending;
  final PassportImageRepository? _passportImages;
  bool _sold = false;

  void selectCar(int carId, int price) => emit(state.copyWith(carId: carId, price: price));

  void buyerNameChanged(String v) => emit(state.copyWith(buyerName: v));

  void buyerPhoneChanged(String v) => emit(state.copyWith(buyerPhone: v));

  void passportNumberChanged(String v) => emit(state.copyWith(passportNumber: v));

  void passportPinflChanged(String v) => emit(state.copyWith(passportPinfl: v));

  /// Pasportning oldi yoki orqa ([back]) tomonini rasmga oladi (kamera yoki galereya). Eski rasm o'chiriladi.
  Future<void> capturePassport(PhotoSource source, {bool back = false}) async {
    try {
      final path = await _photos.pick(source);
      if (path == null || isClosed) return;
      final old = back ? state.passportPhotoBack : state.passportPhoto;
      emit(back ? state.copyWith(passportPhotoBack: path) : state.copyWith(passportPhoto: path));
      await _photos.delete(old);
    } on AppFailure catch (e) {
      _fail(e.message);
    }
  }

  Future<void> removePassport({bool back = false}) async {
    final old = back ? state.passportPhotoBack : state.passportPhoto;
    emit(back ? state.copyWith(passportPhotoBack: '') : state.copyWith(passportPhoto: ''));
    await _photos.delete(old);
  }

  void typeChanged(SaleType v) => emit(state.copyWith(type: v));

  void priceChanged(int v) => emit(state.copyWith(price: v));

  void downPaymentChanged(int v) => emit(state.copyWith(downPayment: v));

  void actualDownPaymentChanged(int? v) => emit(state.copyWith(actualDownPayment: () => v));

  void monthsChanged(int v) => emit(state.copyWith(months: v));

  void methodChanged(PaymentMethod v) => emit(state.copyWith(method: v));

  void currencyChanged(String v) => emit(state.copyWith(currency: v));

  /// Sotuv sanasi o'zgarsa, foydalanuvchi tanlamagan birinchi to'lov sanasi ham suriladi.
  void saleDateChanged(DateTime v) => emit(state.copyWith(saleDate: dateOnly(v)));

  void firstDueChanged(DateTime v) => emit(state.copyWith(firstDueDate: () => dateOnly(v)));

  /// Orqaga: birinchi qadamda false qaytaradi (ekran yopiladi).
  bool back() {
    if (state.step.index <= state.firstStep.index) return false;
    emit(state.copyWith(step: SellStep.values[state.step.index - 1]));
    return true;
  }

  Future<void> next() async {
    switch (state.step) {
      case SellStep.car:
        if (state.carId == null) return _fail('Mashinani tanlang');
        emit(state.copyWith(step: SellStep.buyer));
      case SellStep.buyer:
        final error = SellCar.validateBuyer(state.buyerName);
        if (error != null) return _fail(error);
        final cleanPhone = cleanPhoneDigits(state.buyerPhone);
        if (cleanPhone.isEmpty) return _fail('Mijozning telefon raqamini kiriting');
        if (cleanPhone.length != 9) {
          return _fail('Telefon raqamini to‘liq kiriting (+998 XX XXX XX XX)');
        }
        emit(state.copyWith(step: SellStep.terms));
      case SellStep.terms:
        final error = SellCar.validateTerms(state.draft);
        if (error != null) return _fail(error);
        emit(state.copyWith(step: SellStep.review));
      case SellStep.review:
        await _submit();
    }
  }

  /// Bitta sahifali sotish formasi uchun: hamma maydonni birdan tekshiradi.
  /// Xato bo'lsa uni ko'rsatadi va qaytaradi, aks holda null.
  String? validate() {
    final cleanPhone = cleanPhoneDigits(state.buyerPhone);
    final error =
        SellCar.validateBuyer(state.buyerName) ??
        (cleanPhone.isEmpty
            ? 'Mijozning telefon raqamini kiriting'
            : cleanPhone.length != 9
            ? 'Telefon raqamini to‘liq kiriting (+998 XX XXX XX XX)'
            : null) ??
        (state.carId == null ? 'Ombordan mashinani tanlang' : null) ??
        SellCar.validateTerms(state.draft);
    if (error != null) _fail(error);
    return error;
  }

  /// Tasdiqlash ekranidan: sotuvni saqlaydi.
  Future<void> confirm() async {
    if (validate() != null) return;
    await _submit();
  }

  Future<void> _submit() async {
    if (state.action.isBusy) return;
    emit(state.copyWith(action: state.action.next(ActionStatus.busy)));
    try {
      final saleId = await _sellCar(state.draft);
      _passportImages?.clear();
      _sold = true;
      final pending = await _photosPending?.call(saleId) ?? false;
      emit(
        state.copyWith(
          action: state.action.next(
            ActionStatus.success,
            result: saleId,
            message: pending ? 'Ma‘lumot saqlandi, lekin pasport rasmi yuklanmadi. Mijoz sahifasidan qayta yuklang' : null,
          ),
        ),
      );
    } on AppFailure catch (e) {
      _fail(e.message);
    } catch (_) {
      // Kutilmagan xatoda tugma "band" holatida qotib qolmasligi uchun.
      _fail('Sotuv saqlanmadi. Qaytadan urinib ko‘ring');
    }
  }

  @override
  Future<void> close() async {
    // Sotuv tasdiqlanmasa, olingan pasport rasmi kerak emas.
    if (!_sold) {
      await _photos.delete(state.passportPhoto);
      await _photos.delete(state.passportPhotoBack);
    }
    return super.close();
  }

  void _fail(String message) => emit(state.copyWith(action: state.action.next(ActionStatus.failure, message: message)));
}
