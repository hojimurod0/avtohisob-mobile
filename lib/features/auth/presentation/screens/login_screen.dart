import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/kit.dart';
import '../../../../core/widgets/responsive.dart';
import '../bloc/auth_bloc.dart';

const _phoneKey = 'auth.user_phone';

/// Oxirgi kirgan telefon raqami (login maydonini oldindan to'ldirish uchun).
Future<String?> getUserPhone() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_phoneKey);
}

/// Telefon raqamini saqlash.
Future<void> setUserPhone(String phone) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_phoneKey, phone);
}

/// O'zbekiston mobil operator kodlari (+998 dan keyingi 2 raqam).
const _uzOperatorCodes = {'20', '33', '50', '55', '71', '77', '88', '90', '91', '93', '94', '95', '97', '98', '99'};

/// Telefon raqamini tekshiradi. To'g'ri bo'lsa null, aks holda xato matni.
String? validateUzPhone(String? value) {
  final digits = cleanPhoneDigits(value ?? '');
  if (digits.isEmpty) return 'Telefon raqamini kiriting';
  if (digits.length < 9) return 'Raqam to‘liq emas: yana ${9 - digits.length} ta raqam kiriting';
  if (!_uzOperatorCodes.contains(digits.substring(0, 2))) return 'Operator kodi noto‘g‘ri (${digits.substring(0, 2)})';
  return null;
}

/// Parol (PIN) tekshiruvi: backend talabi — aynan 4 xonali raqam.
String? validatePassword(String? value) {
  final v = value ?? '';
  if (v.isEmpty) return 'Parolni kiriting';
  if (!RegExp(r'^\d{4}$').hasMatch(v)) return 'Parol 4 xonali raqam (PIN) bo‘lishi kerak';
  return null;
}

/// Kirish ekrani: telefon raqam va parol.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.onSuccess});

  final VoidCallback onSuccess;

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

  @override
  void initState() {
    super.initState();
    _loadSavedPhone();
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
    final saved = await getUserPhone();
    if (saved != null && saved.isNotEmpty && mounted && _phoneController.text.isEmpty) {
      _phoneController.text = formatLocalPhone(cleanPhoneDigits(saved));
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  /// Maydonda faqat 9 ta raqam yoziladi, "+998" doimiy turadi.
  String get _fullPhone => '+998 ${_phoneController.text}';

  void _submit() {
    if (context.read<AuthBloc>().state.isSubmitting) return;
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = context.watch<AuthBloc>().state;
    final isChecking = auth.isSubmitting;
    final errorMessage = auth.error;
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
                                      child: Image.asset('assets/icon/logo.png', fit: BoxFit.cover, filterQuality: FilterQuality.medium),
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
                                  'AvtoSavdo hisobingizga kirish uchun telefon raqam va parolni kiriting',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 14, height: 1.4, color: c.muted),
                                ),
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
                                                child: ToneBanner(text: errorMessage, tone: Tone.bad, icon: Icons.error_outline_rounded),
                                              ),
                                      ),
                                      const SizedBox(height: 20),
                                      SizedBox(
                                        height: 52,
                                        child: FilledButton(
                                          onPressed: isChecking ? null : _submit,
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
                                              : const Text('Kirish'),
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
                                    Text('Ma’lumotlaringiz himoyalangan', style: TextStyle(fontSize: 12, color: c.muted)),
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
