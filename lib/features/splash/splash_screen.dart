// ignore_for_file: empty_catches

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/widgets/primary_button.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/services/local_storage_service.dart';

import '../../routes/app_routes.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final PageController _controller = PageController();

  int _currentIndex = 0;

  bool _loading = false;

  /// The welcome slides show only on first launch.
  static const _seenKey = "onboarding_seen";
  bool _deciding = true;

  final List<Map<String, String>> _slides = const [
    {
      "description":
          "Discover verified hospitality services nationwide with trusted ratings.",
    },
    {
      "description":
          "Explore premium hotels, restaurants, lounges and event centers near you.",
    },
    {
      "description":
          "Seamless bookings, trusted reviews and secure payments in one place.",
    },
  ];

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      _prepareOfflineData();
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_seenKey) == true) {
        await _redirectUser();
        return;
      }
      if (mounted) setState(() => _deciding = false);
    });
  }

  /// =====================================================
  /// PREPARE OFFLINE DATA
  /// =====================================================

  Future<void> _prepareOfflineData() async {
    try {
      final online = await ConnectivityService.checkInternet();

      if (online) {
        Future.microtask(() async {
          await SyncService.startFullSync();
        });
      }

      LocalStorageService.getDashboard();
      LocalStorageService.getServices();
      LocalStorageService.getCategories();
      LocalStorageService.getProfile();
      LocalStorageService.getStates();
      LocalStorageService.getOfflineServices();
    } catch (e) {}
  }

  /// =====================================================
  /// REDIRECT USER
  /// =====================================================

  Future<void> _redirectUser() async {
    try {
      final user = await AuthService.getUser();

      if (!mounted) {
        return;
      }

      if (user == null) {
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.home,
        );

        return;
      }

      final role = int.tryParse(
            user["role"].toString().trim(),
          ) ??
          0;

      if (role == 3) {
        Navigator.pushReplacementNamed(
          context,
          AppRoutes.agentHome,
        );

        return;
      }

      Navigator.pushReplacementNamed(
        context,
        AppRoutes.home,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      Navigator.pushReplacementNamed(
        context,
        AppRoutes.home,
      );
    }
  }

  /// =====================================================
  /// COMPLETE SPLASH
  /// =====================================================

  Future<void> _completeSplash() async {
    if (_loading) {
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      await _requestLocationPermission();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seenKey, true);

      await _redirectUser();
    } catch (e) {
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  /// =====================================================
  /// LOCATION PERMISSION
  /// =====================================================

  Future<void> _requestLocationPermission() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
    } catch (e) {}
  }

  /// =====================================================
  /// DISPOSE
  /// =====================================================

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// =====================================================
  /// TITLE
  /// =====================================================

  Widget _buildTitle(
    BuildContext context,
    int index,
  ) {
    final theme = Theme.of(context);

    final baseStyle = theme.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.bold,
      color: Colors.white,
      height: 1.3,
    );

    switch (index) {
      case 0:
        return RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: baseStyle,
            children: const [
              TextSpan(text: "Redefining your "),
              TextSpan(
                text: "Hotel Reservation",
                style: TextStyle(
                  color: Color(0xFF0BBAF9),
                ),
              ),
              TextSpan(text: " Experience"),
            ],
          ),
        );

      case 1:
        return RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: baseStyle,
            children: const [
              TextSpan(text: "Bringing your "),
              TextSpan(
                text: "hotel",
                style: TextStyle(
                  color: Color(0xFF0BBAF9),
                ),
              ),
              TextSpan(text: " of your dreams"),
            ],
          ),
        );

      case 2:
        return RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: baseStyle,
            children: const [
              TextSpan(text: "An app with great "),
              TextSpan(
                text: "user experience",
                style: TextStyle(
                  color: Color(0xFF0BBAF9),
                ),
              ),
            ],
          ),
        );

      default:
        return const SizedBox();
    }
  }

  /// =====================================================
  /// UI
  /// =====================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    final theme = Theme.of(context);

    if (_deciding) {
      return const Scaffold(
        backgroundColor: Color(0xFF1C1F26),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF0BBAF9)),
        ),
      );
    }

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              "assets/images/bg.webp",
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
            ),
          ),
          Container(
            color: Colors.black.withValues(
              alpha: 0.45,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentIndex = index;
                      });
                    },
                    itemBuilder: (
                      context,
                      index,
                    ) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _buildTitle(
                              context,
                              index,
                            ),
                            const SizedBox(height: 20),
                            Text(
                              _slides[index]["description"]!,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 40),
                          ],
                        ),
                      );
                    },
                  ),
                ),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    _slides.length,
                    (index) => AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _currentIndex == index ? 18 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _currentIndex == index
                            ? const Color(0xFF0BBAF9)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 30),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 28,
                  ),
                  child: PrimaryButton(
                    title: _loading
                        ? "Loading..."
                        : _currentIndex == _slides.length - 1
                            ? "Get Started"
                            : "Next",
                    onPressed: _loading
                        ? null
                        : () {
                            if (_currentIndex < _slides.length - 1) {
                              _controller.nextPage(
                                duration: const Duration(
                                  milliseconds: 400,
                                ),
                                curve: Curves.easeInOut,
                              );
                            } else {
                              _completeSplash();
                            }
                          },
                  ),
                ),

                const SizedBox(height: 40),
              ],
            ),
          ),
        ],
      ),
    );
  }
}