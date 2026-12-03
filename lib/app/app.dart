import '../core/network/api_config.dart';
import '../core/widgets/top_toast.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/di/injection.dart';
import '../core/theme/app_theme.dart';
import './app_providers.dart';
import '../features/cars/presentation/bloc/inventory_bloc.dart';
import '../features/reminders/presentation/bloc/reminder_cubit.dart';
import '../features/notifications/domain/usecases/notification_usecases.dart';
import '../features/notifications/presentation/bloc/notifications_cubit.dart';
import '../features/notifications/presentation/screens/notifications_screen.dart';
import '../core/services/push_service.dart';
import '../features/sales/presentation/bloc/sales_bloc.dart';
import '../features/auth/domain/repositories/auth_repository.dart';
import '../features/auth/presentation/bloc/auth_bloc.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/splash_screen.dart';
import '../core/widgets/motion.dart';
import './home_shell.dart';

class AvtoHisobApp extends StatelessWidget {
  const AvtoHisobApp({super.key});

  @override
  Widget build(BuildContext context) {
    return AppScope(
      sl: sl,
      child: MultiBlocProvider(
        providers: [
          BlocProvider(
            create: (_) => AuthBloc(login: sl(), logout: sl(), repository: sl()),
          ),
          // Ma'lumot faqat tizimga kirgandan keyin yuklanadi (serverga token bilan so'rov).
          BlocProvider(create: (_) => InventoryBloc(sl(), deleteCar: sl())),
          BlocProvider(create: (_) => SalesBloc(sl())),
          BlocProvider(
            create: (_) => NotificationsCubit(getNotifications: sl(), markRead: sl(), markManyRead: sl()),
          ),
          BlocProvider(
            create: (_) => ReminderCubit(
              scheduler: sl(),
              settings: sl(),
              serverPushActive: () => sl.isRegistered<RegisterPushDevice>() && sl<RegisterPushDevice>().isActive,
            )..load(),
          ),
        ],
        // Sotuv yoki to'lov o'zgarsa, eslatmalar qayta rejalashtiriladi.
        child: BlocListener<SalesBloc, SalesState>(
          listenWhen: (a, b) => a.summaries != b.summaries,
          listener: (context, s) {
            final cars = context.read<InventoryBloc>().state.cars;
            final carModels = {
              for (final c in cars)
                if (c.id != null) c.id!: c.model,
            };
            context.read<ReminderCubit>().sync(s.sales, s.summaries, carModels: carModels);
            // Sotuv/to'lovdan keyin server yangi bildirishnoma yozadi — qo'ng'iroqcha soni ham yangilansin.
            // Hali yuklanmagan bo'lsa (kirishdan oldin) tegilmaydi: birinchi yuklashni ilova o'zi qiladi.
            final notifications = context.read<NotificationsCubit>();
            if (notifications.state.loadedAt != null) notifications.load(silent: true);
          },
          child: const _Lifecycle(child: _MaterialApp()),
        ),
      ),
    );
  }
}

class _MaterialApp extends StatelessWidget {
  const _MaterialApp();

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: appThemeModeNotifier,
      builder: (context, themeMode, _) {
        return MaterialApp(
          // Tepadan chiqadigan xabarlar (TopToast) shu navigator overlay'ida ko'rsatiladi.
          navigatorKey: appNavigatorKey,
          title: 'AvtoHisob',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeMode,
          // Kun/tun darhol almashadi: 200 ms davomida butun ilovani har kadrda qayta chizmaydi.
          themeAnimationDuration: Duration.zero,
          locale: const Locale('uz'),
          supportedLocales: const [Locale('uz'), Locale('ru'), Locale('en')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Katta shrift sozlamasi tartibni buzmasligi uchun chegara.
          // Faqat shrift o'lchamiga bog'lanadi: klaviatura ochilganda butun ilova qayta qurilmaydi
          // (oldin MediaQuery.of har kadrda hamma sahifani qayta chizardi — klaviatura sekin ochilardi).
          builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.3, child: child!),
          home: const _Start(),
        );
      },
    );
  }
}

/// Dastur ochilganda:
/// 1. Animatsiyali ochilish ekrani (Splash)
/// 2. PIN faqat birinchi kirishda (chiqilgan yoki ilova tozalangan bo'lsa — qayta so'raladi)
/// 3. Kirgandan keyin asosiy ish stoli (HomeShell)
class _Start extends StatefulWidget {
  const _Start();

  @override
  State<_Start> createState() => _StartState();
}

enum _Stage { splash, login, home }

class _StartState extends State<_Start> {
  _Stage _stage = _Stage.splash;
  final List<StreamSubscription<Object?>> _subs = [];

  @override
  void initState() {
    super.initState();
    final push = sl<PushService>();
    // Ilova ochiq paytida xabar keldi — ro'yxat yangilanadi.
    _subs.add(
      push.onMessage.listen((_) {
        if (mounted && _stage == _Stage.home) context.read<NotificationsCubit>().load();
      }),
    );
    // Bildirishnoma bosildi — kirgan bo'lsa, Bildirishnomalar sahifasi ochiladi.
    _subs.add(push.onOpened.listen((_) => _openNotifications()));
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  bool _pendingOpen = false;

  void _openNotifications() {
    if (_stage != _Stage.home) {
      _pendingOpen = true;
      return;
    }
    Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
  }

  /// PIN faqat birinchi kirishda: telefonda sessiya bo'lsa — to'g'ri ish stoliga.
  /// Chiqilgan yoki ilova ma'lumotlari tozalangan bo'lsa — login.
  void _afterSplash() {
    if (sl<AuthRepository>().hasSession) {
      context.read<AuthBloc>().add(const AuthSessionResumed());
      _enterHome();
    } else {
      setState(() => _stage = _Stage.login);
    }
  }

  void _enterHome() {
    if (_stage == _Stage.home) return;
    context.read<InventoryBloc>().add(const InventoryStarted());
    context.read<SalesBloc>().add(const SalesStarted());
    context.read<NotificationsCubit>().load();
    // Push tokeni serverga (POST /devices). Xato bo'lsa ilova ishlashiga ta'sir qilmaydi.
    final reminders = context.read<ReminderCubit>();
    unawaited(
      sl<RegisterPushDevice>()()
          .catchError((Object e) {
            debugPrint('Push token yuborilmadi: $e');
            return null;
          })
          .then((_) => reminders.pushChanged()),
    );
    setState(() => _stage = _Stage.home);
    if (_pendingOpen) {
      _pendingOpen = false;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openNotifications());
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = switch (_stage) {
      _Stage.splash => SplashScreen(key: const ValueKey('splash'), onDone: _afterSplash),
      _Stage.login => LoginScreen(key: const ValueKey('login'), onSuccess: _enterHome, demo: ApiConfig.isDemoBuild),
      _Stage.home => const HomeShell(key: ValueKey('home')),
    };
    // Chiqish yoki sessiya tugashi: ichki sahifalar yopilib, login ochiladi.
    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (a, b) => a.isAuthenticated && !b.isAuthenticated,
      listener: (context, _) {
        Navigator.of(context, rootNavigator: true).popUntil((r) => r.isFirst);
        context.read<NotificationsCubit>().clear();
        setState(() => _stage = _Stage.login);
      },
      child: AnimatedSwitcher(duration: Motion.of(context, const Duration(milliseconds: 350)), child: page),
    );
  }
}

/// Ilova qayta ochilganda qarz va kechikishlar yangilanadi (yangi kun boshlangan bo'lishi mumkin).
class _Lifecycle extends StatefulWidget {
  const _Lifecycle({required this.child});

  final Widget child;

  @override
  State<_Lifecycle> createState() => _LifecycleState();
}

class _LifecycleState extends State<_Lifecycle> with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Ilova ochilganda ma'lumot baribir yuklanadi — birinchi "qaytish" uni takrorlamasin.
    _lastRefresh = DateTime.now();
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Ilova ochiq turgan holda kun almashsa: "bugun", "kechikdi", kassa va oylar yangi kun bo'yicha qayta hisoblanadi.
  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = DateTime.now();
    final next = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
    _midnight = Timer(next.difference(now), () {
      _refresh();
      _scheduleMidnight();
    });
  }

  DateTime? _lastRefresh;

  /// Ilovaga qaytilganda shundan tez-tez yangilanmaydi: telefonda boshqa ilovaga o'tib-qaytish
  /// (qo'ng'iroq, SMS) har safar hamma ro'yxatni qayta yuklab, server cheklovini (daqiqasiga 100 so'rov) tugatmasin.
  /// Yozuvlardan keyin faqat o'zgargan obyekt yangilanadi; boshqa qurilmalardagi o'zgarishlar — shu oraliqda,
  /// yarim tunda va "pastga tortib yangilash" da (M-1).
  static const _resumeRefreshGap = Duration(minutes: 5);

  void _refresh() {
    if (!mounted || !context.read<AuthBloc>().state.isAuthenticated) return;
    _lastRefresh = DateTime.now();
    context.read<SalesBloc>().add(const SalesRefreshed());
    context.read<InventoryBloc>().add(const InventoryRefreshed());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final last = _lastRefresh;
      if (last == null || DateTime.now().difference(last) >= _resumeRefreshGap) _refresh();
      // Telefon uxlab qolganda taymer kechikishi mumkin — qayta rejalashtiramiz.
      _scheduleMidnight();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
