import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/services/api_service.dart';
import 'payment_success_screen.dart';

/// Shows the gateway checkout page. When the gateway sends the guest back to
/// dis-naija.com/success the server verifies the payment with the gateway
/// before the booking is confirmed.
class PaymentWebView extends StatefulWidget {
  final String url;
  final String bookingReference;
  final Map bookingData;
  final Map service;
  final Map room;

  const PaymentWebView({
    super.key,
    required this.url,
    required this.bookingReference,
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
  bool _verifying = false;
  bool _handled = false;

  static bool _isOurPage(String url, String path) {
    final uri = Uri.tryParse(url);
    if (uri == null) return false;
    return uri.host.endsWith("dis-naija.com") &&
        (uri.path == path || uri.path == "$path.php" || uri.path.startsWith("$path/"));
  }

  @override
  void initState() {
    super.initState();

    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => isLoading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => isLoading = false);
          },
          onNavigationRequest: (request) {
            if (_isOurPage(request.url, "/success")) {
              _verify();
              return NavigationDecision.prevent;
            }
            if (_isOurPage(request.url, "/cancel")) {
              _cancelled();
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  Future<bool> _confirmLeave() async {
    if (_handled) return true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Leave payment?"),
        content: const Text(
          "If you already paid, tap \"Check payment\" so we can confirm your booking.",
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("Stay")),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx, false);
              _verify();
            },
            child: const Text("Check payment"),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text("Leave")),
        ],
      ),
    );
    return leave == true;
  }

  void _cancelled() {
    if (_handled) return;
    _handled = true;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Payment cancelled. Your room was not booked.")),
    );
    Navigator.pop(context);
  }

  Future<void> _verify() async {
    if (_verifying || _handled) return;
    setState(() => _verifying = true);

    final messenger = ScaffoldMessenger.of(context);

    try {
      final response = await ApiService.verifyPayment(bookingReference: widget.bookingReference);
      final data = response["data"] is Map ? Map<String, dynamic>.from(response["data"]) : <String, dynamic>{};
      final state = data["state"]?.toString() ?? (response["status"] == true ? "pending" : "failed");

      if (!mounted) return;

      if (state == "confirmed" || state == "pending") {
        _handled = true;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentSuccessScreen(
              bookingData: {
                ...widget.bookingData,
                "booking_reference": data["booking_reference"] ?? widget.bookingReference,
                if (data["total_amount"] != null) "total_amount": data["total_amount"],
                "state": state,
                "message": response["message"],
              },
              service: widget.service,
              room: widget.room,
            ),
          ),
        );
        return;
      }

      setState(() => _verifying = false);
      _handled = true;
      messenger.showSnackBar(SnackBar(
        content: Text(response["message"]?.toString() ?? "The payment was not completed."),
      ));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _verifying = false);
      messenger.showSnackBar(SnackBar(
        content: Text(
          "Could not confirm the payment yet (reference ${widget.bookingReference}). Check your connection and tap \"Check payment\".",
        ),
        duration: const Duration(seconds: 6),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmLeave() && mounted) {
          _handled = true;
          navigator.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Secure Payment"),
          centerTitle: true,
          actions: [
            TextButton(
              onPressed: _verifying ? null : _verify,
              child: const Text("Check payment"),
            ),
          ],
        ),
        body: Stack(
          children: [
            WebViewWidget(controller: controller),
            if (isLoading || _verifying)
              Container(
                color: Colors.white.withValues(alpha: 0.8),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      if (_verifying) ...[
                        const SizedBox(height: 12),
                        const Text("Confirming your payment…"),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
