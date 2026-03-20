import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'payment_success_screen.dart';
import '../../../core/services/api_service.dart';

class PaymentWebView extends StatefulWidget {
  final String url;
  final Map bookingData;
  final Map service;
  final Map room;

  const PaymentWebView({
    super.key,
    required this.url,
    required this.bookingData,
    required this.service,
    required this.room,
  });

  @override
  State<PaymentWebView> createState() => _PaymentWebViewState();
}

class _PaymentWebViewState extends State<PaymentWebView> {
  late final WebViewController controller;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) {
            setState(() => isLoading = true);
          },
          onPageFinished: (url) {
            setState(() => isLoading = false);
          },
          onNavigationRequest: (request) {
            final url = request.url;
            debugPrint("🌍 Navigating to: $url");
            if (url.contains("/success")) {
              _handleSuccessfulPayment();
              return NavigationDecision.prevent;
            }

            /// ❌ CANCEL REDIRECT
            if (url.contains("/cancel")) {
              Navigator.pop(context);
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
          onWebResourceError: (error) {
            debugPrint("❌ WebView Error: ${error.description}");
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Secure Payment"),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: controller),

          /// 🔄 LOADING INDICATOR
          if (isLoading)
            Container(
              color: Colors.white.withValues(alpha: 0.8),
              child: const Center(
                child: CircularProgressIndicator(),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _handleSuccessfulPayment() async {
    try {
      final response = await ApiService.verifyPayment(
        serviceId: widget.service["id"],
        roomCategoryId: widget.room["id"],
        checkIn: widget.bookingData["check_in"],
        checkOut: widget.bookingData["check_out"],
        guests: widget.bookingData["guests"],
        totalAmount: widget.bookingData["total_amount"],
      );

      if (response["status"] != true) {
        throw Exception(response["message"]);
      }

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentSuccessScreen(
            bookingData: {
              ...widget.bookingData,
              "booking_reference": response["data"]["booking_reference"],
            },
            service: widget.service,
            room: widget.room,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Payment verification failed")),
      );

      Navigator.pop(context);
    }
  }
}
