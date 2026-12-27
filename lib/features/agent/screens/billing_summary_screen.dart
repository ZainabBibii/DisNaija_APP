// ignore_for_file: control_flow_in_finally

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'package:image/image.dart' as img;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'package:pdf/widgets.dart' as pw;

import '../../../core/services/api_service.dart';
import '../../../core/services/connectivity_service.dart';

import '../../../core/widgets/offline_banner.dart';
import '../../../core/utils/user_message.dart';

class BillingSummaryScreen extends StatefulWidget {
  final int serviceId;

  const BillingSummaryScreen({
    super.key,
    required this.serviceId,
  });

  @override
  State<BillingSummaryScreen> createState() => _BillingSummaryScreenState();
}

class _BillingSummaryScreenState extends State<BillingSummaryScreen> {
  /// =====================================================
  /// DATA
  /// =====================================================

  Map<String, dynamic>? billingData;

  /// =====================================================
  /// UI STATES
  /// =====================================================

  bool isLoading = true;

  bool isExportingPdf = false;

  bool isExportingImage = false;

  bool isOffline = !ConnectivityService.isOnline;

  /// Error shown when billing could not be loaded.
  String? loadError;

  /// Last exported file, so it can be opened or shared again.
  File? lastExportedFile;

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  StreamSubscription<bool>? _connectivitySubscription;

  /// =====================================================
  /// REPAINT KEY
  /// =====================================================

  final GlobalKey repaintKey = GlobalKey();

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    _listenConnectivity();

    _initialize();
  }

  /// =====================================================
  /// DISPOSE
  /// =====================================================

  @override
  void dispose() {
    _connectivitySubscription?.cancel();

    super.dispose();
  }

  /// =====================================================
  /// INITIALIZE
  /// =====================================================

  Future<void> _initialize() async {
    /// REMOVE PREVIOUS FORM DATA
    await ApiService.clearDraftLocally();

    await Future.delayed(
      const Duration(
        milliseconds: 300,
      ),
    );

    await loadBilling();
  }

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  void _listenConnectivity() {
    _connectivitySubscription?.cancel();

    _connectivitySubscription = ConnectivityService.connectionStream.listen(
      (connected) {
        if (!mounted) return;

        setState(() {
          isOffline = !connected;
        });
      },
    );
  }

  /// =====================================================
  /// LOAD BILLING
  /// =====================================================

  Future<void> loadBilling() async {
    if (mounted && billingData == null) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      final response = await ApiService.getBillingSummary(
        widget.serviceId,
      );

      if (!mounted) return;

      setState(() {
        billingData = response;
        loadError = null;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = userMessage(
          e,
          fallback: "Billing could not be loaded right now. Please try again.",
        );
      });

      if (billingData != null) _showError(loadError!);
    }
  }

  /// =====================================================
  /// SAVE FILE (Downloads when possible, otherwise app folder)
  /// =====================================================

  Future<File> _saveExport(String fileName, List<int> bytes) async {
    final candidates = <Directory>[
      if (Platform.isAndroid) Directory("/storage/emulated/0/Download"),
      if (!Platform.isAndroid) ...[
        if (await getDownloadsDirectory() case final Directory d) d,
      ],
      await getApplicationDocumentsDirectory(),
    ];

    Object? lastError;
    for (final dir in candidates) {
      try {
        if (!await dir.exists()) await dir.create(recursive: true);
        final file = File("${dir.path}/$fileName");
        await file.writeAsBytes(bytes, flush: true);
        return file;
      } catch (e) {
        lastError = e;
      }
    }
    throw Exception(lastError ?? "Could not save the file");
  }

  String get _exportBaseName {
    final ref = (billingData?["reference_id"] ?? widget.serviceId)
        .toString()
        .replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return "billing_summary_$ref";
  }

  Future<void> _openFile(File file) async {
    final result = await OpenFilex.open(file.path);
    if (result.type != ResultType.done && mounted) {
      _showError(
        "No app on this phone can open this file. Use Share instead.",
      );
    }
  }

  Future<void> _shareFile(File file) async {
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: "Billing Summary",
      text: "Billing summary for ${billingData?["hotel_name"] ?? "your business"}",
    );
  }

  /// After saving: show where the file is, with Open and Share buttons.
  void _showExported(File file, String kind) {
    setState(() => lastExportedFile = file);

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.check_circle, color: Colors.green),
                  const SizedBox(width: 10),
                  Text(
                    "$kind saved",
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                file.path,
                style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _openFile(file);
                      },
                      icon: const Icon(Icons.open_in_new),
                      label: const Text("Open"),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _shareFile(file);
                      },
                      icon: const Icon(Icons.share),
                      label: const Text("Share"),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// =====================================================
  /// EXPORT PDF
  /// =====================================================

  Future<void> exportPDF() async {
    if (billingData == null) return;

    setState(() {
      isExportingPdf = true;
    });

    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          build: (context) {
            return pw.Padding(
              padding: const pw.EdgeInsets.all(
                24,
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    "Billing Summary",
                    style: pw.TextStyle(
                      fontSize: 28,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(
                    height: 30,
                  ),
                  _pdfRow(
                    "Reference ID",
                    billingData!["reference_id"]?.toString(),
                  ),
                  _pdfRow(
                    "Hotel Name",
                    billingData!["hotel_name"]?.toString(),
                  ),
                  _pdfRow(
                    "Application Rating",
                    billingData!["rating"] != null
                        ? "${billingData!["rating"]} ★"
                        : kNotAvailable,
                  ),
                  _pdfRow(
                    "Amount Due",
                    billingData!["amount"] != null
                        ? "NGN ${billingData!["amount"]}"
                        : "NGN 0",
                  ),
                  _pdfRow(
                    "Issue Date",
                    billingData!["issue_date"]?.toString(),
                  ),
                  _pdfRow(
                    "Due Date",
                    billingData!["due_date"]?.toString(),
                  ),
                  pw.SizedBox(
                    height: 35,
                  ),
                  pw.Text(
                    "Please complete payment before the due date to avoid delays. Your application will be processed once payment is confirmed.",
                    style: const pw.TextStyle(
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );

      final file = await _saveExport(
        "$_exportBaseName.pdf",
        await pdf.save(),
      );

      if (!mounted) return;

      _showExported(file, "PDF");
    } catch (e) {
      if (!mounted) return;

      _showError(
        "Failed to export PDF",
      );
    } finally {
      if (!mounted) return;

      setState(() {
        isExportingPdf = false;
      });
    }
  }

  /// =====================================================
  /// EXPORT IMAGE
  /// =====================================================

  Future<void> exportJPEG() async {
    try {
      setState(() {
        isExportingImage = true;
      });

      await Future.delayed(
        const Duration(
          milliseconds: 150,
        ),
      );

      final boundary = repaintKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;

      final ui.Image image = await boundary.toImage(
        pixelRatio: 3,
      );

      final byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );

      if (byteData == null) {
        throw Exception(
          "Unable to generate image",
        );
      }

      final Uint8List pngBytes = byteData.buffer.asUint8List();

      // Real JPEG on a white background (the card has transparent corners).
      final decoded = img.decodePng(pngBytes);
      if (decoded == null) {
        throw Exception("Unable to generate image");
      }
      final canvas = img.Image(width: decoded.width, height: decoded.height);
      img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
      img.compositeImage(canvas, decoded);
      final jpgBytes = img.encodeJpg(canvas, quality: 92);

      final file = await _saveExport(
        "$_exportBaseName.jpg",
        jpgBytes,
      );

      if (!mounted) return;

      _showExported(file, "Image");
    } catch (e) {
      if (!mounted) return;

      _showError(
        "Failed to export image",
      );
    } finally {
      if (!mounted) return;

      setState(() {
        isExportingImage = false;
      });
    }
  }

  /// =====================================================
  /// ERROR MESSAGE
  /// =====================================================

  void _showError(
    String message,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message.replaceAll(
            "Exception:",
            "",
          ),
        ),
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(
    BuildContext context,
  ) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    /// LOADING

    if (isLoading) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    /// EMPTY

    if (billingData == null) {
      return Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 70,
                  color: Colors.red,
                ),
                const SizedBox(height: 20),
                const Text(
                  "Billing not available yet",
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  loadError ??
                      "Billing could not be loaded right now. Please try again.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey.shade700,
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: loadBilling,
                  icon: const Icon(Icons.refresh),
                  label: const Text("Try again"),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context,
                    "/agentHome",
                    (route) => false,
                  ),
                  child: const Text("Back to dashboard"),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        title: const Text(
          "Billing Summary",
        ),
        actions: [
          IconButton(
            tooltip: "Refresh",
            icon: const Icon(Icons.refresh),
            onPressed: loadBilling,
          ),
        ],
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back,
          ),
          onPressed: () {
            Navigator.pushNamedAndRemoveUntil(
              context,
              "/agentHome",
              (route) => false,
            );
          },
        ),
      ),
      body: Column(
        children: [
          /// =================================================
          /// OFFLINE BANNER
          /// =================================================

          OfflineBanner(
            isOffline: isOffline,
          ),

          /// =================================================
          /// BODY
          /// =================================================

          Expanded(
            child: RefreshIndicator(
              onRefresh: loadBilling,
              child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(
                20,
              ),
              child: RepaintBoundary(
                key: repaintKey,
                child: Column(
                  children: [
                    /// =========================================
                    /// BILLING CARD
                    /// =========================================

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(
                        22,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surface,
                        borderRadius: BorderRadius.circular(
                          28,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: 0.05,
                            ),
                            blurRadius: 14,
                            offset: const Offset(
                              0,
                              4,
                            ),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /// IMAGE

                          ClipRRect(
                            borderRadius: BorderRadius.circular(
                              20,
                            ),
                            child: Image.asset(
                              "assets/images/hotel.jpg",
                              width: double.infinity,
                              height: 180,
                              fit: BoxFit.cover,
                            ),
                          ),

                          const SizedBox(
                            height: 24,
                          ),

                          /// HEADER

                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "Application Billing",
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 6,
                                    ),
                                    Text(
                                      "Review your billing and payment information",
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: colors.onSurface.withValues(
                                          alpha: 0.6,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xff1EA7D7,
                                  ).withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    30,
                                  ),
                                ),
                                child: const Text(
                                  "Pending",
                                  style: TextStyle(
                                    color: Color(
                                      0xff1EA7D7,
                                    ),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(
                            height: 28,
                          ),

                          /// ROWS

                          billingRow(
                            title: "Reference ID",
                            value: billingData!["reference_id"],
                          ),

                          billingRow(
                            title: "Hotel Name",
                            value: billingData!["hotel_name"],
                          ),

                          billingRow(
                            title: "Application Rating",
                            value: isOffline
                                ? "Will be generated after sync"
                                : (billingData!["rating"] != null
                                    ? "${billingData!["rating"]} ★"
                                    : "Pending"),
                          ),

                          billingRow(
                            title: "Amount Due",
                            value: isOffline
                                ? "Will be generated after sync"
                                : (billingData!["amount"] != null
                                    ? "₦${billingData!["amount"]}"
                                    : "Pending"),
                            isAmount: !isOffline,
                          ),

                          billingRow(
                            title: "Issue Date",
                            value: billingData!["issue_date"],
                          ),

                          billingRow(
                            title: "Due Date",
                            value: billingData!["due_date"],
                          ),

                          const SizedBox(
                            height: 28,
                          ),

                          /// NOTICE

                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(
                              18,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(
                                18,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  color: Colors.orange,
                                ),
                                const SizedBox(
                                  width: 12,
                                ),
                                Expanded(
                                  child: Text(
                                    "Please complete payment before the due date to avoid delays. Your application will be processed once payment is confirmed.",
                                    style: TextStyle(
                                      fontSize: 13,
                                      height: 1.6,
                                      color: colors.onSurface.withValues(
                                        alpha: 0.7,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(
                      height: 24,
                    ),

                    /// =========================================
                    /// EXPORT PDF
                    /// =========================================

                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: const Color(
                            0xff1EA7D7,
                          ),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              18,
                            ),
                          ),
                        ),
                        onPressed: isExportingPdf ? null : exportPDF,
                        icon: isExportingPdf
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(
                                Icons.picture_as_pdf,
                              ),
                        label: Text(
                          isExportingPdf ? "Generating PDF..." : "Export PDF",
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    /// =========================================
                    /// EXPORT IMAGE
                    /// =========================================

                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              18,
                            ),
                          ),
                        ),
                        onPressed: isExportingImage ? null : exportJPEG,
                        icon: isExportingImage
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.image_outlined,
                              ),
                        label: Text(
                          isExportingImage
                              ? "Generating Image..."
                              : "Export JPEG",
                        ),
                      ),
                    ),

                    /// =========================================
                    /// OPEN / SHARE LAST EXPORT
                    /// =========================================

                    if (lastExportedFile != null) ...[
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _openFile(lastExportedFile!),
                              icon: const Icon(Icons.open_in_new),
                              label: Text(
                                lastExportedFile!.path.endsWith(".pdf")
                                    ? "Open PDF"
                                    : "Open Image",
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _shareFile(lastExportedFile!),
                              icon: const Icon(Icons.share),
                              label: const Text("Share"),
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(
                      height: 24,
                    ),
                  ],
                ),
              ),
            ),
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// BILLING ROW
  /// =====================================================

  Widget billingRow({
    required String title,
    required dynamic value,
    bool isAmount = false,
  }) {
    final colors = Theme.of(context).colorScheme;

    final displayValue = orNotAvailable(value);

    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 14,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: colors.onSurface.withValues(
                  alpha: 0.65,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              displayValue,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 15,
                fontWeight: isAmount ? FontWeight.bold : FontWeight.w600,
                color: isAmount
                    ? const Color(
                        0xff1EA7D7,
                      )
                    : colors.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// PDF ROW
  /// =====================================================

  pw.Widget _pdfRow(
    String title,
    String? value,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(
        bottom: 14,
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.Text(
            value ?? kNotAvailable,
          ),
        ],
      ),
    );
  }
}
