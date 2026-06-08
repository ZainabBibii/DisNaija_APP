import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/connectivity_service.dart';

import '../../../core/widgets/offline_banner.dart';

import 'classification_screen.dart';

class CreateServiceStep3 extends StatefulWidget {
  final Map<String, dynamic> step1Data;

  final Map<String, dynamic> step2Data;

  const CreateServiceStep3({
    super.key,
    required this.step1Data,
    required this.step2Data,
  });

  @override
  State<CreateServiceStep3> createState() => _CreateServiceStep3State();
}

class _CreateServiceStep3State extends State<CreateServiceStep3> {
  /// =====================================================
  /// LEGAL VALUES
  /// =====================================================

  String licensedAuthority = "Yes";

  String publicDisplay = "Yes";

  String affiliation = "Yes";

  /// =====================================================
  /// UI STATES
  /// =====================================================

  bool loading = false;

  bool isOffline = !ConnectivityService.isOnline;

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  StreamSubscription<bool>? _connectivitySubscription;

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    _listenConnectivity();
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
  /// CONNECTIVITY LISTENER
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
  /// SUBMIT SERVICE
  /// =====================================================

  Future<void> submitService() async {
    if (loading) return;

    setState(() {
      loading = true;
    });

    try {
      /// =================================================
      /// TOKEN
      /// =================================================

      final token = await AuthService.getToken();

      if (token == null || token.isEmpty) {
        throw Exception(
          "User not authenticated",
        );
      }

      /// =================================================
      /// OFFLINE SERVICE ID
      /// =================================================

      final offlineServiceId = DateTime.now().millisecondsSinceEpoch;

      /// =================================================
      /// FINAL PAYLOAD
      /// =================================================

      final payload = {
        "token": token,

        ...widget.step1Data,

        ...widget.step2Data,

        "licensed_authority": licensedAuthority,

        "public_display": publicDisplay,

        "affiliation": affiliation,

        /// IMPORTANT
        "offline_service_id": offlineServiceId,
      };

      /// =================================================
      /// CREATE SERVICE
      /// =================================================

      final result = await ApiService.createService(
        payload,
      );

      final createdServiceId = result["data"]["service_id"];

      /// =================================================
      /// SAVE DYNAMIC FIELDS
      /// =================================================

      final dynamicFields = widget.step2Data;


      for (final entry in dynamicFields.entries) {
        final fieldKey = entry.key;

        final value = entry.value;

        if (value == null || value.toString().trim().isEmpty) {
          continue;
        }



        final payload = {
          "service_id":
              result["offline"] == true ? offlineServiceId : createdServiceId,
          "field_key": fieldKey,
          "answer_text": value.toString(),
        };


        /// =============================================
        /// OFFLINE
        /// =============================================

        if (result["offline"] == true) {
          await ApiService.saveDynamicField(
            payload: payload,
          );
        }

        /// =============================================
        /// ONLINE
        /// =============================================

        else {
          await ApiService.saveDynamicField(
            payload: payload,
            skipOfflineQueue: true,
          );

        }
      }


      if (!mounted) return;

      /// =================================================
      /// OFFLINE SUCCESS
      /// =================================================

      if (result["offline"] == true) {
        _showSuccess(
          "Service saved offline successfully",
        );

        Future.delayed(
          const Duration(
            milliseconds: 500,
          ),
          () {
            if (!mounted) return;

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                  builder: (_) => ClassificationScreen(
                        serviceId: createdServiceId,
                        categoryId: widget.step1Data["category_id"],
                        offlineServiceId: int.tryParse(
                          createdServiceId.toString(),
                        ),
                      )),
            );
          },
        );

        return;
      }

      /// =================================================
      /// ONLINE SUCCESS
      /// =================================================

      if (result["status"] == true) {
        final data = result["data"];

        if (data == null || data["service_id"] == null) {
          throw Exception(
            "Service ID missing from server",
          );
        }

        final int serviceId = int.tryParse(
              data["service_id"].toString(),
            ) ??
            0;

        _showSuccess(
          "Service created successfully",
        );

        Future.delayed(
          const Duration(
            milliseconds: 500,
          ),
          () {
            if (!mounted) return;

            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                  builder: (_) => ClassificationScreen(
                        serviceId: serviceId,
                        categoryId: widget.step1Data["category_id"],
                      )),
            );
          },
        );

        return;
      }

      throw Exception(
        result["message"] ?? "Failed to create service",
      );
    } catch (e) {
      if (!mounted) return;

      String message = e.toString().replaceAll(
            "Exception:",
            "",
          );

      if (message.contains(
        "Email already exists",
      )) {
        message = "This email is already registered. Please use another email.";
      }

      _showError(
        message.trim(),
      );
    } finally {
      if (mounted) {
        setState(() {
          loading = false;
        });
      }
    }
  }

  /// =====================================================
  /// SUCCESS MESSAGE
  /// =====================================================

  void _showSuccess(
    String message,
  ) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
      ),
    );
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
          message,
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

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            /// =================================================
            /// OFFLINE BANNER
            /// =================================================

            OfflineBanner(
              isOffline: isOffline,
            ),

            /// =================================================
            /// MAIN CONTENT
            /// =================================================

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                ),
                child: Column(
                  children: [
                    const SizedBox(
                      height: 18,
                    ),

                    /// BACK BUTTON

                    Row(
                      children: [
                        GestureDetector(
                          onTap: () {
                            Navigator.pop(
                              context,
                            );
                          },
                          child: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(
                                0xff1EA7D7,
                              ),
                              borderRadius: BorderRadius.circular(
                                14,
                              ),
                            ),
                            child: const Icon(
                              Icons.arrow_back_ios_new,
                              color: Colors.white,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 28,
                    ),

                    /// TITLE

                    const Text(
                      "Legal Information",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    /// DESCRIPTION

                    Text(
                      isOffline
                          ? "Offline mode enabled. Your service will sync automatically when internet is restored."
                          : "Provide legal and compliance information about your establishment.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.5,
                        color: colors.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 35,
                    ),

                    /// CONTENT

                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            _dropdownField(
                              title: "Licensed to Appropriate Authority",
                              subtitle:
                                  "Confirm whether this establishment is licensed by a recognized authority.",
                              value: licensedAuthority,
                              onChanged: (
                                value,
                              ) {
                                setState(
                                  () {
                                    licensedAuthority = value!;
                                  },
                                );
                              },
                            ),

                            _dropdownField(
                              title: "License Publicly Displayed",
                              subtitle:
                                  "Is the license currently displayed publicly?",
                              value: publicDisplay,
                              onChanged: (
                                value,
                              ) {
                                setState(
                                  () {
                                    publicDisplay = value!;
                                  },
                                );
                              },
                            ),

                            _dropdownField(
                              title: "Hospitality Association Affiliation",
                              subtitle:
                                  "Is the establishment affiliated with a hospitality association?",
                              value: affiliation,
                              onChanged: (
                                value,
                              ) {
                                setState(
                                  () {
                                    affiliation = value!;
                                  },
                                );
                              },
                            ),

                            const SizedBox(
                              height: 20,
                            ),

                            /// SUMMARY CARD

                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(
                                18,
                              ),
                              decoration: BoxDecoration(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(
                                  20,
                                ),
                                border: Border.all(
                                  color: colors.outline.withValues(
                                    alpha: 0.15,
                                  ),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.verified_user,
                                        color: Color(
                                          0xff1EA7D7,
                                        ),
                                      ),
                                      const SizedBox(
                                        width: 10,
                                      ),
                                      const Text(
                                        "Verification Summary",
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(
                                    height: 18,
                                  ),
                                  _summaryRow(
                                    "Business",
                                    widget.step1Data["business_name"] ?? "-",
                                  ),
                                  _summaryRow(
                                    "Authority License",
                                    licensedAuthority,
                                  ),
                                  _summaryRow(
                                    "Public Display",
                                    publicDisplay,
                                  ),
                                  _summaryRow(
                                    "Association",
                                    affiliation,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 22,
                    ),

                    /// SUBMIT BUTTON

                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: ElevatedButton(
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
                        onPressed: loading ? null : submitService,
                        child: loading
                            ? SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                  color: colors.surface,
                                ),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: const [
                                  Text(
                                    "Submit Service",
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 10,
                                  ),
                                  Icon(
                                    Icons.arrow_forward,
                                  ),
                                ],
                              ),
                      ),
                    ),

                    const SizedBox(
                      height: 24,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// DROPDOWN FIELD
  /// =====================================================

  Widget _dropdownField({
    required String title,
    required String subtitle,
    required String value,
    required Function(
      String?,
    ) onChanged,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 22,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(
            height: 6,
          ),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: colors.onSurface.withValues(
                alpha: 0.6,
              ),
            ),
          ),
          const SizedBox(
            height: 12,
          ),
          DropdownButtonFormField<String>(
            initialValue: value,
            items: [
              "Yes",
              "No",
            ]
                .map(
                  (
                    item,
                  ) =>
                      DropdownMenuItem<String>(
                    value: item,
                    child: Text(
                      item,
                    ),
                  ),
                )
                .toList(),
            onChanged: onChanged,
            decoration: InputDecoration(
              filled: true,
              fillColor: colors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 18,
                vertical: 18,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  16,
                ),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  16,
                ),
                borderSide: BorderSide(
                  color: colors.outline.withValues(
                    alpha: 0.1,
                  ),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(
                  16,
                ),
                borderSide: const BorderSide(
                  color: Color(
                    0xff1EA7D7,
                  ),
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// SUMMARY ROW
  /// =====================================================

  Widget _summaryRow(
    String label,
    String value,
  ) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 12,
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: colors.onSurface.withValues(
                  alpha: 0.65,
                ),
              ),
            ),
          ),
          Expanded(
            flex: 5,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
