import 'dart:io';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../../core/services/api_service.dart';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';

class BillingSummaryScreen extends StatefulWidget {
  final int serviceId;

  const BillingSummaryScreen({super.key, required this.serviceId});

  @override
  State<BillingSummaryScreen> createState() => _BillingSummaryScreenState();
}

class _BillingSummaryScreenState extends State<BillingSummaryScreen> {
  Map<String, dynamic>? billingData;
  final GlobalKey _globalKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    loadBilling();
  }

  Future<void> loadBilling() async {
    final data = await ApiService.getBillingSummary(widget.serviceId);

    setState(() {
      billingData = data;
    });
  }

  /* ===============================
     EXPORT AS PDF
  ================================= */

  Future<void> exportPDF() async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text("Billing Summary",
                    style: pw.TextStyle(
                        fontSize: 22, fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 20),
                pw.Text("Reference ID: ${billingData!["reference_id"]}"),
                pw.Text("Hotel Name: ${billingData!["hotel_name"]}"),
                pw.Text("Rating: ${billingData!["rating"]} ★"),
                pw.Text("Amount Due: ₦${billingData!["amount"]}"),
                pw.Text("Issue Date: ${billingData!["issue_date"]}"),
                pw.Text("Due Date: ${billingData!["due_date"]}"),
              ],
            );
          },
        ),
      );

      final directory = await getApplicationDocumentsDirectory();
      final file = File("${directory.path}/billing.pdf");

      await file.writeAsBytes(await pdf.save());

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("PDF saved at ${file.path}")),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to save PDF")),
      );
    }
  }

  /* ===============================
     EXPORT AS JPEG
  ================================= */
  Future<void> exportJPEG() async {
    try {
      await Future.delayed(const Duration(milliseconds: 100));

      final boundary = _globalKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;

      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);

      if (byteData == null) {
        throw Exception("Failed to convert image");
      }

      final pngBytes = byteData.buffer.asUint8List();

      final directory = Directory("/storage/emulated/0/Download");
      final file = File("${directory.path}/billing.png");
      await file.writeAsBytes(pngBytes);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("JPEG Saved at ${file.path}")),
      );
    } catch (e) {
      ///etc
    }
  }

  @override
  Widget build(BuildContext context) {
    if (billingData == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Billing Summary"),
        backgroundColor: Theme.of(context).colorScheme.surface,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        elevation: 0,

        /// 🔥 OVERRIDE BACK BUTTON
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () {
            Navigator.pushNamedAndRemoveUntil(
              context,
              "/agentHome", // ✅ your route
              (route) => false,
            );
          },
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: RepaintBoundary(
          key: _globalKey,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(15),
                  child: Image.asset(
                    "assets/images/hotel.jpg",
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(height: 20),
                _row("Reference ID", billingData!["reference_id"]),
                _row("Hotel name", billingData!["hotel_name"]),
                _row(
                    "Application Rating",
                    billingData!["rating"] != null
                        ? "${billingData!["rating"]} ★"
                        : "N/A"),
                _row(
                    "Amount Due",
                    billingData!["amount"] != null
                        ? "₦${billingData!["amount"]}"
                        : "₦0"),
                _row("Issue Date", billingData!["issue_date"]),
                _row("Due Date", billingData!["due_date"]),
                const SizedBox(height: 30),
                const Text(
                  "Please pay before the due date to avoid delays.\n"
                  "Your application will be fully processed once payment is confirmed.\n"
                  "A payment receipt will be emailed automatically.",
                  style: TextStyle(color: Colors.grey),
                ),
                const SizedBox(height: 30),
                ElevatedButton(
                  onPressed: exportPDF,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff1EA7D7),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 55),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text("PDF"),
                ),
                const SizedBox(height: 15),
                OutlinedButton(
                  onPressed: exportJPEG,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 55),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: const Text("JPEG"),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(String title, dynamic value) {
    final displayValue = value?.toString() ?? "N/A";

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          Flexible(
            child: Text(displayValue, textAlign: TextAlign.right),
          )
        ],
      ),
    );
  }
}
