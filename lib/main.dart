// ignore_for_file: empty_catches

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/services/api_service.dart';
import 'core/services/payment_config.dart';
import 'core/services/connectivity_service.dart';
import 'core/services/sync_service.dart';
import 'core/services/local_storage_service.dart';

import 'routes/app_routes.dart';
import 'core/theme/app_colors.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  /// =====================================================
  /// RUN APP IMMEDIATELY
  /// =====================================================

  runApp(
    const AmenaApp(),
  );

  /// =====================================================
  /// BACKGROUND INITIALIZATION
  /// =====================================================

  Future.microtask(() async {
    try {
      /// ===============================================
      /// LOCAL STORAGE
      /// ===============================================

      await LocalStorageService.init();

      /// ===============================================
      /// CONNECTIVITY
      /// ===============================================

      await ConnectivityService.initialize();

      /// ===============================================
      /// AUTO SYNC
      /// ===============================================

      SyncService.initialize();

      /// ===============================================
      /// INTERNET CHECK
      /// ===============================================

      final online = await ConnectivityService.checkInternet();

      /// ===============================================
      /// FETCH RATE CHART
      /// ===============================================

      if (online) {
        unawaited(
          ApiService.fetchRateChart(),
        );
      }

      /// ===============================================
      /// INITIAL FULL SYNC
      /// ===============================================

      if (online) {
        unawaited(
          SyncService.startFullSync(),
        );
      }

      /// ===============================================
      /// PAYMENT GATEWAYS
      /// ===============================================

      if (online) {
        final gateways =
            await ApiService.fetchPaymentGateways();

        PaymentConfig.setGateways(
          gateways,
        );
      }
    } catch (e) {}
  });
}

class AmenaApp extends StatefulWidget {
  const AmenaApp({
    super.key,
  });

  static AmenaAppState of(
    BuildContext context,
  ) {
    final state =
        context.findAncestorStateOfType<AmenaAppState>();

    assert(
      state != null,
      'No AmenaApp found in context',
    );

    return state!;
  }

  @override
  State<AmenaApp> createState() => AmenaAppState();
}

class AmenaAppState extends State<AmenaApp> {
  /// =====================================================
  /// THEME
  /// =====================================================

  ThemeMode _themeMode = ThemeMode.dark;

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    _loadTheme();
  }

  /// =====================================================
  /// LOAD THEME
  /// =====================================================

  Future<void> _loadTheme() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      final isDark =
          prefs.getBool(
            'isDarkMode',
          ) ??
          true;

      if (!mounted) {
        return;
      }

      setState(() {
        _themeMode =
            isDark
                ? ThemeMode.dark
                : ThemeMode.light;
      });
    } catch (e) {}
  }

  /// =====================================================
  /// TOGGLE THEME
  /// =====================================================

  Future<void> toggleTheme() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      final isDark =
          _themeMode == ThemeMode.dark;

      if (!mounted) {
        return;
      }

      setState(() {
        _themeMode =
            isDark
                ? ThemeMode.light
                : ThemeMode.dark;
      });

      await prefs.setBool(
        'isDarkMode',
        !isDark,
      );
    } catch (e) {}
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'DisNaija App',

      themeMode: _themeMode,

      theme: _buildLightTheme(),

      darkTheme: _buildDarkTheme(),

      initialRoute: AppRoutes.splash,

      routes: AppRoutes.routes,
    );
  }

  /// =====================================================
  /// LIGHT THEME
  /// =====================================================

  ThemeData _buildLightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.brandPrimary,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,

      brightness: Brightness.light,

      fontFamily: 'Roboto',

      colorScheme: colorScheme,

      scaffoldBackgroundColor:
          AppColors.lightBackground,
    );
  }

  /// =====================================================
  /// DARK THEME
  /// =====================================================

  ThemeData _buildDarkTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.brandPrimary,
      brightness: Brightness.dark,
    );

    return ThemeData(
      useMaterial3: true,

      brightness: Brightness.dark,

      fontFamily: 'Roboto',

      colorScheme: colorScheme,

      scaffoldBackgroundColor:
          AppColors.darkBackground,
    );
  }
}