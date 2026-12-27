import '../../../core/widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../screens/service_details_screen.dart';

class ServiceCard extends StatelessWidget {
  final Map service;
  final bool isCompact;
  final bool isPrimary; // 👈 ADD THIS

  const ServiceCard({
    super.key,
    required this.service,
    this.isCompact = false,
    this.isPrimary = false, // 👈 DEFAULT FALSE
  });

  void _open(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ServiceDetailsScreen(
          serviceId: ApiService.toInt(service['id']),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The whole card opens the business, not only the View button.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _open(context),
      child: Container(
        width: isCompact ? 220 : double.infinity,
        margin: const EdgeInsets.symmetric(
            vertical: 10, horizontal: 4), // ✅ SPACE FOR SHADOW
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08), // soft shadow
              blurRadius: 16,
              spreadRadius: 2,
              offset: const Offset(0, 6), // bottom shadow
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04), // subtle top shadow
              blurRadius: 8,
              spreadRadius: 0,
              offset: const Offset(0, -2), // top shadow
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// IMAGE
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
              child: Builder(
                builder: (context) {
                  final imageUrl = ApiService.absoluteUrl(
                        service['service_images'] ??
                            service['services_images'] ??
                            service['image'] ??
                            service['company_logo'],
                      ) ??
                      "";

                  // Same full-width placeholder as everywhere else when
                  // the business has no photo.
                  return AppNetworkImage(
                    imageUrl,
                    height: isCompact ? 130 : 150,
                    width: double.infinity,
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// NAME + RATING
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          service['business_name']?.toString() ?? "",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          const Icon(Icons.star,
                              color: Colors.yellow, size: 14),
                          const SizedBox(width: 3),
                          Text(
                            ApiService.toDouble(service['rating'])
                                .toStringAsFixed(1),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      )
                    ],
                  ),

                  const SizedBox(height: 6),

                  /// LOCATION
                  Row(
                    children: [
                      Icon(
                        Icons.location_on_outlined,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: 0.6),
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          [service['lga_name'], service['state_name']]
                              .where(
                                  (e) => e != null && e.toString().isNotEmpty)
                              .join(", "),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6),
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),

                  /// PRICE (lowest room rate)
                  if (ApiService.toDouble(service['min_price']) > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      "From ₦${_formatMoney(ApiService.toDouble(service['min_price']))} / night",
                      style: const TextStyle(
                        color: Color(0xFF0BBAF9),
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  /// BUTTON
                  Center(
                    child: SizedBox(
                      width: isCompact ? 80 : 100,
                      height: 36,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isPrimary
                              ? AppColors.accentBlue
                              : const Color(0xFFECFAFF),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () => _open(context),
                        child: Text(
                          "View",
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                            color: Colors.black,
                          ),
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
    );
  }

  static String _formatMoney(double value) {
    final whole = value.round().toString();
    return whole.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (m) => ",",
    );
  }
}
