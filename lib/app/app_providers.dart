import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../core/services/sms_service.dart';
import '../core/services/voice_service.dart';
import '../features/auth/domain/usecases/change_password.dart';
import '../features/auth/domain/usecases/get_saved_phone.dart';
import '../features/cars/domain/usecases/inventory_usecases.dart';
import '../features/costs/domain/usecases/costs_usecases.dart';
import '../features/reports/domain/usecases/get_profit_report.dart';
import '../features/sales/domain/repositories/passport_image_repository.dart';
import '../features/sales/domain/repositories/photo_repository.dart';
import '../features/sales/domain/usecases/sales_usecases.dart';
import '../features/settings/domain/usecases/get_settings.dart';
import '../features/staff/domain/usecases/staff_usecases.dart';
import '../features/settings/domain/usecases/update_settings.dart';

/// Composition Root darajasidagi DI ko'prik:
/// `GetIt` (`sl`) ni faqat shu yerda o'qib, prezentatsiya qatlamiga `RepositoryProvider` orqali uzatadi.
/// Natijada ekran va vidjetlar `injection.dart` ga bevosita bog'lanmaydi.
class AppScope extends StatelessWidget {
  const AppScope({super.key, required this.sl, required this.child});

  final GetIt sl;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final providers = <RepositoryProvider<dynamic>>[
      if (sl.isRegistered<SmsService>()) RepositoryProvider<SmsService>.value(value: sl<SmsService>()),
      if (sl.isRegistered<VoiceService>()) RepositoryProvider<VoiceService>.value(value: sl<VoiceService>()),
      if (sl.isRegistered<PhotoRepository>()) RepositoryProvider<PhotoRepository>.value(value: sl<PhotoRepository>()),
      if (sl.isRegistered<PassportImageRepository>())
        RepositoryProvider<PassportImageRepository>.value(value: sl<PassportImageRepository>()),
      if (sl.isRegistered<SaveCar>()) RepositoryProvider<SaveCar>.value(value: sl<SaveCar>()),
      if (sl.isRegistered<DeleteCar>()) RepositoryProvider<DeleteCar>.value(value: sl<DeleteCar>()),
      if (sl.isRegistered<UpdateSellerPassportIds>())
        RepositoryProvider<UpdateSellerPassportIds>.value(value: sl<UpdateSellerPassportIds>()),
      if (sl.isRegistered<AttachSellerPassportPhoto>())
        RepositoryProvider<AttachSellerPassportPhoto>.value(value: sl<AttachSellerPassportPhoto>()),
      if (sl.isRegistered<GetCarExpenses>()) RepositoryProvider<GetCarExpenses>.value(value: sl<GetCarExpenses>()),
      if (sl.isRegistered<LoadCarsExpenses>()) RepositoryProvider<LoadCarsExpenses>.value(value: sl<LoadCarsExpenses>()),
      if (sl.isRegistered<AddCarExpense>()) RepositoryProvider<AddCarExpense>.value(value: sl<AddCarExpense>()),
      if (sl.isRegistered<DeleteCarExpense>()) RepositoryProvider<DeleteCarExpense>.value(value: sl<DeleteCarExpense>()),
      if (sl.isRegistered<SetPurchasePrice>()) RepositoryProvider<SetPurchasePrice>.value(value: sl<SetPurchasePrice>()),
      if (sl.isRegistered<GetOverheads>()) RepositoryProvider<GetOverheads>.value(value: sl<GetOverheads>()),
      if (sl.isRegistered<AddOverhead>()) RepositoryProvider<AddOverhead>.value(value: sl<AddOverhead>()),
      if (sl.isRegistered<DeleteOverhead>()) RepositoryProvider<DeleteOverhead>.value(value: sl<DeleteOverhead>()),
      if (sl.isRegistered<GetProfitReport>()) RepositoryProvider<GetProfitReport>.value(value: sl<GetProfitReport>()),
      if (sl.isRegistered<SellCar>()) RepositoryProvider<SellCar>.value(value: sl<SellCar>()),
      if (sl.isRegistered<AddPayment>()) RepositoryProvider<AddPayment>.value(value: sl<AddPayment>()),
      if (sl.isRegistered<DeletePayment>()) RepositoryProvider<DeletePayment>.value(value: sl<DeletePayment>()),
      if (sl.isRegistered<VoidPayment>()) RepositoryProvider<VoidPayment>.value(value: sl<VoidPayment>()),
      if (sl.isRegistered<CancelSale>()) RepositoryProvider<CancelSale>.value(value: sl<CancelSale>()),
      if (sl.isRegistered<ManageStaff>()) RepositoryProvider<ManageStaff>.value(value: sl<ManageStaff>()),
      if (sl.isRegistered<PublicDebtLink>()) RepositoryProvider<PublicDebtLink>.value(value: sl<PublicDebtLink>()),
      if (sl.isRegistered<AttachPassportPhoto>()) RepositoryProvider<AttachPassportPhoto>.value(value: sl<AttachPassportPhoto>()),
      if (sl.isRegistered<UpdatePassportIds>()) RepositoryProvider<UpdatePassportIds>.value(value: sl<UpdatePassportIds>()),
      if (sl.isRegistered<PassportPhotosPending>())
        RepositoryProvider<PassportPhotosPending>.value(value: sl<PassportPhotosPending>()),
      if (sl.isRegistered<GetSettings>()) RepositoryProvider<GetSettings>.value(value: sl<GetSettings>()),
      if (sl.isRegistered<UpdateSettings>()) RepositoryProvider<UpdateSettings>.value(value: sl<UpdateSettings>()),
      if (sl.isRegistered<ChangePassword>()) RepositoryProvider<ChangePassword>.value(value: sl<ChangePassword>()),
      if (sl.isRegistered<GetSavedPhone>()) RepositoryProvider<GetSavedPhone>.value(value: sl<GetSavedPhone>()),
    ];
    if (providers.isEmpty) return child;
    return MultiRepositoryProvider(providers: providers, child: child);
  }
}

