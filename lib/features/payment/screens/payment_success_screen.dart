import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/utils/user_message.dart';

class PaymentSuccessScreen extends StatefulWidget {
  final Map bookingData;
  final Map service;
  final Map room;

  const PaymentSuccessScreen({
    super.key,
    required this.bookingData,
    required this.service,
    required this.room,
  });

  @override
  State<PaymentSuccessScreen> createState() => _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends State<PaymentSuccessScreen> {
  final GlobalKey _ticketKey = GlobalKey();

  // ===========================
  // Save & Share Ticket
  // ===========================
  Future<void> saveAndShareTicket() async {
  try {
    if (_ticketKey.currentContext == null) {
      return;
    }

    await Future.delayed(
      const Duration(milliseconds: 100),
    );

    final boundary =
        _ticketKey.currentContext!.findRenderObject()
            as RenderRepaintBoundary;

    final image = await boundary.toImage(
      pixelRatio: 3.0,
    );

    final byteData = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );

    if (byteData == null) {
      throw Exception("Image conversion failed");
    }

    final pngBytes = byteData.buffer.asUint8List();

    final tempDir = await getTemporaryDirectory();

    final file = File(
      "${tempDir.path}/booking_${widget.bookingData["booking_reference"] ?? DateTime.now().millisecondsSinceEpoch}.png",
    );

    await file.writeAsBytes(pngBytes);

    await Share.shareXFiles(
      [XFile(file.path)],
      subject: "Booking Ticket",
      text:
          "Booking Reference: ${widget.bookingData["booking_reference"] ?? ""}",
    );

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Ticket ready to share"),
      ),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Failed to generate ticket"),
      ),
    );
  }
}

  // ===========================
  // UI
  // ===========================
  bool get _pending => widget.bookingData["state"]?.toString() == "pending";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              const SizedBox(height: 20),

              /// SUCCESS ICON
              CircleAvatar(
                radius: 50,
                backgroundColor: _pending ? Colors.orange : const Color(0xFF0BBAF9),
                child: Icon(_pending ? Icons.hourglass_top : Icons.check, size: 50, color: Colors.white),
              ),

              const SizedBox(height: 20),

              Text(
                _pending ? "Payment being confirmed" : "Payment successful",
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              Text(
                _pending
                    ? (widget.bookingData["message"]?.toString() ??
                        "We have saved your booking and will confirm it as soon as the payment provider confirms your payment.")
                    : "Thank you for booking. We are expecting you!",
                textAlign: TextAlign.center,
              ),

              const SizedBox(height: 25),

              /// BOOKING DETAILS BOX
              RepaintBoundary(
                key: _ticketKey,
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Booking Ref: ${orNotAvailable(widget.bookingData["booking_reference"])}",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Text("Check In: ${orNotAvailable(widget.bookingData["check_in"])}"),
                      Text("Check Out: ${orNotAvailable(widget.bookingData["check_out"])}"),
                      const SizedBox(height: 10),
                      Text("Customer: ${orNotAvailable(widget.bookingData["name"])}"),
                      Text("Guests: ${widget.bookingData["guests"]?.toString() ?? "0"}"),
                      if (widget.bookingData["rooms"] != null)
                        Text("Rooms: ${widget.bookingData["rooms"]}"),
                      if (widget.bookingData["nights"] != null)
                        Text("Nights: ${widget.bookingData["nights"]}"),
                      const SizedBox(height: 10),
                      Text("${_pending ? "Amount" : "Total Paid"}: ₦${widget.bookingData["total_amount"]?.toString() ?? "0"}"),
                      Text(
                        "Payment Status: ${_pending ? "Awaiting confirmation" : "Paid"}",
                        style: TextStyle(color: _pending ? Colors.orange : Colors.green),
                      ),
                      Text("Booking Status: ${_pending ? "Pending" : "Confirmed"}"),
                      const Divider(height: 30),
                      const Text("Hotel Overview", style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(widget.service["description"]?.toString() ?? "No description provided."),
                      const Divider(height: 30),
                      Row(
                        children: [
                          Image.network(
                            ApiService.absoluteUrl(widget.room["room_image_url"] ?? widget.room["room_image"]) ?? "",
                            height: 80,
                            width: 100,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Container(
                              height: 80,
                              width: 100,
                              color: Colors.grey.shade300,
                              child: const Icon(Icons.image_not_supported),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  (widget.service["business_name"] ?? widget.service["name"])?.toString() ?? "Hotel",
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Room Category: ${orNotAvailable(widget.room["room_name"])}",
                                ),
                              ],
                            ),
                          ),
                          Text(
                            "₦${widget.bookingData["total_amount"]?.toString() ?? "0"}",
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 30),

              /// RETURN BUTTON
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0BBAF9),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: () {
                    Navigator.popUntil(context, (route) => route.isFirst);
                  },
                  child: const Text("Return to home"),
                ),
              ),

              const SizedBox(height: 15),

              /// SHARE BUTTON
              SizedBox(
                width: double.infinity,
                height: 55,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: saveAndShareTicket,
                  child: const Text("Share ticket"),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}