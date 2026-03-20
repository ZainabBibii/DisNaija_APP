import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';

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
  // Permission Request
  // ===========================
  Future<bool> _requestStoragePermission() async {
    if (Platform.isAndroid) {
      final status = await Permission.photos.request();

      if (status.isGranted) return true;

      if (status.isPermanentlyDenied) {
        _showPermissionDialog();
      }

      return false;
    }
    return true;
  }

  // ===========================
  // Permission Dialog
  // ===========================
  void _showPermissionDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Permission Required"),
        content: const Text(
          "Storage permission is required to save your ticket. Please allow access in settings.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              openAppSettings();
            },
            child: const Text("Open Settings"),
          ),
        ],
      ),
    );
  }

  // ===========================
  // Save & Share Ticket
  // ===========================
  Future<void> saveAndShareTicket() async {
    try {
      // Ask permission first
      bool granted = await _requestStoragePermission();
      if (!granted) return;

      await Future.delayed(const Duration(milliseconds: 100));

      final boundary =
          _ticketKey.currentContext!.findRenderObject() as RenderRepaintBoundary;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        throw Exception("Image conversion failed");
      }

      final pngBytes = byteData.buffer.asUint8List();

      // Save to Downloads
      final downloadsDir = Directory("/storage/emulated/0/Download");

      final file = File(
        "${downloadsDir.path}/booking_${widget.bookingData["booking_reference"] ?? DateTime.now().millisecondsSinceEpoch}.png",
      );

      await file.writeAsBytes(pngBytes);

      // Save to temp for sharing
      final tempDir = await getTemporaryDirectory();
      final tempFile = File("${tempDir.path}/shared_ticket.png");
      await tempFile.writeAsBytes(pngBytes);

      // Open Share Sheet
      await Share.shareXFiles(
        [XFile(tempFile.path)],
        text: "Here is my booking ticket",
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Ticket saved to Downloads & ready to share"),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Failed to save/share ticket"),
        ),
      );
    }
  }

  // ===========================
  // UI
  // ===========================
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
                backgroundColor: const Color(0xFF0BBAF9),
                child: const Icon(Icons.check, size: 50, color: Colors.white),
              ),

              const SizedBox(height: 20),

              const Text(
                "Payment successful",
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),

              const SizedBox(height: 8),

              const Text(
                "Thank you for booking. we are expecting you",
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
                        "Booking Ref: ${widget.bookingData["booking_reference"]?.toString() ?? "N/A"}",
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 10),
                      Text("Check In: ${widget.bookingData["check_in"]?.toString() ?? "N/A"}"),
                      Text("Check Out: ${widget.bookingData["check_out"]?.toString() ?? "N/A"}"),
                      const SizedBox(height: 10),
                      Text("Customer: ${widget.bookingData["name"]?.toString() ?? "N/A"}"),
                      Text("Guests: ${widget.bookingData["guests"]?.toString() ?? "0"}"),
                      const SizedBox(height: 10),
                      Text("Total Paid: ₦${widget.bookingData["total_amount"]?.toString() ?? "0"}"),
                      const Text("Payment Status: Paid", style: TextStyle(color: Colors.green)),
                      const Text("Booking Status: Confirmed"),
                      const Divider(height: 30),
                      const Text("Hotel Overview", style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Text(widget.service["description"]?.toString() ?? "No description"),
                      const Divider(height: 30),
                      Row(
                        children: [
                          Image.network(
                            "https://dis-naija.com${widget.room["room_image"]?.toString() ?? ""}",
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
                                  widget.service["name"]?.toString() ?? "Hotel",
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Room Category: ${widget.room["room_name"]?.toString() ?? "N/A"}",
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