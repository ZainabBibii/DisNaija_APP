import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import 'payment_webview.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';

class BookingConfirmationSheet extends StatefulWidget {
  final Map service;
  final Map room;
  final String paymentMethod;
  final Map gatewayData;

  const BookingConfirmationSheet({
    super.key,
    required this.service,
    required this.room,
    required this.paymentMethod,
    required this.gatewayData,
  });

  @override
  State<BookingConfirmationSheet> createState() =>
      _BookingConfirmationSheetState();
}

class _BookingConfirmationSheetState extends State<BookingConfirmationSheet> {
  final TextEditingController nameController = TextEditingController();

  DateTime? checkIn;
  DateTime? checkOut;
  int adults = 2;
  int children = 0;
  bool _isProcessing = false;

  String? selectedRoomType;

  @override
  void initState() {
    super.initState();
    selectedRoomType = widget.room["name"]?.toString();
  }

  /// ---------------------------
  /// TOTAL CALCULATION
  /// ---------------------------
  double get _totalAmount {
    double price = double.tryParse(widget.room["price"].toString()) ?? 0;

    int nights = 1;

    if (checkIn != null && checkOut != null) {
      nights = checkOut!.difference(checkIn!).inDays;

      if (nights <= 0) nights = 1;
    }

    return price * nights * adults;
  }

  Future<void> _startPayment() async {
    if (nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter guest name")),
      );
      return;
    }

    if (checkIn == null || checkOut == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select dates")),
      );
      return;
    }

    setState(() => _isProcessing = true);

    await _handlePayment(_totalAmount);

    setState(() => _isProcessing = false);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 25,
        bottom: MediaQuery.of(context).viewInsets.bottom + 25,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(30),
        ),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 5),
            Text(
              "Booking Confirmation",
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 25),

            /// ---------------------------
            /// SELECTED ROOM INFO
            /// ---------------------------
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  /// Room Image
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      "https://dis-naija.com${widget.room["room_image"]}",
                      height: 70,
                      width: 90,
                      fit: BoxFit.cover,
                    ),
                  ),

                  const SizedBox(width: 14),

                  /// Room Details
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.room["room_name"] ?? "",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          "₦${widget.room["price"]} / night",
                          style: const TextStyle(
                            color: AppColors.accentBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 25),

            /// Guest Name
            _inputField(
              label: "Guest name",
              controller: nameController,
              hint: "Type customer card name",
            ),

            const SizedBox(height: 20),

            /// Dates Row
            Row(
              children: [
                Expanded(child: _datePicker(true)),
                const SizedBox(width: 12),
                Expanded(child: _datePicker(false)),
              ],
            ),

            const SizedBox(height: 20),

            /// Adult / Children
            Row(
              children: [
                Expanded(child: _guestDropdown("Adult", true)),
                const SizedBox(width: 12),
                Expanded(child: _guestDropdown("Children", false)),
              ],
            ),

            const SizedBox(height: 30),

            /// Payment Button
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentBlue,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: _isProcessing ? null : _startPayment,
                child: _isProcessing
                    ? const CircularProgressIndicator(
                        color: Colors.white,
                      )
                    : Text(
                        "Make Payment ₦${_totalAmount.toStringAsFixed(2)}",
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// ---------------------------
  /// INPUT FIELD
  /// ---------------------------
  Widget _inputField({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  /// ---------------------------
  /// DATE PICKER
  /// ---------------------------
  Widget _datePicker(bool isCheckIn) {
    final label = isCheckIn ? "Check in" : "Check out";
    final selectedDate = isCheckIn ? checkIn : checkOut;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.now(),
              firstDate: DateTime.now(),
              lastDate: DateTime(2030),
            );

            if (picked != null) {
              setState(() {
                if (isCheckIn) {
                  checkIn = picked;
                } else {
                  checkOut = picked;
                }
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  selectedDate != null
                      ? selectedDate.toString().split(" ")[0]
                      : "Select date",
                ),
                const Icon(Icons.calendar_today, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// ---------------------------
  /// GUEST DROPDOWN
  /// ---------------------------
  Widget _guestDropdown(String label, bool isAdult) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          initialValue: isAdult ? adults : children,
          decoration: InputDecoration(
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
          items: List.generate(
            10,
            (index) => DropdownMenuItem(
              value: index,
              child: Text(index.toString()),
            ),
          ),
          onChanged: (value) {
            setState(() {
              if (isAdult) {
                adults = value ?? 1;
              } else {
                children = value ?? 0;
              }
            });
          },
        ),
      ],
    );
  }

  Future<void> _handlePayment(double total) async {
    try {
      final user = await AuthService.getUser(); // ✅ FETCH USER

      if (user == null) {
        throw Exception("User not logged in");
      }

      final response = await ApiService.createPayment(
        gateway: widget.paymentMethod.toLowerCase(),
        amount: total,
        email: user["email"],
      );

      if (response["status"] != true) {
        throw Exception(response["message"]);
      }

      final data = response["data"];

      switch (widget.paymentMethod.toLowerCase()) {
        case "stripe":
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) => PaymentWebView(
                        url:
                            data["checkout_url"], // or authorization_url / link
                        bookingData: {
                          "check_in": checkIn.toString().split(" ")[0],
                          "check_out": checkOut.toString().split(" ")[0],
                          "name": nameController.text,
                          "guests": adults,
                          "total_amount": _totalAmount,
                        },
                        service: widget.service,
                        room: widget.room,
                      )));
          break;

        case "paystack":
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PaymentWebView(
                url: data["url"], // or authorization_url / link
                bookingData: {
                  "check_in": checkIn.toString().split(" ")[0],
                  "check_out": checkOut.toString().split(" ")[0],
                  "name": nameController.text,
                  "guests": adults,
                  "total_amount": _totalAmount,
                },
                service: widget.service,
                room: widget.room,
              ),
            ),
          );
          break;

        case "flutterwave":
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PaymentWebView(
                url: data["url"], // or authorization_url / link
                bookingData: {
                  "check_in": checkIn.toString().split(" ")[0],
                  "check_out": checkOut.toString().split(" ")[0],
                  "name": nameController.text,
                  "guests": adults,
                  "total_amount": _totalAmount,
                },
                service: widget.service,
                room: widget.room,
              ),
            ),
          );
          break;

        default:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Unsupported gateway")),
          );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }
}
