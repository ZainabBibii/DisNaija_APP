import 'package:flutter/material.dart';
import 'core/services/api_service.dart';
import 'core/services/payment_config.dart';
import 'routes/app_routes.dart';
import 'core/theme/app_colors.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    final gateways = await ApiService.fetchPaymentGateways();
    PaymentConfig.setGateways(gateways);
  } catch (e) {
 /// test
   }

  runApp(const AmenaApp());
}

class AmenaApp extends StatefulWidget {
  const AmenaApp({super.key});

  static AmenaAppState of(BuildContext context) {
    final state = context.findAncestorStateOfType<AmenaAppState>();
    assert(state != null, 'No AmenaApp found in context');
    return state!;
  }

  @override
  State<AmenaApp> createState() => AmenaAppState();
}

class AmenaAppState extends State<AmenaApp> {
  ThemeMode _themeMode = ThemeMode.dark;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final prefs = await SharedPreferences.getInstance();
    final isDark = prefs.getBool('isDarkMode') ?? true;

    setState(() {
      _themeMode = isDark ? ThemeMode.dark : ThemeMode.light;
      _isLoaded = true;
    });
  }

  Future<void> toggleTheme() async {
    final prefs = await SharedPreferences.getInstance();

    final isDark = _themeMode == ThemeMode.dark;

    setState(() {
      _themeMode = isDark ? ThemeMode.light : ThemeMode.dark;
    });

    await prefs.setBool('isDarkMode', !isDark);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isLoaded) {
      return const SizedBox();
    }

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Amena Hospitality',
      themeMode: _themeMode,
      theme: _buildLightTheme(),
      darkTheme: _buildDarkTheme(),
      initialRoute: AppRoutes.splash,
      routes: AppRoutes.routes,
    );
  }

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
      scaffoldBackgroundColor: AppColors.lightBackground,
    );
  }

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
      scaffoldBackgroundColor: AppColors.darkBackground,
    );
  }
}