import '../../../../app/app_refresh.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/format.dart';
import '../../../cars/domain/entities/car.dart';
import '../../../cars/presentation/screens/car_form_screen.dart';
import '../../../costs/presentation/widgets/sale_profit_hint.dart';
import '../../../../core/bloc/action_cubit.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../bloc/sales_bloc.dart';
import '../../../../core/widgets/feedback.dart';
import '../../../../core/widgets/date_sheet.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/motion.dart';
import '../../../../core/widgets/responsive.dart';
import '../bloc/sell_cubit.dart';
import './sold_screen.dart';
import '../../domain/logic/passport_validation.dart' show formatDocNumber, validateDocNumber, validatePinfl;
import '../../domain/entities/sale.dart' show SaleType;
import '../../domain/usecases/sales_usecases.dart' show SellCar;
import '../widgets/passport_id_fields.dart';
import '../widgets/passport_photo.dart';

part 'sell_car_picker.dart';
part 'sell_confirm.dart';

/// Mashina sahifasidan sotish: shu mashina oldindan tanlangan forma alohida sahifada ochiladi.
void startSale(BuildContext context, {int? carId}) {
  final inventory = context.read<InventoryBloc>().state;
  final sales = context.read<SalesBloc>().state.sales;
  final soldCarIds = sales.map((s) => s.carId).toSet();
  final stock = inventory.stockCars.where((c) => !soldCarIds.contains(c.id)).toList();
  if (stock.isEmpty && carId == null) {
    showMessage(ScaffoldMessenger.of(context), 'Sizda mashina yo‘q, avval mashina qo‘shing', error: true);
    return;
  }
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        body: Column(
          children: [
            const ScreenHeader(title: 'Mashina sotish', close: true),
            Expanded(child: SellForm(carId: carId, standalone: true)),
          ],
        ),
      ),
    ),
  );
}

/// "Sotish" bo'limi (pastki menyudagi tab). Sotuvdan keyin forma tozalanadi.
class SellTab extends StatefulWidget {
  const SellTab({super.key});

  @override
  State<SellTab> createState() => _SellTabState();
}

class _SellTabState extends State<SellTab> {
  int _generation = 0;

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryBloc>().state;
    final sales = context.watch<SalesBloc>().state.sales;
    final soldCarIds = sales.map((s) => s.carId).toSet();
    final stock = inventory.stockCars.where((c) => !soldCarIds.contains(c.id)).toList();

    return Column(
      children: [
        PageTitle(
          title: 'Mashina sotish',
          subtitle: Text('Mashina → narx va to‘lov → xaridor', style: TextStyle(fontSize: 13.5, color: context.colors.muted)),
        ),
        if (inventory.status == LoadStatus.loading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else if (stock.isEmpty)
          Expanded(
            child: Center(
              child: EmptyHint(
                icon: Icons.directions_car_outlined,
                title: 'Sizda mashina yo‘q',
                message: 'Avval mashina qo‘shing',
                action: FilledButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CarFormScreen())),
                  style: FilledButton.styleFrom(
                    backgroundColor: context.colors.accent,
                    foregroundColor: context.colors.onAccent,
                    minimumSize: const Size(0, 46),
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 22),
                  label: const Text('Mashina qo‘shish'),
                ),
              ),
            ),
          )
        else
          Expanded(
            child: SellForm(key: ValueKey(_generation), onSold: () => setState(() => _generation++), standalone: false),
          ),
      ],
    );
  }
}

/// Bitta sahifali sotish formasi: xaridor → mashina → to'lov turi (naqd / nasiya) → narx.
class SellForm extends StatelessWidget {
  const SellForm({super.key, this.carId, this.onSold, this.standalone = false});

  final int? carId;

  /// Sotuv tasdiqlangach chaqiriladi (tab ichida formani tozalash uchun).
  final VoidCallback? onSold;

  /// Alohida sahifada (startSale) ochilganmi yoki asosiy tab (SellTab) ichidami.
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final inventory = context.watch<InventoryBloc>().state;
    final sales = context.watch<SalesBloc>().state.sales;
    final soldCarIds = sales.map((s) => s.carId).toSet();
    final stock = inventory.stockCars.where((c) => !soldCarIds.contains(c.id)).toList();

    if (stock.isEmpty && carId == null) {
      return Center(
        child: EmptyHint(
          icon: Icons.directions_car_outlined,
          title: 'Sizda mashina yo‘q',
          message: 'Avval mashina qo‘shing',
          action: FilledButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CarFormScreen())),
            style: FilledButton.styleFrom(
              backgroundColor: context.colors.accent,
              foregroundColor: context.colors.onAccent,
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            icon: const Icon(Icons.add_rounded, size: 22),
            label: const Text('Mashina qo‘shish'),
          ),
        ),
      );
    }

    final car = carId == null ? null : inventory.carById(carId!);
    final initialPrice = car?.price ?? 0;
    return BlocProvider(
      create: (context) => SellCubit(
        sellCar: context.read(),
        photos: context.read(),
        photosPending: context.read(),
        passportImages: context.read(),
        carId: car?.id,
        carPrice: initialPrice,
      ),
      child: _SellFormView(onSold: onSold, standalone: standalone),
    );
  }
}

class _SellFormView extends StatefulWidget {
  const _SellFormView({this.onSold, this.standalone = false});

  final VoidCallback? onSold;
  final bool standalone;

  @override
  State<_SellFormView> createState() => _SellFormViewState();
}

class _SellFormViewState extends State<_SellFormView> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _price;
  late final TextEditingController _down;
  late final TextEditingController _months;
  late final TextEditingController _docNumber;
  late final TextEditingController _pinfl;

  /// "Davom etish" bosilgandan keyin xatolar maydonlarning o'zida ko'rinadi va tuzatilguncha turadi.
  bool _submitted = false;

  /// Pasport bo'limi: kamdan-kam kerak bo'ladi, shu uchun yig'ilgan holda boshlanadi.
  bool _passportOpen = false;

  @override
  void initState() {
    super.initState();
    final s = context.read<SellCubit>().state;
    _name = TextEditingController(text: s.buyerName);
    _phone = TextEditingController(text: s.buyerPhone.isNotEmpty ? s.buyerPhone : '+998 ');
    _price = TextEditingController(text: s.price > 0 ? formatMoney(s.price) : '');
    _down = TextEditingController();
    // Muddat qo'lda yoziladi (1 oy ham bo'lishi mumkin): boshida bo'sh.
    _months = TextEditingController();
    _docNumber = TextEditingController(text: s.passportNumber);
    _pinfl = TextEditingController(text: s.passportPinfl);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SellCubit>().monthsChanged(0);
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _price, _down, _months, _docNumber, _pinfl]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickCar() async {
    final cubit = context.read<SellCubit>();
    final cars = context.read<InventoryBloc>().state.stockCars;
    final picked = await showModalBottomSheet<Car>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 640),
      builder: (_) => _CarPickerSheet(cars: cars, selectedId: cubit.state.carId),
    );
    if (picked == null) return;
    cubit.selectCar(picked.id!, picked.hasPrice ? picked.price : cubit.state.price);
    if (picked.hasPrice) _price.text = formatMoney(picked.price);
  }

  /// Telefonda asosiy yo'l — kamera; galereya ham tanlash mumkin. [back] — orqa tomoni.
  Future<void> _capturePassport(bool back) async {
    final cubit = context.read<SellCubit>();
    FocusScope.of(context).unfocus();
    final source = await askPhotoSource(context);
    if (source != null) await cubit.capturePassport(source, back: back);
  }

  Future<void> _pickDate() async {
    final cubit = context.read<SellCubit>();
    final d = await pickDate(context, title: 'Sotuv sanasi', initial: cubit.state.saleDate, first: DateTime(2015), last: today());
    if (d != null) cubit.saleDateChanged(d);
  }

  void _next() {
    final cubit = context.read<SellCubit>();
    FocusScope.of(context).unfocus();
    cubit.buyerNameChanged(_name.text);
    cubit.buyerPhoneChanged(_phone.text);
    setState(() => _submitted = true);
    if (cubit.validate() != null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: cubit,
          child: _ConfirmScreen(onSold: widget.onSold),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SellCubit>();
    final s = context.watch<SellCubit>().state;
    final car = s.carId == null ? null : context.select<InventoryBloc, Car?>((b) => b.state.carById(s.carId!));
    // Maydon ostidagi xatolar (faqat "Davom etish" bosilgandan keyin).
    String? fieldError(String? e) => _submitted ? e : null;
    final phoneDigits = cleanPhoneDigits(s.buyerPhone);
    final nameError = fieldError(SellCar.validateBuyer(s.buyerName));
    final phoneError = fieldError(
      phoneDigits.isEmpty
          ? 'Telefon raqamini kiriting'
          : phoneDigits.length != 9
          ? 'Raqamni to‘liq kiriting'
          : null,
    );
    final carError = fieldError(s.carId == null ? 'Ombordan mashinani tanlang' : null);
    final priceError = fieldError(s.price <= 0 ? 'Sotuv narxini kiriting' : null);
    final downError = fieldError(
      s.isPlan && s.price > 0 && (s.downPayment < 0 || s.downPayment >= s.price) ? 'Narxdan kam bo‘lishi kerak' : null,
    );
    final monthsError = fieldError(s.isPlan && (s.months < 1 || s.months > SellCar.maxMonths) ? 'Muddat 1–${SellCar.maxMonths} oy' : null);
    final plan = s.plan;

    final continueButton = BigButton(label: 'Davom etish', icon: Icons.arrow_forward_rounded, onPressed: _next);

    // Xato qisqa xabar bilan ham chiqadi (3 soniyada yo'qoladi); maydon ostidagisi tuzatilguncha turadi.
    // Tasdiqlash ekrani ochiq bo'lsa, xabarni o'sha ekran ko'rsatadi.
    return BlocListener<SellCubit, SellState>(
      listenWhen: (a, b) => a.action.id != b.action.id && b.action.status == ActionStatus.failure,
      listener: (context, st) {
        final message = st.action.message ?? '';
        if (message.isNotEmpty && (ModalRoute.of(context)?.isCurrent ?? true)) {
          showMessage(ScaffoldMessenger.of(context), message, error: true);
        }
      },
      child: Column(
        children: [
          Expanded(
            // Pastga tortib yangilash: ombordagi mashinalar va narxlar serverdan qayta olinadi.
            child: AppRefresh(
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  ContentWidth(
                    maxWidth: ContentWidth.form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FormCard(
                          children: [
                            const _Section('Mashina'),
                            _CarTile(car: car, onTap: _pickCar, error: carError),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FormCard(
                          children: [
                            // Naqd yoki nasiya. Nasiya: boshlang'ich to'lov va qolgani oylarga teng bo'linadi
                            // (masalan, 3 oyga yoki "yarmi hozir, qolgani 2 oyda").
                            const _Section('To‘lov turi'),
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceButton(
                                    label: 'Naqd',
                                    height: 44,
                                    selected: !s.isPlan,
                                    onTap: () => cubit.typeChanged(SaleType.cash),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: ChoiceButton(
                                    label: 'Nasiya',
                                    height: 44,
                                    selected: s.isPlan,
                                    onTap: () => cubit.typeChanged(SaleType.plan),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            LabeledField(
                              label: 'Narxi',
                              required: true,
                              controller: _price,
                              money: true,
                              hint: '0',
                              errorText: priceError,
                              onChanged: (v) => cubit.priceChanged(parseMoney(v)),
                            ),
                            if (car?.id != null && s.price > 0) SaleProfitHint(car: car!, price: s.price),
                            AnimatedSize(
                              duration: Motion.of(context, Motion.medium),
                              curve: Motion.curve,
                              alignment: Alignment.topCenter,
                              child: !s.isPlan
                                  ? const SizedBox(width: double.infinity)
                                  : Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        const SizedBox(height: 12),
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              flex: 3,
                                              child: LabeledField(
                                                label: 'Boshlang‘ich to‘lov',
                                                controller: _down,
                                                money: true,
                                                hint: '0',
                                                errorText: downError,
                                                onChanged: (v) => cubit.downPaymentChanged(parseMoney(v)),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              flex: 2,
                                              child: LabeledField(
                                                label: 'Muddat (oy)',
                                                required: true,
                                                controller: _months,
                                                number: true,
                                                maxLength: 3,
                                                hint: 'Masalan: 6',
                                                errorText: monthsError,
                                                onChanged: (v) => cubit.monthsChanged(int.tryParse(v) ?? 0),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        // Tez tanlash: ko'p ishlatiladigan muddatlar.
                                        Wrap(
                                          spacing: 8,
                                          children: [
                                            for (final m in const [2, 3, 6, 12])
                                              ChoiceChip(
                                                label: Text('$m oy'),
                                                selected: s.months == m,
                                                showCheckmark: false,
                                                onSelected: (_) {
                                                  _months.text = '$m';
                                                  cubit.monthsChanged(m);
                                                },
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        _GroupHint(months: s.months),
                                        if (s.months > 0 && s.price > 0 && s.downPayment < s.price) ...[
                                          const SizedBox(height: 12),
                                          _PlanResult(
                                            monthly: plan.monthly,
                                            last: plan.lastMonthly,
                                            remainder: plan.financed,
                                            months: s.months,
                                            firstDue: s.firstDue,
                                          ),
                                        ],
                                      ],
                                    ),
                            ),
                            const SizedBox(height: 10),
                            DateTile(label: 'Sotuv sanasi', date: s.saleDate, onTap: _pickDate, onChanged: cubit.saleDateChanged),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _FormCard(
                          children: [
                            const _Section('Xaridor'),
                            LabeledField(
                              label: 'Xaridor ismi',
                              required: true,
                              controller: _name,
                              capitalize: true,
                              hint: 'Masalan: Azizbek',
                              maxLength: 60,
                              errorText: nameError,
                              onChanged: cubit.buyerNameChanged,
                            ),
                            const SizedBox(height: 12),
                            LabeledField(
                              label: 'Telefon raqami',
                              required: true,
                              controller: _phone,
                              phone: true,
                              phoneKeepPrefix: true,
                              hint: '+998 90 123 45 67',
                              errorText: phoneError,
                              onChanged: cubit.buyerPhoneChanged,
                            ),
                            const SizedBox(height: 20),
                            // Pasport: ID-karta raqami, JShShIR va (telefonda) oldi/orqa rasmi.
                            _CollapsibleSection(
                              title: 'Pasport (ixtiyoriy)',
                              initiallyExpanded: _passportOpen,
                              onExpanded: () => setState(() => _passportOpen = true),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  PassportIdFields(
                                    number: _docNumber,
                                    pinfl: _pinfl,
                                    numberError: fieldError(validateDocNumber(s.passportNumber)),
                                    pinflError: fieldError(validatePinfl(s.passportPinfl)),
                                    onNumberChanged: cubit.passportNumberChanged,
                                    onPinflChanged: cubit.passportPinflChanged,
                                  ),
                                  if (!kIsWeb) ...[
                                    const SizedBox(height: 8),
                                    PassportSidesRow(
                                      front: s.passportPhoto,
                                      back: s.passportPhotoBack,
                                      onCapture: _capturePassport,
                                      onRemove: (back) => cubit.removePassport(back: back),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        if (!widget.standalone) ...[const SizedBox(height: 20), continueButton],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (widget.standalone) BottomBar(child: continueButton),
        ],
      ),
    );
  }
}
