import 'package:flutter/material.dart';
import '../../../core/widgets/status_bar_scrim.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/theme/app_colors.dart';
import '../../payment/screens/payment_method_screen.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/api_service.dart';

class BookingScreen extends StatefulWidget {
  final Map service;
  final Map room;
  final List images;
  final List allRooms;

  const BookingScreen({
    super.key,
    required this.service,
    required this.room,
    required this.images,
    required this.allRooms,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class ExpandableDescription extends StatefulWidget {
  final String text;

  const ExpandableDescription({super.key, required this.text});

  @override
  State<ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<ExpandableDescription> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.text,
          maxLines: expanded ? null : 3,
          overflow: expanded ? TextOverflow.visible : TextOverflow.ellipsis,
          style: TextStyle(
            color:
                Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8),
            fontSize: 14,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 6),
        GestureDetector(
          onTap: () {
            setState(() {
              expanded = !expanded;
            });
          },
          child: Text(
            expanded ? "Read less" : "Read more",
            style: const TextStyle(
              color: AppColors.accentBlue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _BookingScreenState extends State<BookingScreen> {
  int _currentIndex = 0;

  List<String> _allImages() {
    final List gallery =
        widget.room["image_urls"] ?? widget.room["images"] ?? [];

    final List raw = [
      widget.room["room_image_url"] ?? widget.room["room_image"], // main image
      ...gallery, // gallery images
    ];

    // absolute URLs, no duplicates (main image is usually also in the gallery)
    return raw
        .map((e) => ApiService.absoluteUrl(e))
        .whereType<String>()
        .toSet()
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final price = widget.room["price"]?.toString() ?? "0";
    final List<String> images = _allImages();
    final List roomFacilities = widget.room["facilities"] ?? [];

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StatusBarScrim(
        threshold: 400,
        child: Stack(
          children: [
            ListView(
              padding: EdgeInsets.zero,
              children: [
                /// ================= IMAGE SECTION =================
                SizedBox(
                  height: 460,
                  child: Stack(
                    children: [
                      /// MAIN IMAGE
                      Positioned.fill(
                        child: images.isNotEmpty
                            ? AppNetworkImage(
                                images[
                                    _currentIndex.clamp(0, images.length - 1)],
                              )
                            : Container(
                                color: Theme.of(context).colorScheme.surface,
                                child: Icon(Icons.image,
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    size: 50),
                              ),
                      ),

                      /// SOFT DARK GRADIENT
                      Positioned.fill(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Theme.of(context)
                                    .colorScheme
                                    .surface
                                    .withValues(alpha: 0.45),
                                Colors.transparent,
                                Theme.of(context)
                                    .colorScheme
                                    .surface
                                    .withValues(alpha: 0.75),
                              ],
                            ),
                          ),
                        ),
                      ),

                      /// TOP BUTTONS
                      Positioned(
                        top: 60,
                        left: 20,
                        right: 20,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            /// BACK BUTTON
                            GestureDetector(
                              onTap: () => Navigator.pop(context),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(
                                  color: AppColors.accentBlue,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.arrow_back,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),

                            /// SHARE BUTTON
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: const BoxDecoration(
                                color: AppColors.accentBlue,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.share,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),

                      /// FLOATING THUMBNAILS
                      if (images.length > 1)
                        Positioned(
                          bottom: 30,
                          left: 20,
                          right: 20,
                          child: SizedBox(
                            height: 85,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: images.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(width: 14),
                              itemBuilder: (context, index) {
                                final isActive = index == _currentIndex;

                                return GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _currentIndex = index;
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    width: 110,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: isActive
                                            ? Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                            : Colors.transparent,
                                        width: 3,
                                      ),
                                      boxShadow: [
                                        if (isActive)
                                          BoxShadow(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .surface
                                                .withValues(alpha: 0.4),
                                            blurRadius: 12,
                                          ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(16),
                                      child: AppNetworkImage(images[index]),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                /// ================= DETAILS SECTION =================
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.room["room_name"]?.toString() ?? "Room",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      Text(
                        widget.service["address"]?.toString() ?? "",
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.6),
                        ),
                      ),

                      const SizedBox(height: 25),

                      Text(
                        "Description",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      ExpandableDescription(
                        text: widget.room["description"] ?? "",
                      ),

                      const SizedBox(height: 30),

                      /// FACILITIES
                      Text(
                        "Facilities",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 10),

                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: roomFacilities.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3, // 4 per row like screenshot
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          childAspectRatio: 1.0,
                        ),
                        itemBuilder: (context, index) {
                          final facility = roomFacilities[index];

                          return Container(
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(22),
                              boxShadow: [
                                BoxShadow(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surface
                                      .withValues(alpha: 0.5),
                                  blurRadius: 12,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _getFacilityIcon(facility["name"]),
                                  color: AppColors.accentBlue,
                                  size: 20,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  facility["name"]?.toString() ?? "",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.onSurface,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                  ),
                                )
                              ],
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 40),

                      Text(
                        "Other Room Category",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 20),

                      SizedBox(
                        height: 150,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: widget.allRooms.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 14),
                          itemBuilder: (context, index) {
                            final otherRoom = widget.allRooms[index];

                            if (otherRoom["id"] == widget.room["id"]) {
                              return const SizedBox(); // Skip current room
                            }

                            final imageUrl = ApiService.absoluteUrl(
                                    otherRoom["room_image_url"] ??
                                        otherRoom["room_image"]) ??
                                "";

                            return GestureDetector(
                              onTap: () {
                                Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BookingScreen(
                                      service: widget.service,
                                      room: otherRoom,
                                      images: widget.images,
                                      allRooms: widget.allRooms,
                                    ),
                                  ),
                                );
                              },
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Stack(
                                  children: [
                                    AppNetworkImage(
                                      imageUrl,
                                      width: 180,
                                      height: 150,
                                    ),
                                    Positioned(
                                      bottom: 10,
                                      left: 10,
                                      child: Text(
                                        otherRoom["room_name"]?.toString() ??
                                            "",
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    )
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ],
            ),

            /// ================= BOTTOM PRICE BAR =================
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: const BoxDecoration(
                  color: Color(0xFFE7F6FF),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: "₦$price ",
                            style: const TextStyle(
                              color: AppColors.accentBlue,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextSpan(
                            text: "/night",
                            style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton(
                        onPressed: () async {
                          final isLoggedIn = await AuthService.isLoggedIn();

                          if (!isLoggedIn) {
                            // ❌ Not logged in → go to Login
                            Navigator.pushNamed(context, "/login");
                          } else {
                            // ✅ Logged in → go to Payment Screen
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PaymentMethodScreen(
                                  service: widget.service,
                                  room: widget.room,
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.accentBlue,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: Text(
                          "Check in",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    )
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _getFacilityIcon(String? name) {
    final lower = name?.toLowerCase() ?? "";

    if (lower.contains("wifi")) return Icons.wifi;
    if (lower.contains("breakfast")) return Icons.free_breakfast;
    if (lower.contains("gym")) return Icons.fitness_center;
    if (lower.contains("pool")) return Icons.pool;
    if (lower.contains("parking")) return Icons.local_parking;
    if (lower.contains("air")) return Icons.ac_unit;
    if (lower.contains("tv")) return Icons.tv;
    if (lower.contains("restaurant")) return Icons.restaurant;
    if (lower.contains("elevator")) return Icons.elevator;
    if (lower.contains("rise")) return Icons.apartment;

    return Icons.check_circle_outline;
  }
}
