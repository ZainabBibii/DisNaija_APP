import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'booking_success_screen.dart';

class PayPalScreen extends StatelessWidget {
  final double amount;

  const PayPalScreen({super.key, required this.amount});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        title: const Text("Pay with PayPal"),
      ),
      body: Center(
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.accentBlue,
          ),
          onPressed: () async {
            await Future.delayed(const Duration(seconds: 2));
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => const BookingSuccessScreen(),
              ),
            );
          },
          child: Text("Pay ₦${amount.toStringAsFixed(2)}"),
        ),
      ),
    );
  }
}
