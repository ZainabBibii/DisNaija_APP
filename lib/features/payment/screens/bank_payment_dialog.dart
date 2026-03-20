import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class BankPaymentDialog extends StatelessWidget {
  final double amount;
  final Function onSuccess;

  const BankPaymentDialog({
    super.key,
    required this.amount,
    required this.onSuccess,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF1C1C1C),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(25),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [

            const Text(
              "Pay with Bank",
              style: TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 15),

            const Text(
              "Account Number: 0236777858\nBank: GT Bank",
              style:
                  TextStyle(color: Colors.white70),
            ),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style:
                    ElevatedButton.styleFrom(
                  backgroundColor:
                      AppColors.accentBlue,
                  shape:
                      RoundedRectangleBorder(
                    borderRadius:
                        BorderRadius.circular(25),
                  ),
                ),
                onPressed: () async {
                  await Future.delayed(
                      const Duration(seconds: 2));
                  onSuccess();
                },
                child: Text(
                    "Confirm ₦${amount.toStringAsFixed(2)}"),
              ),
            )
          ],
        ),
      ),
    );
  }
}