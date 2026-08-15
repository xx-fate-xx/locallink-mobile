import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'app/app.dart';
import 'app/settings/app_settings_service.dart';
import 'dart:ui' show PlatformDispatcher;
import 'package:firebase_core/firebase_core.dart';
import 'app/di/injection.dart';
import 'core/utils/logger.dart';
import 'firebase_options.dart';
import 'features/notifications/data/services/fcm_service.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/currency/presentation/bloc/currency_bloc.dart';
import 'features/currency/presentation/bloc/currency_event.dart';
import 'features/currency/presentation/cubit/currency_cubit.dart';

/// Точка входа в приложение
void main() async {
  // Обеспечиваем инициализацию Flutter bindings
  WidgetsFlutterBinding.ensureInitialized();
  // Google Maps renderer is initialized lazily on first map screen open
  // (see _configureGoogleMapsAndroidBackend called from MapContainer)
  // to avoid blocking the main thread before runApp().

  // Инициализация локалей для DateFormat
  // Язык определяется по системному языку устройства (ru/uz/en, иначе en)
  try {
    final resolvedLocale = AppSettingsService.resolveSystemLanguage();
    await initializeDateFormatting(resolvedLocale);
    Intl.defaultLocale = resolvedLocale;
  } catch (e, stackTrace) {
    AppLogger.w('⚠️ Failed to initialize intl locale data: $e');
    AppLogger.e('❌ Intl init stack', e, stackTrace);
  }

  // ═══════════════════════════════════════════════════════════════
  //                      SYSTEM UI SETUP
  // ═══════════════════════════════════════════════════════════════

  // Настройка ориентации экрана (только портретный режим)
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Настройка цвета системных элементов (status bar, navigation bar)
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // ═══════════════════════════════════════════════════════════════
  //                      HIVE SETUP (before DI)
  // ═══════════════════════════════════════════════════════════════

  try {
    await Hive.initFlutter();
    // Регистрация адаптеров
    // Hive.registerAdapter(MessageAdapter());
    AppLogger.i('✅ Hive initialized successfully');
  } catch (e, stackTrace) {
    AppLogger.e('❌ Failed to initialize Hive', e, stackTrace);
  }

  // ═══════════════════════════════════════════════════════════════
  //                   DEPENDENCY INJECTION
  // ═══════════════════════════════════════════════════════════════

  try {
    await configureDependencies();
    AppLogger.i('✅ Dependencies configured successfully');
  } catch (e, stackTrace) {
    AppLogger.e('❌ Failed to configure dependencies', e, stackTrace);
    // Можно показать error screen или попробовать переинициализировать
  }

  // LocationService intentionally initializes lazily on first map usage.
  // This keeps hot-restart startup path light and reduces ANR risk.

  // ═══════════════════════════════════════════════════════════════
  //                      FIREBASE SETUP
  // ═══════════════════════════════════════════════════════════════

  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    AppLogger.i('✅ Firebase initialized successfully');
    await getIt<FcmService>().initialize();
  } on FirebaseException catch (e) {
    if (e.code == 'duplicate-app') {
      // Already initialized natively (e.g. after hot restart) — safe to continue
      AppLogger.i('✅ Firebase already initialized, continuing');
      await getIt<FcmService>().initialize();
    } else {
      AppLogger.e('❌ Failed to initialize Firebase', e, StackTrace.current);
    }
  } catch (e, stackTrace) {
    AppLogger.e('❌ Failed to initialize Firebase', e, stackTrace);
  }

  // ═══════════════════════════════════════════════════════════════
  //                      ERROR HANDLING
  // ═══════════════════════════════════════════════════════════════

  // Глобальный обработчик ошибок Flutter
  FlutterError.onError = (FlutterErrorDetails details) {
    final exception = details.exception;
    final exceptionStr = exception.toString();

    // Suppress transient network image load errors — CachedNetworkImage routes
    // these through FlutterError, but they are already handled by errorWidget.
    // "Connection closed while receiving data" happens on dev server / unstable
    // network and does not indicate a real app bug.
    final isNetworkImageError =
        details.library == 'image resource service' ||
        (exceptionStr.contains('ClientException') &&
            exceptionStr.contains('Connection closed'));
    if (isNetworkImageError) {
      // Log at debug level only — not an app error.
      AppLogger.d('⚠️ Image load failed (network): $exceptionStr');
      return;
    }

    AppLogger.e('❌ Flutter Error', details.exception, details.stack);
    // TODO: Отправка ошибок в Crashlytics или Sentry
  };

  // Глобальный обработчик необработанных ошибок
  PlatformDispatcher.instance.onError = (error, stack) {
    // Suppress known camera_android_camerax bug: releaseSurfaceProvider() is
    // called by CameraController.dispose() even when CameraPreview was never
    // rendered, so flutterSurfaceProducer was never initialised on the native
    // side. This is a plugin-level bug; the error is harmless.
    if (error is PlatformException &&
        (error.message?.contains('releaseFlutterSurfaceTexture') == true ||
            error.message?.contains('flutterSurfaceProducer') == true)) {
      return true;
    }
    AppLogger.e('❌ Unhandled Error', error, stack);
    // TODO: Отправка ошибок в Crashlytics или Sentry
    return true;
  };

  // ═══════════════════════════════════════════════════════════════
  //                      RUN APP
  // ═══════════════════════════════════════════════════════════════

  // Increase Flutter's in-memory image cache to reduce LRU eviction on the
  // map screen where many marker cover images may be loaded simultaneously.
  PaintingBinding.instance.imageCache.maximumSizeBytes =
      256 * 1024 * 1024; // 256 MB
  PaintingBinding.instance.imageCache.maximumSize = 3000; // max entries

  // Eagerly initialize DefaultCacheManager's SQLite store so the first batch
  // of images in a chat does not race against DB setup and fail.
  DefaultCacheManager().store.retrieveCacheData('_warmup_').catchError((_) {});

  AppLogger.i('🚀 Starting LocalLink app...');

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>(create: (_) => getIt<AuthBloc>()),
        BlocProvider<CurrencyBloc>(
          create: (_) => getIt<CurrencyBloc>()..add(const FetchRatesEvent()),
        ),
        BlocProvider<CurrencyCubit>(create: (_) => getIt<CurrencyCubit>()),
      ],
      child: const MyApp(),
    ),
  );
}
