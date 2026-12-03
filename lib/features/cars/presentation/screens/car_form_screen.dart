import 'package:flutter/foundation.dart' show kIsWeb;
import '../../../auth/presentation/user_access.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../domain/entities/car.dart';
import '../../domain/logic/car_validation.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../../core/widgets/uz_plate_field.dart';
import '../../../sales/domain/logic/passport_validation.dart';
import '../../../sales/presentation/widgets/passport_id_fields.dart';
import '../../../sales/presentation/widgets/passport_photo.dart';
import '../bloc/car_form_cubit.dart';

/// Mashina qo'shish / tahrirlash: nomi, narxi, yili, davlat raqami va kimdan olingani (pasporti bilan).
class CarFormScreen extends StatelessWidget {
  const CarFormScreen({super.key, this.car});

  final Car? car;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final cubit = CarFormCubit(
          saveCar: context.read(),
          getExpenses: context.read(),
          setPurchasePrice: context.read(),
          photos: context.read(),
          passportImages: context.read(),
        );
        // Tahrirda olingan narxi o'qiladi (v3: xodim ham ko'radi; almashtirish — faqat egasi).
        if (car != null) cubit.loadPurchasePrice(car!);
        return cubit;
      },
      child: _CarFormView(car: car),
    );
  }
}

class _CarFormView extends StatefulWidget {
  const _CarFormView({this.car});

  final Car? car;

  @override
  State<_CarFormView> createState() => _CarFormViewState();
}

class _CarFormViewState extends State<_CarFormView> {
  late final TextEditingController _model;
  late final TextEditingController _year;
  late final TextEditingController _color;
  late final TextEditingController _mileage;
  late final TextEditingController _plate;

  /// Raqamsiz mashina (yangi mashinalar ko'pincha shunday keladi).
  late bool _noPlate;

  /// Tahrirlanayotgan mashina avvaldan raqamsiz edi — serverdagi noyob qiymati o'zgartirilmaydi.
  late bool _wasNoPlate;
  late final TextEditingController _price;

  /// Olingan narxi (ixtiyoriy): foyda hisobi uchun. Tahrirlashda serverdan o'qilgach to'ldiriladi.
  final _purchase = TextEditingController();

  /// Foydalanuvchi olingan narxini o'zi yozdi — serverdan kelgan qiymat ustidan yozilmaydi.
  bool _purchaseEdited = false;

  /// Kimdan olindi: ism va telefon.
  late final TextEditingController _sellerName;
  late final TextEditingController _sellerPhone;

  /// Kimdan olingani pasporti — sotuvdagidek: veb — ID-karta raqami va JShShIR, telefon — rasm (oldi va orqasi).
  late final TextEditingController _docNumber;
  late final TextEditingController _pinfl;
  late String _passportFront;
  late String _passportBack;

  /// Shu formada olingan (hali saqlanmagan) rasmlar: bekor qilinsa yoki almashtirilsa telefondan o'chiriladi.
  final Set<String> _newPhotos = {};
  bool _saved = false;

  /// Pasport maydonlari xatosi "Saqlash" bosilgandan keyin ko'rsatiladi.
  bool _showPassportErrors = false;

  /// Bo'sh qolgan majburiy maydonlar (cubit xatolaridan oldin tekshiriladi).
  final Map<CarField, String> _missing = {};

  /// Sotuvchi telefoni majburiy (CarField da yo'q — izohda saqlanadi).
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    final car = widget.car;
    _model = TextEditingController(text: car?.model ?? '');
    _year = TextEditingController(text: car?.year?.toString() ?? '');
    _color = TextEditingController(text: car?.color ?? '');
    _mileage = TextEditingController(text: car?.mileage?.toString() ?? '');
    final oldPlate = car?.plate ?? '';
    _noPlate = oldPlate.isNotEmpty && isSpecialPlate(oldPlate);
    _wasNoPlate = car?.id != null && isNoPlate(oldPlate);
    _plate = TextEditingController(text: _noPlate ? '' : oldPlate);
    final initialPrice = car?.price ?? 0;
    _price = TextEditingController(text: initialPrice > 0 ? formatMoneyPlain(initialPrice) : '');
    _sellerName = TextEditingController(text: car?.sellerName ?? '');
    _sellerPhone = TextEditingController(text: (car?.sellerPhone ?? '').isNotEmpty ? car!.sellerPhone : '+998 ');
    _docNumber = TextEditingController(text: car?.sellerPassportNumber ?? '');
    _pinfl = TextEditingController(text: car?.sellerPassportPinfl ?? '');
    _passportFront = car?.sellerPassportPhoto ?? '';
    _passportBack = car?.sellerPassportPhotoBack ?? '';
  }

  CarFormCubit? _cubit;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _cubit = context.read<CarFormCubit>();
  }

  @override
  void dispose() {
    for (final c in [_model, _year, _color, _mileage, _plate, _price, _purchase, _sellerName, _sellerPhone, _docNumber, _pinfl]) {
      c.dispose();
    }
    // Saqlanmay yopilgan forma — olingan rasmlar telefonda qolib ketmasin.
    if (!_saved) {
      for (final path in _newPhotos) {
        _cubit?.deletePhoto(path);
      }
    }
    super.dispose();
  }

  /// Telefonda asosiy yo'l — kamera; galereya ham tanlash mumkin. [back] — orqa tomoni.
  Future<void> _capturePassport(bool back) async {
    FocusScope.of(context).unfocus();
    final source = await askPhotoSource(context);
    if (source == null || !mounted) return;
    try {
      final path = await (_cubit ?? context.read<CarFormCubit>()).pickPhoto(source);
      if (path == null || !mounted) return;
      _removePassport(back);
      setState(() {
        _newPhotos.add(path);
        if (back) {
          _passportBack = path;
        } else {
          _passportFront = path;
        }
      });
    } on AppFailure catch (e) {
      if (mounted) showMessage(ScaffoldMessenger.of(context), e.message, error: true);
    }
  }

  void _removePassport(bool back) {
    final old = back ? _passportBack : _passportFront;
    // Faqat shu formada olingan rasm faylini o'chiramiz; serverdagisi tegilmaydi.
    if (_newPhotos.remove(old)) (_cubit ?? context.read<CarFormCubit>()).deletePhoto(old);
    setState(() {
      if (back) {
        _passportBack = '';
      } else {
        _passportFront = '';
      }
    });
  }

  void _edited(CarField field) {
    context.read<CarFormCubit>().fieldEdited(field);
    if (_missing.remove(field) != null) setState(() {});
  }

  Future<void> _save() async {
    final priceVal = parseMoney(_price.text.trim());
    final missing = <CarField, String>{
      if (_model.text.trim().isEmpty) CarField.model: 'Mashina nomini kiriting',
      if (_year.text.trim().isEmpty) CarField.year: 'Yilini kiriting',
      if (!_noPlate && _plate.text.trim().isEmpty) CarField.plate: 'Davlat raqamini kiriting yoki "Raqamsiz" ni tanlang',
    };
    final phoneDigits = cleanPhoneDigits(_sellerPhone.text);
    final phoneError = phoneDigits.isEmpty
        ? 'Kimdan olinganining telefon raqamini kiriting'
        : phoneDigits.length != 9
        ? 'Telefon raqamini to‘liq kiriting (+998 XX XXX XX XX)'
        : null;
    final passportInvalid = validateDocNumber(_docNumber.text) != null || validatePinfl(_pinfl.text) != null;
    setState(() {
      _missing
        ..clear()
        ..addAll(missing);
      _phoneError = phoneError;
      _showPassportErrors = passportInvalid;
    });
    if (missing.isNotEmpty || phoneError != null || passportInvalid) return;

    final old = widget.car;
    // Olingan narxi faqat o'zgargan bo'lsa yoziladi (bo'sh qoldirilgan yangi mashinada — yozilmaydi).
    final purchaseVal = parseMoney(_purchase.text);
    final loadedPurchase = context.read<CarFormCubit>().state.purchasePrice;
    final int? purchase = old == null || loadedPurchase == null
        ? (purchaseVal > 0 ? purchaseVal : null)
        : (purchaseVal != loadedPurchase ? purchaseVal : null);
    await context.read<CarFormCubit>().save(
      purchasePrice: purchase,
      Car(
        id: old?.id,
        model: _model.text.trim(),
        year: int.tryParse(_year.text.trim()),
        plate: _plateValue(),
        price: priceVal,
        color: _color.text.trim(),
        mileage: int.tryParse(_mileage.text.trim()),
        note: old?.note ?? '',
        sellerName: _sellerName.text.trim(),
        sellerPhone: formatPhoneNumber(_sellerPhone.text),
        sellerPassportNumber: _docNumber.text.trim(),
        sellerPassportPinfl: _pinfl.text.trim(),
        sellerPassportPhoto: _passportFront,
        sellerPassportPhotoBack: _passportBack,
        createdAt: old?.createdAt ?? today(),
      ),
    );
  }

  /// Serverga yuboriladigan raqam: oddiy raqam yoki "RAQAMSIZ".
  /// Raqamsiz: yangi mashina — noyob qiymat; avvaldan raqamsiz bo'lgan mashina — "RAQAMSIZ" (serverga yuborilmaydi, eskisi qoladi).
  String _plateValue() => _noPlate ? (_wasNoPlate ? noPlateValue : newNoPlateValue()) : _plate.text.trim();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final state = context.watch<CarFormCubit>().state;
    String? err(CarField f) => _missing[f] ?? state.errors[f];

    return ActionFeedback<CarFormCubit, CarFormState>(
      select: (s) => s.action,
      onSuccess: (context, _) {
        _saved = true;
        Navigator.pop(context);
      },
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(title: widget.car == null ? 'Yangi mashina' : 'Tahrirlash', close: true),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  ContentWidth(
                    maxWidth: ContentWidth.form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Birinchi — davlat raqami: mashina shu bo'yicha tanib olinadi.
                        if (!_noPlate) ...[
                          UzPlateField(controller: _plate, errorText: err(CarField.plate), onChanged: (_) => _edited(CarField.plate)),
                          const SizedBox(height: 4),
                        ],
                        CheckboxListTile(
                          value: _noPlate,
                          onChanged: (v) => setState(() {
                            _noPlate = v ?? false;
                            _missing.remove(CarField.plate);
                            context.read<CarFormCubit>().fieldEdited(CarField.plate);
                          }),
                          activeColor: c.accent,
                          checkColor: c.onAccent,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: Text(
                            'Raqamsiz',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: c.ink),
                          ),
                          subtitle: Text('Yangi mashina hali davlat raqami olmagan bo‘lsa', style: TextStyle(fontSize: 13, color: c.muted)),
                        ),
                        const SizedBox(height: 12),
                        LabeledField(
                          label: 'Mashina nomi',
                          required: true,
                          controller: _model,
                          hint: 'Masalan: Cobalt LTZ',
                          capitalize: true,
                          maxLength: 60,
                          errorText: err(CarField.model),
                          onChanged: (_) => _edited(CarField.model),
                        ),
                        const SizedBox(height: 16),
                        LabeledField(
                          label: 'Yili',
                          required: true,
                          controller: _year,
                          number: true,
                          maxLength: 4,
                          hint: '2023',
                          errorText: err(CarField.year),
                          onChanged: (_) => _edited(CarField.year),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: LabeledField(
                                key: const ValueKey('car-color'),
                                label: 'Rangi',
                                controller: _color,
                                hint: 'Masalan: oq',
                                capitalize: true,
                                maxLength: carColorMaxLength,
                                errorText: err(CarField.color),
                                onChanged: (_) => _edited(CarField.color),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: LabeledField(
                                key: const ValueKey('car-mileage'),
                                label: 'Probegi (km)',
                                controller: _mileage,
                                number: true,
                                maxLength: 7,
                                hint: 'Masalan: 85000',
                                errorText: err(CarField.mileage),
                                onChanged: (_) => _edited(CarField.mileage),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        LabeledField(
                          label: 'Narxi',
                          controller: _price,
                          money: true,
                          hint: 'Masalan: 8 000 (ixtiyoriy)',
                          errorText: err(CarField.price),
                          onChanged: (_) => _edited(CarField.price),
                        ),
                        const SizedBox(height: 16),
                        BlocListener<CarFormCubit, CarFormState>(
                          listenWhen: (a, b) => a.purchasePrice != b.purchasePrice,
                          listener: (_, s) {
                            final p = s.purchasePrice ?? 0;
                            if (!_purchaseEdited && p > 0) _purchase.text = formatMoneyPlain(p);
                          },
                          // Xodim tahrirda olingan narxini faqat hali kiritilmagan bo'lsa qo'ya oladi: almashtirish eski
                          // yozuvni o'chiradi (`DELETE /expenses` — faqat egasi). Kiritilgan bo'lsa — faqat ko'radi.
                          child: BlocSelector<CarFormCubit, CarFormState, int?>(
                            selector: (s) => s.purchasePrice,
                            builder: (context, loaded) {
                              final staffEdit = widget.car != null && !context.isOwner;
                              if (staffEdit && loaded == null) {
                                return const _PurchaseNote(text: 'Olingan narxi yuklanmoqda…');
                              }
                              if (staffEdit && loaded! > 0) {
                                return _PurchaseNote(
                                  text: 'Olingan narxi: ${formatMoney(loaded)}',
                                  note: 'O‘zgartirish — faqat salon egasi',
                                );
                              }
                              return LabeledField(
                                label: 'Olingan narxi',
                                controller: _purchase,
                                money: true,
                                hint: 'Masalan: 7 000 (ixtiyoriy)',
                                helperText: 'Mashina necha pulga olingani — foyda shundan hisoblanadi',
                                onChanged: (_) => _purchaseEdited = true,
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 24),
                        // Kimdan olindi — sotuvdagi xaridor kabi: ism, telefon va pasport.
                        const SectionTitle('Kimdan olindi', size: 16),
                        const SizedBox(height: 12),
                        LabeledField(label: 'Ismi', controller: _sellerName, hint: 'Masalan: Azizbek', capitalize: true, maxLength: 60),
                        const SizedBox(height: 16),
                        LabeledField(
                          label: 'Uning telefon raqami',
                          required: true,
                          controller: _sellerPhone,
                          errorText: _phoneError,
                          onChanged: (_) {
                            if (_phoneError != null) setState(() => _phoneError = null);
                          },
                          phone: true,
                          phoneKeepPrefix: true,
                          hint: '+998 90 123 45 67',
                        ),
                        const SizedBox(height: 16),
                        // Pasport — sotuvdagi xaridor kabi: (telefonda) oldi/orqa rasmi, ostida ID.
                        Text(
                          'Pasport (ixtiyoriy)',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.muted),
                        ),
                        const SizedBox(height: 8),
                        if (!kIsWeb) ...[
                          PassportSidesRow(
                            front: _passportFront,
                            back: _passportBack,
                            onCapture: _capturePassport,
                            onRemove: _removePassport,
                          ),
                          const SizedBox(height: 8),
                        ],
                        PassportIdFields(
                          number: _docNumber,
                          pinfl: _pinfl,
                          numberError: _showPassportErrors ? validateDocNumber(_docNumber.text) : null,
                          pinflError: _showPassportErrors ? validatePinfl(_pinfl.text) : null,
                          onNumberChanged: (_) => setState(() {}),
                          onPinflChanged: (_) => setState(() {}),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: BottomBar(
          child: BigButton(
            label: widget.car == null ? 'Omborga qo‘shish' : 'Saqlash',
            icon: Icons.check_rounded,
            busy: state.action.isBusy,
            busyLabel: widget.car == null ? 'Omborga qo‘shilmoqda' : 'Saqlanmoqda',
            onPressed: _save,
          ),
        ),
      ),
    );
  }
}

/// Olingan narxi (xodim tahrirda o'zgartira olmaydi): qiymat va izoh.
class _PurchaseNote extends StatelessWidget {
  const _PurchaseNote({required this.text, this.note});

  final String text;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(note!, style: TextStyle(fontSize: 12.5, color: c.muted)),
          ],
        ],
      ),
    );
  }
}
