import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/connectivity_service.dart';
import '../../../core/widgets/offline_banner.dart';

import 'billing_summary_screen.dart';
import '../../../core/utils/user_message.dart';

class CongratulationsScreen extends StatefulWidget {
  final dynamic serviceId;

  const CongratulationsScreen({
    super.key,
    required this.serviceId,
  });

  @override
  State<CongratulationsScreen> createState() =>
      _CongratulationsScreenState();
}

class _CongratulationsScreenState
    extends State<CongratulationsScreen> {
  /// =====================================================
  /// UI STATES
  /// =====================================================

  bool isOffline =
      !ConnectivityService.isOnline;

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  StreamSubscription<bool>?
      _connectivitySubscription;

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

    _connectivitySubscription =
        ConnectivityService
            .connectionStream
            .listen(
      (connected) {
        if (!mounted) return;


        setState(() {
          isOffline = !connected;
        });
      },
    );
  }

  /// =====================================================
  /// GO TO SUMMARY
  /// =====================================================

  void _goToSummary() {
    try {
      final serviceIdString =
          widget.serviceId.toString();




      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) =>
              BillingSummaryScreen(
            serviceId: int.parse(
              serviceIdString,
            ),
          ),
        ),
      );
    } catch (e) {


      ScaffoldMessenger.of(
        context,
      ).showSnackBar(
        SnackBar(
          content: Text(userMessage(e)),
          backgroundColor: Colors.red,
          behavior:
              SnackBarBehavior.floating,
        ),
      );
    }
  }

  /// =====================================================
  /// SKIP
  /// =====================================================

  void _skipForNow() {
    Navigator.pop(context);
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(BuildContext context) {
    final theme =
        Theme.of(context);

    final colors =
        theme.colorScheme;

    return Scaffold(
      backgroundColor:
          theme.scaffoldBackgroundColor,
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
              child: SingleChildScrollView(
                physics:
                    const BouncingScrollPhysics(),
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 18,
                ),
                child: Column(
                  children: [
                    /// =================================================
                    /// HEADER
                    /// =================================================

                    Row(
                      children: [
                        GestureDetector(
                          onTap:
                              _skipForNow,
                          child:
                              Container(
                            width: 46,
                            height: 46,
                            decoration:
                                BoxDecoration(
                              color:
                                  const Color(
                                0xff1EA7D7,
                              ),
                              borderRadius:
                                  BorderRadius.circular(
                                14,
                              ),
                            ),
                            child: Icon(
                              Icons
                                  .arrow_back_ios_new,
                              color:
                                  colors.surface,
                              size: 18,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 42,
                    ),

                    /// =================================================
                    /// SUCCESS ICON
                    /// =================================================

                    Container(
                      width: 100,
                      height: 100,
                      decoration:
                          BoxDecoration(
                        shape:
                            BoxShape.circle,
                        color:
                            const Color(
                          0xff1EA7D7,
                        ).withValues(
                          alpha: 0.12,
                        ),
                      ),
                      child:
                          const Center(
                        child: Icon(
                          Icons
                              .check_rounded,
                          size: 52,
                          color:
                              Color(
                            0xff1EA7D7,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 34,
                    ),

                    /// =================================================
                    /// TITLE
                    /// =================================================

                    const Text(
                      "Congratulations",
                      textAlign:
                          TextAlign.center,
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    /// =================================================
                    /// DESCRIPTION
                    /// =================================================

                    Text(
                      isOffline
                          ? "Your submission has been safely saved offline. Once internet connection is restored, everything will automatically sync securely."
                          : "You have successfully completed your service infrastructure submission and everything has been submitted successfully.",
                      textAlign:
                          TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: colors
                            .onSurface
                            .withValues(
                              alpha: 0.65,
                            ),
                      ),
                    ),

                    const SizedBox(
                      height: 26,
                    ),

                    /// =================================================
                    /// INFO CARD
                    /// =================================================

                    Container(
                      width:
                          double.infinity,
                      padding:
                          const EdgeInsets.all(
                        18,
                      ),
                      decoration:
                          BoxDecoration(
                        color:
                            colors.surface,
                        borderRadius:
                            BorderRadius.circular(
                          22,
                        ),
                        border:
                            Border.all(
                          color: colors
                              .outline
                              .withValues(
                                alpha: 0.12,
                              ),
                        ),
                      ),
                      child:
                          Column(
                        children: [
                          Row(
                            crossAxisAlignment:
                                CrossAxisAlignment
                                    .start,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration:
                                    BoxDecoration(
                                  shape:
                                      BoxShape.circle,
                                  color: Colors
                                      .green
                                      .withValues(
                                    alpha: 0.12,
                                  ),
                                ),
                                child:
                                    const Icon(
                                  Icons.email,
                                  color: Colors
                                      .green,
                                ),
                              ),

                              const SizedBox(
                                width: 14,
                              ),

                              Expanded(
                                child:
                                    Text(
                                  isOffline
                                      ? "Your application summary and billing details will be generated after synchronization."
                                      : "Your application summary, billing details, and ratings have been sent to your registered email.",
                                  style:
                                      TextStyle(
                                    fontSize: 13,
                                    height: 1.5,
                                    color: colors
                                        .onSurface
                                        .withValues(
                                      alpha: 0.72,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),

                          if (isOffline)
                            Padding(
                              padding:
                                  const EdgeInsets.only(
                                top: 18,
                              ),
                              child:
                                  Container(
                                width:
                                    double.infinity,
                                padding:
                                    const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                decoration:
                                    BoxDecoration(
                                  color: Colors
                                      .orange
                                      .withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius:
                                      BorderRadius.circular(
                                    14,
                                  ),
                                ),
                                child:
                                    const Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment
                                          .start,
                                  children: [
                                    Icon(
                                      Icons
                                          .wifi_off,
                                      size: 18,
                                      color: Colors
                                          .orange,
                                    ),

                                    SizedBox(
                                      width: 10,
                                    ),

                                    Expanded(
                                      child:
                                          Text(
                                        "Offline Mode Active • Your data is safe and queued for automatic synchronization.",
                                        style:
                                            TextStyle(
                                          fontSize:
                                              12,
                                          fontWeight:
                                              FontWeight
                                                  .w600,
                                          color: Colors
                                              .orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),

                    const SizedBox(
                      height: 34,
                    ),

                    /// =================================================
                    /// PRIMARY BUTTON
                    /// =================================================

                    SizedBox(
                      width:
                          double.infinity,
                      child:
                          ElevatedButton(
                        style:
                            ElevatedButton.styleFrom(
                          elevation: 0,
                          padding:
                              const EdgeInsets.symmetric(
                            vertical: 18,
                          ),
                          backgroundColor:
                              const Color(
                            0xff1EA7D7,
                          ),
                          foregroundColor:
                              Colors.white,
                          shape:
                              RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                              18,
                            ),
                          ),
                        ),
                        onPressed:
                            _goToSummary,
                        child: Row(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          mainAxisSize:
                              MainAxisSize.min,
                          children: const [
                            Text(
                              "Application Summary",
                              style:
                                  TextStyle(
                                fontSize: 16,
                                fontWeight:
                                    FontWeight.w700,
                              ),
                            ),

                            SizedBox(
                              width: 10,
                            ),

                            Icon(
                              Icons
                                  .arrow_forward,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    /// =================================================
                    /// SECONDARY BUTTON
                    /// =================================================

                    SizedBox(
                      width:
                          double.infinity,
                      child:
                          OutlinedButton(
                        style:
                            OutlinedButton.styleFrom(
                          padding:
                              const EdgeInsets.symmetric(
                            vertical: 17,
                          ),
                          side:
                              BorderSide(
                            color: colors
                                .outline
                                .withValues(
                                  alpha: 0.25,
                                ),
                          ),
                          shape:
                              RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                              18,
                            ),
                          ),
                        ),
                        onPressed:
                            _skipForNow,
                        child:
                            const Text(
                          "Skip For Now",
                          style:
                              TextStyle(
                            fontSize: 15,
                            fontWeight:
                                FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 34,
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

}