import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';

import 'firebase_options.dart';
import 'core/services/app_update_service.dart';
import 'core/services/notification_service.dart';
import 'core/storage/local_cache_service.dart';
import 'ui/features/update/widgets/optional_update_dialog.dart';
import 'core/theme/app_theme.dart';
import 'core/network/api_client.dart';
import 'core/router/app_router.dart';

import 'data/services/auth_service.dart';
import 'data/services/shipping_service.dart';
import 'data/services/metadata_service.dart';
import 'data/services/operations_service.dart';

import 'data/repositories/auth_repository.dart';
import 'data/repositories/shipping_repository.dart';
import 'data/repositories/metadata_repository.dart';
import 'data/repositories/operations_repository.dart';

import 'ui/features/auth/cubits/auth_cubit.dart';
import 'ui/features/dashboard/cubits/dashboard_cubit.dart';
import 'ui/features/shipments/cubits/shipments_cubit.dart';
import 'ui/features/new_shipment/cubits/new_shipment_cubit.dart';
import 'ui/features/new_shipment/cubits/import_shipment_cubit.dart';
import 'ui/features/tracking/cubits/tracking_cubit.dart';
import 'ui/features/calculator/cubits/calculator_cubit.dart';
import 'ui/features/contract/cubits/contract_cubit.dart';
import 'ui/features/addresses/cubits/addresses_cubit.dart';
import 'ui/features/settings/cubits/settings_cubit.dart';
import 'ui/features/operations/cubits/receiving_cubit.dart';
import 'ui/features/operations/cubits/trips_cubit.dart';
import 'ui/features/operations/cubits/lookup_cubit.dart';
import 'ui/features/operations/cubits/delivery_cubit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable full edge-to-edge display behind status bar and navigation bar
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(AppTheme.lightOverlayStyle);

  // Initialize offline caching (Hive)
  await LocalCacheService.init();

  // Safely initialize Firebase & Push Notifications
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(const Duration(seconds: 5));
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    await NotificationService().initialize(
      onNotificationClick: (payload) {
        NotificationService().handleNotificationClick(payload);
      },
    ).timeout(const Duration(seconds: 5));
  } catch (e) {
    debugPrint('Firebase/Notification initialization skipped: $e');
  }

  // Instantiate core network client
  final apiClient = ApiClient();

  // Instantiate Services
  final authService = AuthService(apiClient: apiClient);
  final shippingService = ShippingService(apiClient: apiClient);
  final metadataService = MetadataService(apiClient: apiClient);
  final operationsService = OperationsService(apiClient: apiClient);

  // Instantiate Repositories
  final authRepository = AuthRepository(authService: authService);
  final shippingRepository = ShippingRepository(shippingService: shippingService);
  final metadataRepository = MetadataRepository(metadataService: metadataService);
  final operationsRepository = OperationsRepository(service: operationsService);

  // Instantiate Core Cubits
  final authCubit = AuthCubit(authRepository: authRepository);
  final settingsCubit = SettingsCubit();

  // Preload auth & settings
  await Future.wait([
    authCubit.initialize(),
    settingsCubit.initialize(),
  ]);
  await settingsCubit.syncFromUserLang(authCubit.state.user?.lang);

  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ApiClient>.value(value: apiClient),
        RepositoryProvider<AuthRepository>.value(value: authRepository),
        RepositoryProvider<ShippingRepository>.value(value: shippingRepository),
        RepositoryProvider<MetadataRepository>.value(value: metadataRepository),
        RepositoryProvider<OperationsRepository>.value(value: operationsRepository),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthCubit>.value(value: authCubit),
          BlocProvider<SettingsCubit>.value(value: settingsCubit),
          BlocProvider<DashboardCubit>(
            create: (_) => DashboardCubit(shippingRepository: shippingRepository),
          ),
          BlocProvider<ShipmentsCubit>(
            create: (_) => ShipmentsCubit(shippingRepository: shippingRepository),
          ),
          BlocProvider<NewShipmentCubit>(
            create: (_) => NewShipmentCubit(
              shippingRepository: shippingRepository,
              metadataRepository: metadataRepository,
            ),
          ),
          BlocProvider<ImportShipmentCubit>(
            create: (_) => ImportShipmentCubit(
              shippingRepository: shippingRepository,
              metadataRepository: metadataRepository,
            ),
          ),
          BlocProvider<TrackingCubit>(
            create: (_) => TrackingCubit(shippingRepository: shippingRepository),
          ),
          BlocProvider<CalculatorCubit>(
            create: (_) => CalculatorCubit(
              shippingRepository: shippingRepository,
              metadataRepository: metadataRepository,
            ),
          ),
          BlocProvider<ContractCubit>(
            create: (_) => ContractCubit(metadataRepository: metadataRepository),
          ),
          BlocProvider<AddressesCubit>(
            create: (_) => AddressesCubit(metadataRepository: metadataRepository),
          ),
          BlocProvider<ReceivingCubit>(
            create: (_) => ReceivingCubit(repository: operationsRepository),
          ),
          BlocProvider<TripsCubit>(
            create: (_) => TripsCubit(repository: operationsRepository),
          ),
          BlocProvider<LookupCubit>(
            create: (_) => LookupCubit(repository: operationsRepository),
          ),
          BlocProvider<DeliveryCubit>(
            create: (_) => DeliveryCubit(repository: operationsRepository),
          ),
        ],
        child: const DoneExpressApp(),
      ),
    ),
  );
}

class DoneExpressApp extends StatefulWidget {
  const DoneExpressApp({super.key});

  @override
  State<DoneExpressApp> createState() => _DoneExpressAppState();
}

class _DoneExpressAppState extends State<DoneExpressApp> with WidgetsBindingObserver {
  late final _router = createRouter(context.read<AuthCubit>());
  bool _checkingUpdate = false;
  bool _optionalUpdateShown = false;
  DateTime? _lastUpdateCheck;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _checkAppUpdate(force: true);
      final authCubit = context.read<AuthCubit>();
      if (authCubit.state.isAuthenticated && NotificationService().hasPendingPayload) {
        Future.delayed(const Duration(milliseconds: 120), () {
          NotificationService().consumePendingNotification();
        });
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkAppUpdate();
    }
  }

  Future<void> _checkAppUpdate({bool force = false}) async {
    if (_checkingUpdate || !mounted) return;
    final currentPath = _router.routerDelegate.currentConfiguration.uri.path;
    final onForceScreen = currentPath == '/force-update';
    if (!force &&
        !onForceScreen &&
        _lastUpdateCheck != null &&
        DateTime.now().difference(_lastUpdateCheck!) < const Duration(seconds: 20)) {
      return;
    }

    _checkingUpdate = true;
    try {
      final result = await AppUpdateService().checkUpdate();
      _lastUpdateCheck = DateTime.now();
      if (!mounted) return;

      if (result.isForceUpdate) {
        if (!onForceScreen) {
          _router.go('/force-update', extra: result);
        }
      } else if (onForceScreen) {
        final authCubit = context.read<AuthCubit>();
        _router.go(authCubit.state.isAuthenticated ? authCubit.state.homeRoute : '/login');
      } else if (result.isOptionalUpdate && !_optionalUpdateShown) {
        final ctx = rootNavigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          _optionalUpdateShown = true;
          OptionalUpdateDialog.show(ctx, result.config);
        }
      }
    } catch (e) {
      debugPrint('App update check error: $e');
    } finally {
      _checkingUpdate = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listenWhen: (prev, curr) =>
          (prev.user?.lang != curr.user?.lang && curr.user?.lang != null) ||
          (!prev.isAuthenticated && curr.isAuthenticated),
      listener: (context, authState) {
        if (authState.user?.lang != null) {
          context.read<SettingsCubit>().syncFromUserLang(authState.user?.lang);
        }
        if (authState.isAuthenticated && NotificationService().hasPendingPayload) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            Future.delayed(const Duration(milliseconds: 150), () {
              NotificationService().consumePendingNotification();
            });
          });
        }
      },
      child: BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, settingsState) {
          return MaterialApp.router(
            title: 'DoneExpress',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: settingsState.themeMode,
            locale: settingsState.locale,
            supportedLocales: const [
              Locale('ar'),
              Locale('en'),
            ],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              final overlayStyle = isDark
                  ? AppTheme.darkOverlayStyle
                  : AppTheme.lightOverlayStyle;
              SystemChrome.setSystemUIOverlayStyle(overlayStyle);
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: overlayStyle,
                child: child ?? const SizedBox.shrink(),
              );
            },
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
