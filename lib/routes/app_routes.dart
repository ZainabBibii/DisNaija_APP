import 'package:flutter/material.dart';

import '../features/splash/splash_screen.dart';
import '../features/home/home_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/agent/agent_home_screen.dart';

class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String home = '/home';
 static const String agentHome = '/agentHome';
  static const String settings = '/settings';

  static final Map<String, WidgetBuilder> routes = {
    splash: (context) => const SplashScreen(),
    login: (context) => const LoginScreen(),
    home: (context) => const HomeScreen(),
    agentHome: (context) => const AgentHomeScreen(),
    settings: (context) => const SettingsScreen(),
  };
}