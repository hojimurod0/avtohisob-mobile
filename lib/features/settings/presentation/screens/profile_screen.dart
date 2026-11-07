import '../../../../app/app_refresh.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_info.dart';
import '../../../../core/di/injection.dart';
import '../../../../core/error/app_failure.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../../auth/domain/entities/app_user.dart';
import '../../../auth/domain/usecases/change_password.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/screens/login_screen.dart';
import '../../../cars/presentation/bloc/inventory_bloc.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../domain/entities/dealer_settings.dart';
import '../../domain/usecases/get_settings.dart';
import '../../domain/usecases/update_settings.dart';

/// Profil (pastki menyuning 4-bo'limi):
/// - tepada avtosalon nomi va qalamcha (bosilsa — nom va hisobchi telefoni tahrirlanadi);
/// - sozlamalar: parolni o'zgartirish (oyna) va qorong'i rejim (o'chirib-yoqgich);
/// - eng pastda tizimdan chiqish.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, this.inDrawer = false});

  /// Yon menyuda (☰) ochilgan: tepada yopish tugmasi bor.
  final bool inDrawer;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  DealerSettings? _settings;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Serverdagi sozlamalar. Nom login paytidagidan farq qilsa — hamma joyda yangisi ko'rinadi.
  Future<void> _load() async {
    try {
      final s = await sl<GetSettings>()();
      if (!mounted) return;
      setState(() => _settings = s);
      if (s.dealershipName.trim().isNotEmpty) {
        context.read<AuthBloc>().add(AuthDealershipRenamed(s.dealershipName));
      }
    } catch (_) {
      // Internet bo'lmasa — telefondagi nom ko'rinadi, tahrirlashda qayta yuklanadi.
    }
  }

  Future<void> _editDealer() async {
    final user = context.read<AuthBloc>().state.user;
    final saved = await showModalBottomSheet<DealerSettings>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (_) => _DealerEditSheet(initial: _settings, fallbackName: user?.dealershipName ?? ''),
    );
    if (saved == null || !mounted) return;
    setState(() => _settings = saved);
    context.read<AuthBloc>().add(AuthDealershipRenamed(saved.dealershipName));
    showMessage(ScaffoldMessenger.of(context), 'Ma’lumotlar saqlandi');
  }

  Future<void> _logout(BuildContext context) async {
    final ok = await confirmAction(
      context,
      title: 'Tizimdan chiqish',
      message: 'Haqiqatan ham hisobdan chiqmoqchimisiz?',
      confirmLabel: 'Chiqish',
      destructive: true,
    );
    if (ok && context.mounted) context.read<AuthBloc>().add(const AuthLogoutRequested());
  }

  Future<void> _changePassword() async {
    // Ekran o'rtasida oyna (pastdan chiqadigan varaq emas).
    final changed = await showDialog<bool>(context: context, builder: (_) => const _PasswordDialog());
    if (changed == true && mounted) showMessage(ScaffoldMessenger.of(context), 'Parol o‘zgartirildi');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        // Sarlavha: o'ngda — tizimdan chiqish.
        PageTitle(
          title: 'Profil',
          // Yon menyuda: yopish tugmasi.
          leading: widget.inDrawer
              ? IconButton(
                  tooltip: 'Yopish',
                  onPressed: () => Navigator.maybePop(context),
                  style: IconButton.styleFrom(foregroundColor: c.ink, padding: EdgeInsets.zero, minimumSize: const Size(40, 40)),
                  icon: const Icon(Icons.close_rounded, size: 26),
                )
              : null,
          trailing: IconButton(
            tooltip: 'Tizimdan chiqish',
            onPressed: () => _logout(context),
            style: IconButton.styleFrom(backgroundColor: c.badBg, foregroundColor: c.bad),
            icon: const Icon(Icons.logout_rounded, size: 20),
          ),
        ),
        Expanded(
          child: AppRefresh(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              children: [
                ContentWidth(
                  maxWidth: ContentWidth.form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Avtosalon: nomi va qisqa holat (telefon ko'rsatilmaydi). Qalamcha — tahrirlash.
                      _AccountCard(onEdit: _editDealer),
                      const _GroupLabel('Xavfsizlik'),
                      _PasswordCard(onChange: _changePassword),
                      const _GroupLabel('Ko‘rinish'),
                      const _ThemePicker(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Versiya — ekranning eng pastida doim ko'rinadi.
        Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 10),
          child: Text('AvtoSavdo · versiya ${AppInfo.version}', style: TextStyle(fontSize: 12, color: c.muted)),
        ),
      ],
    );
  }
}

String _initials(String text) {
  final words = text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return 'AD';
  if (words.length == 1) return words.first.substring(0, words.first.length >= 2 ? 2 : 1).toUpperCase();
  return (words[0][0] + words[1][0]).toUpperCase();
}

/// Tepada: avtosalon nomi va qisqa holat (omborda / sotilgan / qarzdorlar).
/// O'ngda qalamcha — tahrirlash (karta ham bosiladi). Telefon raqami ko'rsatilmaydi.
class _AccountCard extends StatelessWidget {
  const _AccountCard({required this.onEdit});

  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final user = context.select<AuthBloc, AppUser?>((b) => b.state.user);
    final name = (user?.dealershipName.isNotEmpty ?? false) ? user!.dealershipName : (user?.name ?? 'AvtoSavdo');
    final sales = context.watch<SalesBloc>().state;
    final soldIds = sales.sales.map((s) => s.carId).toSet();
    final inStock = context.select<InventoryBloc, int>((b) => b.state.stockCars.where((car) => !soldIds.contains(car.id)).length);
    final overdue = sales.overdue.length;
    // Yorug' rejimda — oq karta (och fonda og'ir qora blok bo'lmasin); qorong'ida — to'q karta.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? c.hero : c.card;
    final ink = isDark ? c.onHero : c.ink;
    final muted = isDark ? c.heroMuted : c.muted;
    final soft = isDark ? Colors.white.withValues(alpha: 0.08) : c.track;

    Widget stat(String value, String label, {bool alert = false}) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(12)),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: alert ? (isDark ? const Color(0xFFFCA5A5) : c.bad) : ink),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: muted)),
          ],
        ),
      ),
    );

    return Material(
      color: bg,
      // shape va borderRadius birga berilmaydi (Material assert) — burchak ham, chegara ham shape'da.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: isDark ? BorderSide.none : BorderSide(color: c.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 58,
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                    child: Text(
                      _initials(name),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: c.onAccent),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Avtosalon', style: TextStyle(fontSize: 12.5, color: muted)),
                        const SizedBox(height: 2),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: ink, height: 1.2),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tahrirlash',
                    onPressed: onEdit,
                    style: IconButton.styleFrom(backgroundColor: soft, foregroundColor: ink),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  stat('$inStock', 'Omborda'),
                  const SizedBox(width: 8),
                  stat('${sales.sales.length}', 'Sotilgan'),
                  const SizedBox(width: 8),
                  stat('$overdue', 'Qarzdorlar', alert: overdue > 0),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parol: nima ekanini tushuntiradi va aniq "O'zgartirish" tugmasi.
class _PasswordCard extends StatelessWidget {
  const _PasswordCard({required this.onChange});

  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Panel(
      radius: 16,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(color: c.accentBg, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.lock_outline_rounded, size: 22, color: c.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Kirish paroli', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text('4 xonali PIN · ••••', style: TextStyle(fontSize: 13, color: c.muted)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onChange,
            style: FilledButton.styleFrom(
              backgroundColor: c.accentBg,
              foregroundColor: c.accent,
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
            ),
            icon: const Icon(Icons.edit_outlined, size: 18),
            label: const Text('Parolni o‘zgartirish'),
          ),
        ],
      ),
    );
  }
}

/// Guruh sarlavhasi ("Xavfsizlik", "Ko'rinish"...).
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 22, 4, 8),
    child: Text(
      text.toUpperCase(),
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: context.colors.muted),
    ),
  );
}

/// Yorug' yoki qorong'i — ikki katta tugma: qaysi tanlangani darhol ko'rinadi.
class _ThemePicker extends StatelessWidget {
  const _ThemePicker();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    Widget option(String label, IconData icon, bool selected, ThemeMode mode) => Expanded(
      child: Material(
        color: selected ? c.accentBg : c.card,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => updateThemeMode(mode),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 74,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: selected ? c.accent : c.line, width: selected ? 1.6 : 1),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 24, color: selected ? c.accent : c.muted),
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: selected ? c.accent : c.muted),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Row(
      children: [
        option('Yorug‘', Icons.light_mode_rounded, !isDark, ThemeMode.light),
        const SizedBox(width: 10),
        option('Qorong‘i', Icons.dark_mode_rounded, isDark, ThemeMode.dark),
      ],
    );
  }
}

/// Pastdan chiqadigan oyna sarlavhasi va tutqichi.
class _SheetHeader extends StatelessWidget {
  const _SheetHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(color: c.field, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        const SizedBox(height: 14),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Avtosalon nomi va hisobchi telefonini tahrirlash. Saqlansa — yangi sozlamalar qaytariladi.
class _DealerEditSheet extends StatefulWidget {
  const _DealerEditSheet({required this.initial, required this.fallbackName});

  final DealerSettings? initial;
  final String fallbackName;

  @override
  State<_DealerEditSheet> createState() => _DealerEditSheetState();
}

class _DealerEditSheetState extends State<_DealerEditSheet> {
  late final _name = TextEditingController(
    text: (widget.initial?.dealershipName.isNotEmpty ?? false) ? widget.initial!.dealershipName : widget.fallbackName,
  );
  late final _phone = TextEditingController(
    text: (widget.initial?.accountantPhone ?? '').isEmpty ? '+998 ' : formatPhoneNumber(widget.initial!.accountantPhone),
  );
  bool _saving = false;
  String? _nameError;
  String? _phoneError;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final name = _name.text.trim();
    final digits = cleanPhoneDigits(_phone.text);
    setState(() {
      _nameError = name.isEmpty ? 'Avtosalon nomini kiriting' : null;
      _phoneError = digits.isNotEmpty && digits.length != 9 ? 'Telefon raqamini to‘liq kiriting' : null;
      _error = null;
    });
    if (_nameError != null || _phoneError != null) return;
    setState(() => _saving = true);
    try {
      // Server boshqa sozlamalarni (eslatma vaqti va h.k.) ham kutadi — avval joriylari olinadi.
      final base = widget.initial ?? await sl<GetSettings>()();
      final saved = await sl<UpdateSettings>()(
        base.copyWith(dealershipName: name, accountantPhone: digits.isEmpty ? '' : formatPhoneNumber(_phone.text)),
      );
      if (mounted) Navigator.pop(context, saved);
      return;
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Saqlanmadi. Qayta urinib ko‘ring');
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SheetHeader('Avtosalon ma’lumotlari'),
            LabeledField(
              label: 'Avtosalon nomi',
              controller: _name,
              capitalize: true,
              hint: 'Masalan: Avto Lux',
              maxLength: 80,
              errorText: _nameError,
            ),
            const SizedBox(height: 14),
            LabeledField(
              label: 'Hisobchi telefoni',
              controller: _phone,
              phone: true,
              phoneKeepPrefix: true,
              hint: '+998 90 123 45 67',
              errorText: _phoneError,
              helperText: 'Sotuv va to‘lov ma’lumoti shu raqamga yuboriladi',
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              ToneBanner(text: _error!, tone: Tone.bad, icon: Icons.info_outline_rounded),
            ],
            const SizedBox(height: 18),
            BigButton(label: 'Saqlash', icon: Icons.check_rounded, busy: _saving, busyLabel: 'Saqlanmoqda', onPressed: _save),
          ],
        ),
      ),
    );
  }
}

/// Yangi parol qo'yish: joriy PIN, yangi PIN va takrori. Muvaffaqiyatli bo'lsa — true.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _saving = false;

  /// Ko'zi bosilib, raqamlari ochilgan maydonlar.
  final _visible = <TextEditingController>{};
  String? _error;

  @override
  void dispose() {
    for (final c in [_current, _next, _repeat]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final current = _current.text.trim();
    final next = _next.text.trim();
    final error = !RegExp(r'^\d{4}$').hasMatch(current)
        ? 'Joriy parol 4 xonali raqam'
        : validatePassword(next) ??
              (next == current
                  ? 'Yangi parol joriy paroldan farq qilishi kerak'
                  : (next != _repeat.text.trim() ? 'Yangi parollar mos kelmadi' : null));
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await sl<ChangePassword>()(oldPin: current, newPin: next);
      if (mounted) Navigator.pop(context, true);
      return;
    } on AppFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Xatolik yuz berdi. Qayta urinib ko‘ring');
    }
    if (mounted) setState(() => _saving = false);
  }

  Widget _pin(TextEditingController controller, String label, {bool autofocus = false, bool last = false, String? helper}) => TextField(
    controller: controller,
    autofocus: autofocus,
    obscureText: !_visible.contains(controller),
    keyboardType: TextInputType.number,
    // Faqat raqam; oxirgi maydonda klaviaturadagi "Tayyor" saqlaydi.
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    onChanged: (_) {
      if (_error != null) setState(() => _error = null);
    },
    onSubmitted: last ? (_) => _submit() : null,
    maxLength: 4,
    enabled: !_saving,
    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 6),
    decoration: InputDecoration(
      labelText: label,
      helperText: helper,
      hintText: '••••',
      counterText: '',
      prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
      // Ko'z: bosilsa shu maydondagi parol ko'rinadi.
      suffixIcon: IconButton(
        tooltip: _visible.contains(controller) ? 'Yashirish' : 'Ko‘rsatish',
        onPressed: () => setState(() => _visible.contains(controller) ? _visible.remove(controller) : _visible.add(controller)),
        icon: Icon(_visible.contains(controller) ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 22),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Dialog(
      backgroundColor: c.card,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text('Parolni o‘zgartirish', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  ),
                  IconButton(
                    tooltip: 'Yopish',
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _pin(_current, 'Joriy parol', autofocus: true),
              const SizedBox(height: 14),
              _pin(_next, 'Yangi parol', helper: '4 ta raqam'),
              const SizedBox(height: 14),
              _pin(_repeat, 'Yangi parolni takrorlang', last: true),
              if (_error != null) ...[
                const SizedBox(height: 12),
                ToneBanner(text: _error!, tone: Tone.bad, icon: Icons.error_outline_rounded),
              ],
              const SizedBox(height: 18),
              BigButton(label: 'Saqlash', icon: Icons.check_rounded, busy: _saving, busyLabel: 'Saqlanmoqda', onPressed: _submit),
            ],
          ),
        ),
      ),
    );
  }
}
