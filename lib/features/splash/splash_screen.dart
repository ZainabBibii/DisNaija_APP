import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/services/auth_service.dart';
import '../../routes/app_routes.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final PageController _controller = PageController();
  int _currentIndex = 0;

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

  @override
  void initState() {
    super.initState();
  }

  Future<void> _redirectUser() async {
    final user = await AuthService.getUser();

    if (!mounted) return;

    // 🔥 If NOT logged in → go to Home
    if (user == null) {
      Navigator.pushReplacementNamed(context, AppRoutes.home);
      return;
    }

    int role = int.tryParse(user["role"].toString().trim()) ?? 0;

    if (role == 3) {
      Navigator.pushReplacementNamed(context, AppRoutes.agentHome);
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.home);
    }
  }

  Future<void> _completeSplash() async {
    await _requestLocationPermission();
    await _requestStoragePermission();
    await _redirectUser();
  }

  Future<void> _requestStoragePermission() async {
    if (await Permission.photos.isDenied) {
      await Permission.photos.request();
    }

    if (await Permission.videos.isDenied) {
      await Permission.videos.request();
    }

    if (await Permission.audio.isDenied) {
      await Permission.audio.request();
    }
  }

  Future<void> _requestLocationPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      await openAppSettings();
      return;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // ================= COLORED TITLE =================
  Widget _buildTitle(BuildContext context, int index) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final baseStyle = theme.textTheme.headlineMedium?.copyWith(
      fontWeight: FontWeight.bold,
      color: colors.onSurface,
      height: 1.3,
    );

    switch (index) {
      case 0:
        return RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: baseStyle,
            children: [
              const TextSpan(
                  text: "Redefining your ",
                  style: TextStyle(color: Colors.white)),
              TextSpan(
                text: "Hotel Reservation",
                style: TextStyle(color: Color(0xFF0BBAF9)),
              ),
              const TextSpan(
                  text: " Experience", style: TextStyle(color: Colors.white)),
            ],
          ),
        );

      case 1:
        return RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: baseStyle,
            children: [
              const TextSpan(
                  text: "Bringing your ",
                  style: TextStyle(color: Colors.white)),
              TextSpan(
                text: "hotel",
                style: TextStyle(color: Color(0xFF0BBAF9)),
              ),
              const TextSpan(
                  text: " of your dreams",
                  style: TextStyle(color: Colors.white)),
            ],
          ),
        );

      case 2:
        return RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: baseStyle,
            children: [
              const TextSpan(
                  text: "An app with great ",
                  style: TextStyle(color: Colors.white)),
              TextSpan(
                text: "user experience",
                style: TextStyle(color: Color(0xFF0BBAF9)),
              ),
            ],
          ),
        );

      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              "assets/images/bg.jpg",
              fit: BoxFit.cover,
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
                      setState(() => _currentIndex = index);
                    },
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            _buildTitle(context, index),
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
                      width: _currentIndex == index ? 16 : 8,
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
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: PrimaryButton(
                    title: _currentIndex == _slides.length - 1
                        ? "Get Started"
                        : "Next",
                    onPressed: () {
                      if (_currentIndex < _slides.length - 1) {
                        _controller.nextPage(
                          duration: const Duration(milliseconds: 400),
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
