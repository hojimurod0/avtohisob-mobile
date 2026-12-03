import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_config.dart';
import '../../../../core/network/api_exceptions.dart' show waitText;
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/input_formatters.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../../domain/logic/auth_validation.dart';
import '../bloc/auth_bloc.dart';

export '../../domain/logic/auth_validation.dart' show validatePassword, validateUzPhone;

/// Kirish ekrani: telefon raqam va parol.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSuccess, this.demo = false});

  final VoidCallback onSuccess;

  /// Demo rejim: server yo'q, kirish ma'lumotlari ko'rsatiladi va maydonlarga yoziladi.
  final bool demo;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _entry = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
  late final Animation<double> _fade = CurvedAnimation(parent: _entry, curve: Curves.easeOut);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.06),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _entry, curve: Curves.easeOutCubic));

  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _passwordFocus = FocusNode();

  bool _obscure = true;
  bool _submitted = false;

  /// 429: blok qaysi raqamga qo'yilgani — raqam o'zgarsa tugma ochiladi (blok raqam bo'yicha).
  String? _lockedPhone;
  Timer? _tick;

  /// Blok tugashiga qolgan soniyalar (0 — blok yo'q).
  int _lockLeft(AuthState auth) {
    final at = auth.retryAt;
    if (at == null || _phoneController.text != _lockedPhone) return 0;
    final left = (at.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    return left > 0 ? left : 0;
  }

  /// Blok davomida har soniyada qolgan vaqt yangilanadi; tugagach taymer to'xtaydi.
  void _startTick() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_lockLeft(context.read<AuthBloc>().state) == 0) t.cancel();
      setState(() {});
    });
  }

  void _onPhoneChanged() {
    if (_lockedPhone != null && mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _phoneController.addListener(_onPhoneChanged);
    if (widget.demo) {
      _phoneController.text = ApiConfig.demoPhone;
      _passwordController.text = ApiConfig.demoPin;
    } else {
      _loadSavedPhone();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_entry.isAnimating || _entry.isCompleted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _entry.value = 1;
    } else {
      _entry.forward();
    }
  }

  Future<void> _loadSavedPhone() async {
    final saved = await context.read<AuthBloc>().loadSavedPhone();
    if (saved != null && saved.isNotEmpty && mounted && _phoneController.text.isEmpty) {
      _phoneController.text = formatLocalPhone(cleanPhoneDigits(saved));
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _entry.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Maydonda faqat 9 ta raqam yoziladi, "+998" doimiy turadi.
  String get _fullPhone => '+998 ${_phoneController.text}';

  void _submit() {
    final auth = context.read<AuthBloc>().state;
    if (auth.isSubmitting || _lockLeft(auth) > 0) return;
    setState(() => _submitted = true);
    if (!(_formKey.currentState?.validate() ?? false)) {
      HapticFeedback.lightImpact();
      return;
    }
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(AuthLoginSubmitted(phone: _fullPhone, pin: _passwordController.text));
  }

  Future<void> _onAuthChanged(BuildContext context, AuthState state) async {
    if (state.isAuthenticated) {
      HapticFeedback.mediumImpact();
      if (mounted) widget.onSuccess();
    } else if (state.error != null) {
      HapticFeedback.heavyImpact();
      if (state.retryAt != null) {
        _lockedPhone = _phoneController.text;
        _passwordController.clear();
        _startTick();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = context.watch<AuthBloc>().state;
    final isChecking = auth.isSubmitting;
    final errorMessage = auth.error;
    final lockLeft = _lockLeft(auth);
    final validateMode = _submitted ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled;

    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (a, b) => a.status != b.status || a.errorId != b.errorId,
      listener: _onAuthChanged,
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Stack(
            children: [
              Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                  child: ContentWidth(
                    maxWidth: 440,
                    child: FadeTransition(
                      opacity: _fade,
                      child: SlideTransition(
                        position: _slide,
                        child: AutofillGroup(
                          child: Form(
                            key: _formKey,
                            autovalidateMode: validateMode,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                // Logo va sarlavha
                                Center(
                                  child: Container(
                                    width: 84,
                                    height: 84,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(22),
                                      boxShadow: [
                                        BoxShadow(color: Colors.black.withValues(alpha: 0.22), blurRadius: 18, offset: const Offset(0, 6)),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(22),
                                      child: Image.asset('assets/icon/app_icon.png', fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  'Xush kelibsiz',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.ink),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'AvtoHisob hisobingizga kirish uchun telefon raqam va parolni kiriting',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
                                ),
                                if (widget.demo) ...[
                                  const SizedBox(height: 16),
                                  const _DemoNotice(),
                                ],
                                const SizedBox(height: 28),

                                // Forma kartasi
                                Container(
                                  padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
                                  decoration: BoxDecoration(
                                    color: c.card,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: c.line),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      _FieldLabel('Telefon raqami', color: c.ink),
                                      TextFormField(
                                        key: const ValueKey('login.phone'),
                                        controller: _phoneController,
                                        keyboardType: TextInputType.phone,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [AutofillHints.telephoneNumber],
                                        inputFormatters: const [UzLocalPhoneInputFormatter()],
                                        validator: (v) => validateUzPhone((v ?? '').trim().isEmpty ? '' : '+998 $v'),
                                        enabled: !isChecking,
                                        onFieldSubmitted: (_) => _passwordFocus.requestFocus(),
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.ink, letterSpacing: 0.3),
                                        decoration: InputDecoration(
                                          hintText: '90 123 45 67',
                                          // "+998" doim ko'rinib turadi, foydalanuvchi faqat o'z raqamini yozadi.
                                          prefixIcon: Padding(
                                            padding: const EdgeInsets.only(left: 14, right: 8),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(Icons.phone_iphone_rounded, color: c.icon, size: 20),
                                                const SizedBox(width: 8),
                                                Text(
                                                  '+998',
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                    color: c.ink,
                                                    letterSpacing: 0.3,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          prefixIconConstraints: const BoxConstraints(minHeight: 48),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                      _FieldLabel('Parol', color: c.ink),
                                      TextFormField(
                                        key: const ValueKey('login.password'),
                                        controller: _passwordController,
                                        focusNode: _passwordFocus,
                                        obscureText: _obscure,
                                        keyboardType: TextInputType.number,
                                        textInputAction: TextInputAction.done,
                                        autofillHints: const [AutofillHints.password],
                                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
                                        validator: validatePassword,
                                        enabled: !isChecking,
                                        onFieldSubmitted: (_) => _submit(),
                                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.ink),
                                        decoration: InputDecoration(
                                          hintText: '4 xonali PIN',
                                          prefixIcon: Icon(Icons.lock_outline_rounded, color: c.icon, size: 20),
                                          suffixIcon: IconButton(
                                            tooltip: _obscure ? 'Parolni ko‘rsatish' : 'Parolni yashirish',
                                            icon: Icon(
                                              _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                              color: c.icon,
                                              size: 20,
                                            ),
                                            onPressed: () => setState(() => _obscure = !_obscure),
                                          ),
                                        ),
                                      ),
                                      AnimatedSize(
                                        duration: const Duration(milliseconds: 200),
                                        child: errorMessage == null
                                            ? const SizedBox(width: double.infinity)
                                            : Padding(
                                                padding: const EdgeInsets.only(top: 14),
                                                child: Column(
                                                  children: [
                                                    ToneBanner(text: errorMessage, tone: Tone.bad, icon: Icons.error_outline_rounded),
                                                    if (auth.pinLocked && lockLeft > 0)
                                                      Padding(
                                                        padding: const EdgeInsets.only(top: 8),
                                                        child: Text(
                                                          'Xavfsizlik uchun bu raqamga kirish vaqtincha to‘xtatildi va salon egasiga xabar yuborildi. '
                                                          'PIN esdan chiqqan bo‘lsa — xodimga salon egasi, egasiga administrator tiklab beradi.',
                                                          style: TextStyle(fontSize: 13, color: c.muted, height: 1.35),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                      const SizedBox(height: 20),
                                      SizedBox(
                                        height: 52,
                                        child: FilledButton(
                                          onPressed: isChecking || lockLeft > 0 ? null : _submit,
                                          style: FilledButton.styleFrom(
                                            backgroundColor: c.accent,
                                            foregroundColor: c.onAccent,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                            textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                          ),
                                          child: isChecking
                                              ? SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onAccent),
                                                )
                                              : Text(lockLeft > 0 ? 'Kirish — ${waitText(lockLeft)}dan keyin' : 'Kirish'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.shield_outlined, size: 14, color: c.muted),
                                    const SizedBox(width: 6),
                                    Text('Ma‘lumotlaringiz himoyalangan', style: TextStyle(fontSize: 12, color: c.muted)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2),
    child: Text(
      text,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color),
    ),
  );
}

/// Demo rejim ogohlantirishi: server ulanmagan, kirish ma'lumotlari shu yerda.
class _DemoNotice extends StatelessWidget {
  const _DemoNotice();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: c.line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.science_outlined, size: 18, color: c.icon),
              const SizedBox(width: 8),
              Text('Demo rejim', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.ink)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Server ulanmagan: ilova namunaviy ma‘lumot bilan ishlaydi (o‘zgarishlar ilova yopilganda saqlanmaydi).',
            style: TextStyle(fontSize: 13, height: 1.4, color: c.muted),
          ),
          const SizedBox(height: 8),
          Text('Kirish: +998 ${ApiConfig.demoPhone}   Parol: ${ApiConfig.demoPin}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.ink)),
          const SizedBox(height: 2),
          Text('Maydonlar to‘ldirilgan, «Kirish» ni bosing.', style: TextStyle(fontSize: 12.5, color: c.muted)),
        ],
      ),
    );
  }
}
