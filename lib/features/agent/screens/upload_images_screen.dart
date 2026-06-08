import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/connectivity_service.dart';

import '../../../core/widgets/offline_banner.dart';

import 'congratulations_screen.dart';

class UploadImagesScreen extends StatefulWidget {
  final int serviceId;
  final int? offlineServiceId;

  const UploadImagesScreen({
    super.key,
    required this.serviceId,
    this.offlineServiceId,
  });

  @override
  State<UploadImagesScreen> createState() => _UploadImagesScreenState();
}

class _UploadImagesScreenState extends State<UploadImagesScreen> {
  /// =====================================================
  /// IMAGE PICKER
  /// =====================================================

  final ImagePicker picker = ImagePicker();

  /// =====================================================
  /// DATA
  /// =====================================================

  final List<File> images = [];

  /// =====================================================
  /// UI STATES
  /// =====================================================

  bool isUploading = false;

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
  /// PICK IMAGES
  /// =====================================================

  Future<void> pickImages() async {
    try {
      final pickedImages = await picker.pickMultiImage(
        imageQuality: 75,
      );

      if (pickedImages.isEmpty) {
        return;
      }

      final List<File> selected = pickedImages
          .map(
            (image) => File(image.path),
          )
          .toList();

      if (!mounted) return;

      setState(() {
        images.addAll(selected);
      });
    } catch (e) {
      _showError(
        "Failed to pick images",
      );
    }
  }

  /// =====================================================
  /// REMOVE IMAGE
  /// =====================================================

  void removeImage(
    int index,
  ) {
    setState(() {
      images.removeAt(index);
    });
  }

  /// =====================================================
  /// UPLOAD IMAGES
  /// =====================================================

  Future<void> uploadImages() async {
    if (images.isEmpty) {
      _showError(
        "Please select at least one image",
      );

      return;
    }

    if (isUploading) return;

    setState(() {
      isUploading = true;
    });

    try {
      await ApiService.uploadServiceImages(
        serviceId: widget.serviceId,
        images: images,
      );

      if (!mounted) return;

      /// OFFLINE

      if (isOffline) {
        _showSuccess(
          "Images saved offline successfully. They will upload automatically when internet becomes available.",
        );
      }

      /// ONLINE

      else {
        _showSuccess(
          "Images uploaded successfully",
        );
      }

      Future.delayed(
        const Duration(
          milliseconds: 700,
        ),
        () {
          if (!mounted) return;

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => CongratulationsScreen(
                serviceId: widget.offlineServiceId ?? widget.serviceId,
              ),
            ),
          );
        },
      );
    } catch (e) {
      _showError(
        e.toString().replaceAll(
              "Exception:",
              "",
            ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isUploading = false;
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
            /// HEADER
            /// =================================================

            Padding(
              padding: const EdgeInsets.fromLTRB(
                20,
                18,
                20,
                0,
              ),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(
                        context,
                      );
                    },
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xff1EA7D7,
                        ),
                        borderRadius: BorderRadius.circular(
                          14,
                        ),
                      ),
                      child: Icon(
                        Icons.arrow_back_ios_new,
                        color: colors.surface,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 16,
                  ),
                  const Expanded(
                    child: Text(
                      "Upload Images",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            /// =================================================
            /// BODY
            /// =================================================

            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                ),
                child: Column(
                  children: [
                    const SizedBox(
                      height: 20,
                    ),

                    Text(
                      "Add high quality images of your establishment to improve trust, visibility, and customer engagement.",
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
                      height: 28,
                    ),

                    /// =================================================
                    /// PICK IMAGE CARD
                    /// =================================================

                    GestureDetector(
                      onTap: pickImages,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 28,
                        ),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(
                            22,
                          ),
                          border: Border.all(
                            width: 1.4,
                            color: const Color(
                              0xff1EA7D7,
                            ).withValues(
                              alpha: 0.25,
                            ),
                          ),
                        ),
                        child: Column(
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(
                                  0xff1EA7D7,
                                ).withValues(
                                  alpha: 0.12,
                                ),
                              ),
                              child: const Icon(
                                Icons.cloud_upload_rounded,
                                size: 36,
                                color: Color(
                                  0xff1EA7D7,
                                ),
                              ),
                            ),
                            const SizedBox(
                              height: 18,
                            ),
                            const Text(
                              "Tap to upload images",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(
                              height: 8,
                            ),
                            Text(
                              "PNG or JPG • Multiple image upload supported",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.onSurface.withValues(
                                  alpha: 0.6,
                                ),
                              ),
                            ),
                            if (isOffline)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: 16,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.orange.withValues(
                                      alpha: 0.1,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      12,
                                    ),
                                  ),
                                  child: const Text(
                                    "Offline Mode Enabled • Images will sync automatically later",
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.orange,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 26,
                    ),

                    /// =================================================
                    /// IMAGE COUNT
                    /// =================================================

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Selected Images",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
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
                          child: Text(
                            "${images.length} Selected",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(
                                0xff1EA7D7,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(
                      height: 18,
                    ),

                    /// =================================================
                    /// IMAGE GRID
                    /// =================================================

                    Expanded(
                      child: images.isEmpty
                          ? _emptyState()
                          : GridView.builder(
                              physics: const BouncingScrollPhysics(),
                              itemCount: images.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1,
                              ),
                              itemBuilder: (
                                context,
                                index,
                              ) {
                                return Stack(
                                  children: [
                                    Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          18,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            blurRadius: 6,
                                            color: Colors.black.withValues(
                                              alpha: 0.08,
                                            ),
                                          ),
                                        ],
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(
                                          18,
                                        ),
                                        child: Image.file(
                                          images[index],
                                          width: double.infinity,
                                          height: double.infinity,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),

                                    /// REMOVE BUTTON

                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: GestureDetector(
                                        onTap: () {
                                          removeImage(
                                            index,
                                          );
                                        },
                                        child: Container(
                                          width: 28,
                                          height: 28,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: Colors.black.withValues(
                                              alpha: 0.7,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.close,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),

            /// =================================================
            /// BOTTOM BUTTON
            /// =================================================

            Padding(
              padding: const EdgeInsets.fromLTRB(
                20,
                10,
                20,
                24,
              ),
              child: SizedBox(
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
                  onPressed: isUploading ? null : uploadImages,
                  child: isUploading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              isOffline ? Icons.save : Icons.cloud_upload,
                            ),
                            const SizedBox(
                              width: 10,
                            ),
                            Text(
                              isOffline ? "Save Offline" : "Upload & Continue",
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// EMPTY STATE
  /// =====================================================

  Widget _emptyState() {
    final colors = Theme.of(context).colorScheme;

   return Center(
  child: SingleChildScrollView(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(
          Icons.image_outlined,
          size: 70,
          color: colors.onSurface.withValues(
            alpha: 0.2,
          ),
        ),
        const SizedBox(
          height: 16,
        ),
        Text(
          "No images selected",
          style: TextStyle(
            fontSize: 15,
            color: colors.onSurface.withValues(
              alpha: 0.5,
            ),
          ),
        ),
      ],
    ),
  ),
);
  }
}