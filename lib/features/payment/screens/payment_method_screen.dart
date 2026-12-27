import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import 'booking_confirmation_sheet.dart';

class PaymentMethodScreen extends StatefulWidget {
  final Map service;
  final Map room;

  const PaymentMethodScreen({
    super.key,
    required this.service,
    required this.room,
  });

  @override
  State<PaymentMethodScreen> createState() =>
      _PaymentMethodScreenState();
}

class _PaymentMethodScreenState
    extends State<PaymentMethodScreen> {

  List<Map<String, dynamic>> gateways = [];
  Map<String, dynamic>? selectedGateway;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadGateways();
  }

  Future<void> _loadGateways() async {
    try {
      final data =
          await ApiService.fetchPaymentGateways();

      if (!mounted) return;
      setState(() {
        gateways =
            List<Map<String, dynamic>>.from(data);
        if (gateways.isNotEmpty) {
          selectedGateway = gateways.first;
        }
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [

              /// Back Button
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child:  CircleAvatar(
                  backgroundColor:
                      AppColors.accentBlue,
                  child: Icon(Icons.arrow_back,
                      color: Theme.of(context).colorScheme.onSurface),
                ),
              ),

              const SizedBox(height: 30),

               Text(
                "Payment Method",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

               Text(
                "Choose a payment gateway",
                style:
                    TextStyle(color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5)),
              ),

              const SizedBox(height: 30),

              /// Loading
              if (isLoading)
                const Expanded(
                  child: Center(
                    child:
                        CircularProgressIndicator(),
                  ),
                )

              /// Gateways
              else
                Expanded(
                  child: ListView.separated(
                    itemCount: gateways.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: 15),
                    itemBuilder: (_, index) {
                      final gateway =
                          gateways[index];

                      final isSelected =
                          selectedGateway?["id"] ==
                              gateway["id"];

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            selectedGateway =
                                gateway;
                          });
                        },
                        child: AnimatedContainer(
                          duration:
                              const Duration(
                                  milliseconds: 200),
                          padding:
                              const EdgeInsets.all(
                                  18),
                          decoration:
                              BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius:
                                BorderRadius
                                    .circular(18),
                            border: Border.all(
                              color: isSelected
                                  ? AppColors
                                      .accentBlue
                                  : Colors
                                      .transparent,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [

                              Icon(
                                _getIcon(gateway[
                                    "gateway"]),
                                color: AppColors
                                    .accentBlue,
                                size: 28,
                              ),

                              const SizedBox(
                                  width: 15),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [
                                    Text(
                                      gateway[
                                              "gateway"]
                                          .toString()
                                          .toUpperCase(),
                                      style:
                                           TextStyle(
                                        color: Theme.of(context).colorScheme.onSurface,
                                        fontWeight:
                                            FontWeight
                                                .w600,
                                        fontSize:
                                            15,
                                      ),
                                    ),
                                    const SizedBox(
                                        height: 4),
                                    Text(
                                      _gatewaySubtitle(gateway["gateway"]),
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.65),
                                        fontSize: 12,
                                      ),
                                    ),
                                    if (!_isLive(gateway["environment"])) ...[
                                      const SizedBox(height: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.orange
                                              .withValues(alpha: 0.15),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          "Test mode – no real charge",
                                          style: TextStyle(
                                            color: Colors.orange,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                              Icon(
                                isSelected
                                    ? Icons
                                        .radio_button_checked
                                    : Icons
                                        .radio_button_off,
                                color: isSelected
                                    ? AppColors
                                        .accentBlue
                                    : Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.35),
                              )
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),

              /// Proceed Button
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style:
                      ElevatedButton.styleFrom(
                    backgroundColor:
                        AppColors.accentBlue,
                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(
                              30),
                    ),
                  ),
                  onPressed:
                      selectedGateway == null
                          ? null
                          : _openBookingSheet,
                  child:  Text(
                    "Proceed →",
                    style: TextStyle(
                      fontWeight:
                          FontWeight.w600,
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isLive(dynamic env) {
    final e = (env ?? "").toString().toLowerCase();
    return e == "live" || e == "production" || e == "prod";
  }

  String _gatewaySubtitle(dynamic name) {
    switch ((name ?? "").toString().toLowerCase()) {
      case "paystack":
        return "Card, bank transfer or USSD";
      case "flutterwave":
        return "Card, bank transfer, USSD or mobile money";
      case "stripe":
        return "Debit or credit card";
      case "paypal":
        return "PayPal balance or linked card";
      default:
        return "Secure online payment";
    }
  }

  void _openBookingSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
       backgroundColor: Theme.of(context).colorScheme.onSurface,
      builder: (_) =>
          BookingConfirmationSheet(
        service: widget.service,
        room: widget.room,
        paymentMethod:
            selectedGateway!["gateway"],
        gatewayData: selectedGateway!,
      ),
    );
  }

  IconData _getIcon(String name) {
    switch (name) {
      case "paystack":
        return Icons.credit_card;
      case "stripe":
        return Icons.payment;
      case "flutterwave":
        return Icons.flash_on;
      case "PayPal":
        return Icons.flash_on;
      default:
        return Icons.account_balance_wallet;
    }
  }
}