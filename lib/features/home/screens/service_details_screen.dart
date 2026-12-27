import 'package:flutter/material.dart';
import '../../../core/widgets/status_bar_scrim.dart';
import '../../../core/widgets/app_network_image.dart';
import '../../../core/services/api_service.dart';
import '../../../core/theme/app_colors.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'booking_screen.dart';
import '../../../core/widgets/app_feedback.dart';

class ServiceDetailsScreen extends StatefulWidget {
  final int serviceId;

  /// Opened by the field agent who registered the business: shows it even
  /// before approval, with its approval / payment status on top.
  final bool agentPreview;

  /// Opens the agent's progress / billing screen from the status banner.
  final VoidCallback? onOpenProgress;

  const ServiceDetailsScreen({
    super.key,
    required this.serviceId,
    this.agentPreview = false,
    this.onOpenProgress,
  });

  @override
  State<ServiceDetailsScreen> createState() => _ServiceDetailsScreenState();
}

class ExpandableText extends StatefulWidget {
  final String text;
  final int maxLines;

  const ExpandableText({
    super.key,
    required this.text,
    this.maxLines = 4,
  });

  @override
  State<ExpandableText> createState() => _ExpandableTextState();
}

class _ExpandableTextState extends State<ExpandableText> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final muted =
        Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.8);
    final style = TextStyle(color: muted, height: 1.6);
    final text = widget.text.trim();

    if (text.isEmpty) {
      return Text(
        "No description has been added for this business yet.",
        style: style.copyWith(fontStyle: FontStyle.italic),
      );
    }

    return LayoutBuilder(builder: (context, constraints) {
      // Only offer "Read More" when the text is longer than the preview.
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        maxLines: widget.maxLines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: constraints.maxWidth);
      final overflows = painter.didExceedMaxLines;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            maxLines: _expanded ? null : widget.maxLines,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: style,
          ),
          if (overflows) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Text(
                _expanded ? "Read Less" : "Read More",
                style: const TextStyle(
                  color: AppColors.accentBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      );
    });
  }
}

class _ServiceDetailsScreenState extends State<ServiceDetailsScreen>
    with SingleTickerProviderStateMixin {
  late Future<Map<String, dynamic>> _future;
  late TabController _tabController;
  late Future<List<dynamic>> _roomsFuture;
  List<dynamic> _rooms = [];
  Map<String, dynamic>? _selectedRoom;

  @override
  void initState() {
    super.initState();
    _future = ApiService.fetchServiceDetails(widget.serviceId,
        asAgent: widget.agentPreview);
    _tabController = TabController(length: 3, vsync: this);
    _roomsFuture = ApiService.fetchRoomCategories(widget.serviceId,
        asAgent: widget.agentPreview);

    _tabController.addListener(() {
      setState(() {});
    });
  }

  /// Status for the registering agent: waiting for approval, approved with
  /// the registration fee still due (pay), approved, or rejected.
  Widget _agentStatusBanner(Map<String, dynamic> view) {
    final status = (view["status"] ?? "").toString().toLowerCase();
    final fee =
        double.tryParse(view["registration_fee"]?.toString() ?? "") ?? 0;
    const paidStatuses = {
      "paid",
      "completed",
      "complete",
      "success",
      "successful",
      "confirmed"
    };
    final paid = paidStatuses.contains(
            (view["payment_status"] ?? "").toString().toLowerCase()) ||
        (view.containsKey("registration_fee") && fee <= 0);
    final approved = status == "approved" || status == "onboarded";

    late final Color color;
    late final IconData icon;
    late final String title;
    late final String message;
    String? action;

    if (status == "rejected") {
      color = Colors.red;
      icon = Icons.cancel_outlined;
      title = "Not approved";
      message =
          "The State Administrator did not approve this business. Contact them for the reason.";
    } else if (approved && !paid) {
      color = Colors.orange;
      icon = Icons.payments_outlined;
      title = "Approved – registration fee due";
      message = fee > 0
          ? "Pay ₦${fee.toStringAsFixed(0)} to complete registration. The owner can also pay from their DisNaija dashboard."
          : "Pay the registration fee to complete registration. The owner can also pay from their DisNaija dashboard.";
      action = "Pay / view bill";
    } else if (approved) {
      color = Colors.green;
      icon = Icons.verified;
      title = status == "onboarded" ? "Approved and onboarded" : "Approved";
      message =
          "Registration is complete and paid. This business is live on DisNaija.";
      action = "View bill";
    } else if (view.isEmpty) {
      color = Colors.grey;
      icon = Icons.info_outline;
      title = "Status not available";
      message =
          "Pull down or reopen this page when you are online to see the approval status.";
    } else {
      color = Colors.blue;
      icon = Icons.hourglass_top;
      title = "Submitted – waiting for approval";
      message =
          "Guests will see this business once the State Administrator approves it.";
      action = "View bill";
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: color,
                        fontSize: 15)),
                const SizedBox(height: 4),
                Text(message, style: const TextStyle(fontSize: 13)),
                if (view["invoice_number"] != null) ...[
                  const SizedBox(height: 4),
                  Text("Reference: ${view["invoice_number"]}",
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600)),
                ],
                if (action != null && widget.onOpenProgress != null) ...[
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: widget.onOpenProgress,
                    icon: const Icon(Icons.receipt_long, size: 18),
                    label: Text(action),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _errorState(
              "This business could not be loaded. It may no longer be listed, or you may be offline.",
              () => setState(() {
                _future = ApiService.fetchServiceDetails(widget.serviceId,
                    asAgent: widget.agentPreview);
                _roomsFuture = ApiService.fetchRoomCategories(widget.serviceId,
                    asAgent: widget.agentPreview);
              }),
            );
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final data = snapshot.data!;
          final service = Map<String, dynamic>.from(data["service"] ?? {});
          final images = <String>[
            ...List<dynamic>.from(data["images"] ?? [])
                .map((e) =>
                    ApiService.absoluteUrl(e is Map ? e["image_path"] : e))
                .whereType<String>(),
          ];
          if (images.isEmpty) {
            final logo = ApiService.absoluteUrl(service["company_logo"]);
            images.add(logo ?? "");
          }
          if (_currentIndex >= images.length) {
            _currentIndex = 0;
          }

          return StatusBarScrim(
            threshold: 380,
            child: CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: _buildTopSection(images),
                ),
                if (widget.agentPreview)
                  SliverToBoxAdapter(
                    child: _agentStatusBanner(
                      data["agent_view"] is Map
                          ? Map<String, dynamic>.from(data["agent_view"])
                          : const {},
                    ),
                  ),
                SliverToBoxAdapter(
                  child: Container(
                    color: Theme.of(context).colorScheme.surface,
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        /// TITLE + RATING
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                service["business_name"]?.toString() ?? "",
                                style: TextStyle(
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                const Icon(Icons.star,
                                    color: Colors.yellow, size: 18),
                                const SizedBox(width: 4),
                                Text(
                                  ApiService.toDouble(service["rating"])
                                      .toStringAsFixed(1),
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface),
                                ),
                              ],
                            )
                          ],
                        ),

                        const SizedBox(height: 10),

                        /// ADDRESS + DISCOUNT
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.6),
                                size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                [
                                  service["address"],
                                  service["lga_name"],
                                  service["state_name"],
                                ]
                                    .where((e) =>
                                        e != null &&
                                        e.toString().trim().isNotEmpty)
                                    .join(", "),
                                style: TextStyle(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.6),
                                ),
                              ),
                            ),
                            if (ApiService.toDouble(service["min_price"]) > 0)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: AppColors.accentBlue
                                      .withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  "From ₦${ApiService.toDouble(service["min_price"]).toStringAsFixed(0)}",
                                  style: const TextStyle(
                                    color: AppColors.accentBlue,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              )
                          ],
                        ),

                        const SizedBox(height: 25),

                        /// ================= CUSTOM TAB BAR =================
                        Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: TabBar(
                            controller: _tabController,
                            indicator: BoxDecoration(
                              color: AppColors.accentBlue,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            labelColor: Theme.of(context).colorScheme.onPrimary,
                            unselectedLabelColor: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6),
                            indicatorSize: TabBarIndicatorSize.tab,
                            tabs: const [
                              Tab(text: "Overview"),
                              Tab(text: "Gallery"),
                              Tab(text: "Live Map"),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),

                        /// ================= TAB CONTENT =================
                        // Overview grows with its content (no empty gap);
                        // gallery and map get a fixed height.
                        <Widget Function()>[
                          /// OVERVIEW
                          () => SizedBox(
                                width: double.infinity,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    /// DESCRIPTION
                                    ExpandableText(
                                      text: service["description"] ?? "",
                                      maxLines: 5,
                                    ),

                                    const SizedBox(height: 30),

                                    /// ROOM CATEGORY TITLE
                                    Text(
                                      "Room Category",
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),

                                    const SizedBox(height: 6),

                                    Text(
                                      widget.agentPreview
                                          ? "Room types and rates registered for this business"
                                          : "Choose any room of your choice",
                                      style: TextStyle(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurface
                                            .withValues(alpha: 0.6),
                                        fontSize: 13,
                                      ),
                                    ),

                                    const SizedBox(height: 20),

                                    FutureBuilder<List<dynamic>>(
                                      future: _roomsFuture,
                                      builder: (context, snapshot) {
                                        if (snapshot.hasError) {
                                          return Column(
                                            children: [
                                              Text(
                                                "Rooms could not be loaded.",
                                                style: TextStyle(
                                                    color: Theme.of(context)
                                                        .colorScheme
                                                        .onSurface
                                                        .withValues(
                                                            alpha: 0.6)),
                                              ),
                                              TextButton(
                                                onPressed: () => setState(() {
                                                  _roomsFuture = ApiService
                                                      .fetchRoomCategories(
                                                          widget.serviceId,
                                                          asAgent: widget
                                                              .agentPreview);
                                                }),
                                                child: const Text("Try again"),
                                              ),
                                            ],
                                          );
                                        }

                                        if (!snapshot.hasData) {
                                          return const Center(
                                            child: CircularProgressIndicator(),
                                          );
                                        }

                                        final rooms = snapshot.data!;
                                        _rooms = rooms;

                                        if (rooms.isEmpty) {
                                          return Text(
                                            widget.agentPreview
                                                ? "No room types have been added for this business yet."
                                                : "No rooms are available for booking at the moment.",
                                            style: TextStyle(
                                                color: Theme.of(context)
                                                    .colorScheme
                                                    .onSurface
                                                    .withValues(alpha: 0.6)),
                                          );
                                        }

                                        return Column(
                                          children: rooms.map((room) {
                                            final imageUrl =
                                                ApiService.absoluteUrl(room[
                                                            "room_image_url"] ??
                                                        room["room_image"]) ??
                                                    "";
                                            final maxGuests = ApiService.toInt(
                                                room["max_guests"]);
                                            final available = room.containsKey(
                                                    "available_rooms")
                                                ? ApiService.toInt(
                                                    room["available_rooms"])
                                                : null;

                                            return GestureDetector(
                                              // Agents only view rooms; they cannot book.
                                              onTap: widget.agentPreview
                                                  ? null
                                                  : () {
                                                      setState(() {
                                                        if (_selectedRoom?[
                                                                "id"] ==
                                                            room["id"]) {
                                                          _selectedRoom = null;
                                                        } else {
                                                          _selectedRoom = room;
                                                        }
                                                      });
                                                    },
                                              child: Container(
                                                margin: const EdgeInsets.only(
                                                    bottom: 16),
                                                padding:
                                                    const EdgeInsets.all(16),
                                                decoration: BoxDecoration(
                                                  color: _selectedRoom?["id"] ==
                                                          room["id"]
                                                      ? AppColors.accentBlue
                                                          .withValues(
                                                              alpha: 0.12)
                                                      : Theme.of(context)
                                                          .colorScheme
                                                          .surface,
                                                  borderRadius:
                                                      BorderRadius.circular(18),
                                                  border: Border.all(
                                                    color: _selectedRoom?[
                                                                "id"] ==
                                                            room["id"]
                                                        ? AppColors.accentBlue
                                                        : Colors.transparent,
                                                    width: 1.5,
                                                  ),
                                                ),

                                                /// ✅ Container takes ONE child → use Row
                                                child: Row(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    /// ROOM IMAGE
                                                    ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12),
                                                      child: Image.network(
                                                        imageUrl,
                                                        width: 80,
                                                        height: 90,
                                                        fit: BoxFit.cover,
                                                        errorBuilder:
                                                            (_, __, ___) =>
                                                                Container(
                                                          width: 80,
                                                          height: 90,
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .surface
                                                                  .withValues(
                                                                      alpha:
                                                                          0.5),
                                                          child: Icon(
                                                            Icons.image,
                                                            color: Theme.of(
                                                                    context)
                                                                .colorScheme
                                                                .onSurface,
                                                          ),
                                                        ),
                                                      ),
                                                    ),

                                                    const SizedBox(width: 14),

                                                    /// ROOM INFO
                                                    Expanded(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          Text(
                                                            room["room_name"] ??
                                                                "",
                                                            style: TextStyle(
                                                              color: Theme.of(
                                                                      context)
                                                                  .colorScheme
                                                                  .onSurface,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              fontSize: 15,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                              height: 4),
                                                          Text(
                                                            "₦${ApiService.toDouble(room["price"]).toStringAsFixed(0)} / night",
                                                            style: TextStyle(
                                                              color: Theme.of(
                                                                      context)
                                                                  .colorScheme
                                                                  .onSurface,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                              height: 4),
                                                          Text(
                                                            [
                                                              if (maxGuests > 0)
                                                                "Up to $maxGuests guest(s)",
                                                              if (available !=
                                                                  null)
                                                                available > 0
                                                                    ? "$available available tonight"
                                                                    : "Fully booked tonight",
                                                            ].join(" · "),
                                                            style: TextStyle(
                                                              fontSize: 12,
                                                              color: available ==
                                                                      0
                                                                  ? Colors.red
                                                                  : Theme.of(
                                                                          context)
                                                                      .colorScheme
                                                                      .onSurface
                                                                      .withValues(
                                                                          alpha:
                                                                              0.7),
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                              height: 8),
                                                          Text(
                                                            room["description"] ??
                                                                "",
                                                            maxLines: 2,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: TextStyle(
                                                              color: Theme.of(
                                                                      context)
                                                                  .colorScheme
                                                                  .onSurface
                                                                  .withValues(
                                                                      alpha:
                                                                          0.6),
                                                              fontSize: 13,
                                                              height: 1.5,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          }).toList(),
                                        );
                                      },
                                    ),

                                    const SizedBox(height: 30),
                                  ],
                                ),
                              ),

                          /// GALLERY
                          () => SizedBox(
                              height: 500, child: _buildGalleryTab(images)),

                          /// LIVE MAP
                          () => SizedBox(
                              height: 500, child: _buildLiveMapTab(service)),
                        ][_tabController.index](),

                        /// ================= CONTACT SECTION (ONLY OVERVIEW) =================
                        if (_tabController.index == 0) ...[
                          const SizedBox(height: 35),
                          Text(
                            "Contact Details",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 20),
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Row(
                              children: [
                                AppAvatar(
                                  url: service["owner_image"],
                                  radius: 30,
                                  backgroundColor: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.2),
                                  fallback: Icon(Icons.person,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        service["owner_name"] ?? "Owner",
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        service["owner_phone"] ?? "",
                                        style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface
                                              .withValues(alpha: 0.6),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: AppColors.accentBlue,
                                  child: Icon(Icons.chat,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface),
                                ),
                                const SizedBox(width: 12),
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: AppColors.accentBlue,
                                  child: Icon(Icons.phone,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface),
                                ),
                              ],
                            ),
                          ),
                        ],

                        /// ================= SINGLE GLOBAL VIEW MAP BUTTON =================
                        const SizedBox(height: 35),

                        SizedBox(
                          width: double.infinity,
                          height: 55,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.accentBlue,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              if (_selectedRoom == null) {
                                // Open map if no room selected
                                final lat = double.tryParse(
                                    service["latitude"].toString());
                                final lng = double.tryParse(
                                    service["longitude"].toString());

                                if (lat == null || lng == null) {
                                  AppFeedback.info(context,
                                      "The map location for this business has not been added yet.");
                                  return;
                                }

                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => HotelMapScreen(
                                      service: service,
                                      images: images,
                                      latitude: lat,
                                      longitude: lng,
                                    ),
                                  ),
                                );
                              } else {
                                // Open booking screen
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => BookingScreen(
                                      service: service,
                                      room: _selectedRoom!,
                                      images: images,
                                      allRooms:
                                          _rooms, // Pass all rooms if needed in booking screen
                                    ),
                                  ),
                                );
                              }
                            },
                            child: Text(
                              _selectedRoom == null
                                  ? "View Map Location"
                                  : "Book Now",
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontWeight: FontWeight.w600,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  int _currentIndex = 0;

  Widget _errorState(String message, VoidCallback onRetry) {
    return SafeArea(
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          Expanded(
            child: AppStateView.error(
              title: "Business not available",
              error: message,
              onRetry: onRetry,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopSection(List images) {
    return SizedBox(
      height: 420,
      child: Stack(
        children: [
          /// MAIN IMAGE
          Positioned.fill(
            child: AppNetworkImage(images[_currentIndex]),
          ),

          /// DARK OVERLAY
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
                        .withValues(alpha: 0.4),
                    Colors.transparent,
                    Theme.of(context)
                        .colorScheme
                        .surface
                        .withValues(alpha: 0.7),
                  ],
                ),
              ),
            ),
          ),

          /// TOP BUTTONS
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                /// BACK BUTTON
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.accentBlue,
                    child: Icon(Icons.arrow_back,
                        color: Theme.of(context).colorScheme.onSurface),
                  ),
                ),

                /// SHARE BUTTON
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.accentBlue,
                  child: Icon(Icons.share,
                      color: Theme.of(context).colorScheme.onSurface),
                ),
              ],
            ),
          ),

          /// THUMBNAILS
          Positioned(
            bottom: 25,
            left: 20,
            right: 20,
            child: SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: images.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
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
                      width: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isActive
                              ? Theme.of(context).colorScheme.onSurface
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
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
    );
  }

  Widget _buildGalleryTab(List images) {
    return Stack(
      children: [
        /// GRID
        GridView.builder(
          padding: const EdgeInsets.only(bottom: 80),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 0.75,
          ),
          itemCount: images.length,
          itemBuilder: (context, index) {
            return ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  /// IMAGE
                  Positioned.fill(
                    child: AppNetworkImage(images[index]),
                  ),

                  /// HEART ICON
                  Positioned(
                    top: 12,
                    right: 12,
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surface
                            .withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.favorite_border,
                        color: Theme.of(context).colorScheme.onSurface,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  // ================= MAP STATE VARIABLES =================

  // ignore: unused_field
  GoogleMapController? _mapController;
  Set<Polyline> _polylines = {};
  // ignore: unused_field, prefer_final_fields
  Set<Marker> _markers = {};
  Position? _currentPosition;

  // ignore: unused_field
  String _distance = "";
  String _duration = "";
  String _travelMode = "driving";

// ================= MAIN LIVE MAP TAB =================

  Widget _buildLiveMapTab(Map service) {
    final double lat = double.tryParse(service["latitude"].toString()) ?? 0.0;
    final double lng = double.tryParse(service["longitude"].toString()) ?? 0.0;

    final LatLng destination = LatLng(lat, lng);

    return FutureBuilder(
      future: _initLocation(),
      builder: (context, snapshot) {
        if (_currentPosition == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final LatLng origin = LatLng(
          _currentPosition!.latitude,
          _currentPosition!.longitude,
        );

        return Column(
          children: [
            /// ================= MAP CARD =================
            Container(
              height: 380,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context)
                        .colorScheme
                        .surface
                        .withValues(alpha: 0.3),
                    blurRadius: 15,
                  )
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Stack(
                  children: [
                    /// GOOGLE MAP
                    GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: origin,
                        zoom: 13,
                      ),
                      markers: {
                        Marker(
                          markerId: const MarkerId("origin"),
                          position: origin,
                          icon: BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueRed),
                        ),
                        Marker(
                          markerId: const MarkerId("destination"),
                          position: destination,
                          icon: BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueAzure),
                        ),
                      },
                      polylines: _polylines,
                      zoomControlsEnabled: false,
                      myLocationButtonEnabled: false,
                      gestureRecognizers: <Factory<
                          OneSequenceGestureRecognizer>>{
                        Factory<OneSequenceGestureRecognizer>(
                          () => EagerGestureRecognizer(),
                        ),
                      },
                      onMapCreated: (controller) async {
                        _mapController = controller;
                        await _drawRoute(origin, destination);
                      },
                    ),

                    /// TIME BADGE
                    if (_duration.isNotEmpty)
                      Positioned(
                        top: 20,
                        left: 20,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surface
                                .withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Text(
                            _duration,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),

                    /// LAT LNG CARD
                    Positioned(
                      bottom: 15,
                      right: 15,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surface
                              .withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          "Lat ${lat.toStringAsFixed(2)}\nLng ${lng.toStringAsFixed(2)}",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurface,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),

                    /// FULL SCREEN BUTTON
                    Positioned(
                      top: 15,
                      right: 15,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => FullScreenMapPage(
                                origin: origin,
                                destination: destination,
                                polylines: _polylines,
                                travelMode: _travelMode,
                              ),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surface
                                .withValues(alpha: 0.6),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.fullscreen,
                            color: Theme.of(context).colorScheme.onSurface,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            /// ================= TRANSPORT BUTTONS =================
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _transportButton(Icons.directions_car, "Drive", "driving"),
                _transportButton(Icons.directions_walk, "Walk", "walking"),
                _transportButton(Icons.directions_bus, "Bus", "transit"),
                _transportButton(Icons.flight, "Plane", "driving"),
              ],
            ),

            const SizedBox(height: 25),
          ],
        );
      },
    );
  }

// ================= MODE BUTTON =================

  Widget _transportButton(IconData icon, String label, String mode) {
    final bool isSelected = _travelMode == mode;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _travelMode = mode;
          });
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color:
                isSelected ? const Color(0xFF22A6D5) : const Color(0xFFE4F1F7),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                color: isSelected
                    ? Theme.of(context).colorScheme.onSurface
                    : Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: isSelected
                      ? Theme.of(context).colorScheme.onSurface
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

// ================= DRAW ROUTE =================

  Future<void> _drawRoute(LatLng origin, LatLng destination) async {
    final url = "$baseUrl/get_route.php"
        "?origin=${origin.latitude},${origin.longitude}"
        "&destination=${destination.latitude},${destination.longitude}"
        "&mode=$_travelMode";

    final response = await http.get(ApiService.freshUri(Uri.parse(url)));
    final data = json.decode(response.body);

    if (data["routes"].isEmpty) return;

    if (!mounted) return;
    final points = data["routes"][0]["overview_polyline"]["points"];

    setState(() {
      _distance = data["routes"][0]["legs"][0]["distance"]["text"];
      _duration = data["routes"][0]["legs"][0]["duration"]["text"];
    });

    PolylinePoints polylinePoints = PolylinePoints();
    List<PointLatLng> result = polylinePoints.decodePolyline(points);

    List<LatLng> polylineCoordinates =
        result.map((p) => LatLng(p.latitude, p.longitude)).toList();

    setState(() {
      _polylines = {
        Polyline(
          polylineId: const PolylineId("route"),
          color: AppColors.accentBlue,
          width: 6,
          points: polylineCoordinates,
        )
      };
    });
  }

// ================= INIT LOCATION =================

  Future<void> _initLocation() async {
    LocationPermission permission = await Geolocator.requestPermission();

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
  }
}

class FullScreenMapPage extends StatefulWidget {
  final LatLng origin;
  final LatLng destination;
  final Set<Polyline> polylines;
  final String travelMode;

  const FullScreenMapPage({
    super.key,
    required this.origin,
    required this.destination,
    required this.polylines,
    required this.travelMode,
  });

  @override
  State<FullScreenMapPage> createState() => _FullScreenMapPageState();
}

class _FullScreenMapPageState extends State<FullScreenMapPage> {
  GoogleMapController? _controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: widget.origin,
              zoom: 14,
            ),
            markers: {
              Marker(
                markerId: const MarkerId("origin"),
                position: widget.origin,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueRed),
              ),
              Marker(
                markerId: const MarkerId("destination"),
                position: widget.destination,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure),
              ),
            },
            polylines: widget.polylines,
            myLocationEnabled: true,
            zoomControlsEnabled: false,
            onMapCreated: (controller) {
              _controller = controller;

              final bounds = LatLngBounds(
                southwest: LatLng(
                  widget.origin.latitude < widget.destination.latitude
                      ? widget.origin.latitude
                      : widget.destination.latitude,
                  widget.origin.longitude < widget.destination.longitude
                      ? widget.origin.longitude
                      : widget.destination.longitude,
                ),
                northeast: LatLng(
                  widget.origin.latitude > widget.destination.latitude
                      ? widget.origin.latitude
                      : widget.destination.latitude,
                  widget.origin.longitude > widget.destination.longitude
                      ? widget.origin.longitude
                      : widget.destination.longitude,
                ),
              );

              _controller?.animateCamera(
                CameraUpdate.newLatLngBounds(bounds, 80),
              );
            },
          ),

          /// CLOSE BUTTON
          Positioned(
            top: 50,
            left: 20,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surface
                      .withValues(alpha: 0.7),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "3.0 · 12 reviews", or "Not rated yet".
String _ratingLabel(Map service) {
  final rating = double.tryParse(service["rating"]?.toString() ?? "") ?? 0;
  final reviews = int.tryParse((service["total_reviews"] ??
                  service["reviews_count"] ??
                  service["review_count"])
              ?.toString() ??
          "") ??
      0;
  if (rating <= 0) return "Not rated yet";
  final r = rating.toStringAsFixed(1);
  return reviews > 0
      ? "$r · $reviews review${reviews == 1 ? "" : "s"}"
      : "$r rating";
}

class HotelMapScreen extends StatefulWidget {
  final Map service;
  final List images; // ✅ ADD THIS
  final double latitude;
  final double longitude;

  const HotelMapScreen({
    super.key,
    required this.service,
    required this.images,
    required this.latitude,
    required this.longitude,
  });

  @override
  State<HotelMapScreen> createState() => _HotelMapScreenState();
}

class _HotelMapScreenState extends State<HotelMapScreen> {
  GoogleMapController? _controller;
  bool _isNavigating = false;
  final TextEditingController _searchController = TextEditingController();
  Position? _currentPosition;
  Set<Polyline> _polylines = {};
  // ignore: unused_field
  String _duration = "";

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  Future<void> _initLocation() async {
    LocationPermission permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    _currentPosition = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final destination = LatLng(widget.latitude, widget.longitude);

    if (_currentPosition == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final origin = LatLng(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
    );

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      body: Stack(
        children: [
          /// ================= MAP =================
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: origin,
              zoom: 13,
            ),
            markers: {
              Marker(
                markerId: const MarkerId("origin"),
                position: origin,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueRed),
              ),
              Marker(
                markerId: const MarkerId("destination"),
                position: destination,
                icon: BitmapDescriptor.defaultMarkerWithHue(
                    BitmapDescriptor.hueAzure),
              ),
            },
            polylines: _polylines,
            zoomControlsEnabled: false,
            myLocationEnabled: true,
            // Keep Google's buttons clear of the search bar and the card.
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + 110,
              bottom: 330,
            ),
            onMapCreated: (controller) {
              _controller = controller;
              _drawRoute(origin, destination);
            },
          ),

          /// ================= TOP BAR =================
          Positioned(
            top: 50,
            left: 20,
            right: 20,
            child: Row(
              children: [
                /// BACK
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: CircleAvatar(
                    backgroundColor: Color(0xFF22A6D5),
                    child: Icon(Icons.arrow_back,
                        color: Theme.of(context).colorScheme.onSurface),
                  ),
                ),

                const SizedBox(width: 12),

                /// SEARCH FIELD
                Expanded(
                  child: Container(
                    height: 45,
                    padding: const EdgeInsets.symmetric(horizontal: 15),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surface
                          .withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: TextField(
                      controller: _searchController,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: "Search location",
                        hintStyle: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6)),
                        icon: Icon(Icons.search,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.6)),
                      ),
                      onSubmitted: (value) {},
                    ),
                  ),
                ),

                const SizedBox(width: 12),

                /// FILTER BUTTON
                GestureDetector(
                  onTap: _openFilterSheet,
                  child: CircleAvatar(
                    backgroundColor: Color(0xFF22A6D5),
                    child: Icon(Icons.tune,
                        color: Theme.of(context).colorScheme.onSurface),
                  ),
                ),
              ],
            ),
          ),

          /// ================= BOTTOM CARD =================
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            bottom: _isNavigating ? -300 : 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: const [
                  BoxShadow(color: Colors.black26, blurRadius: 16),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// IMAGE
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: widget.images.isNotEmpty
                        ? Image.network(
                            widget.images.first,
                            height: 120,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Icon(
                                Icons.broken_image,
                                color: Theme.of(context).colorScheme.onSurface),
                          )
                        : Container(
                            height: 120,
                            color: Colors.grey.shade800,
                            child: Center(
                              child: Icon(Icons.image,
                                  color:
                                      Theme.of(context).colorScheme.onSurface),
                            ),
                          ),
                  ),

                  const SizedBox(height: 15),

                  Text(
                    widget.service["business_name"],
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 6),

                  Row(
                    children: [
                      Icon(Icons.star, color: Colors.yellow, size: 16),
                      SizedBox(width: 5),
                      Text(_ratingLabel(widget.service),
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6),
                              fontSize: 12)),
                    ],
                  ),

                  const SizedBox(height: 15),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF22A6D5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        setState(() {
                          _isNavigating = true; // ✅ Hide bottom card
                        });

                        _controller?.animateCamera(
                          CameraUpdate.newCameraPosition(
                            CameraPosition(
                              target: widget.latitude != 0 &&
                                      widget.longitude != 0
                                  ? LatLng(widget.latitude, widget.longitude)
                                  : LatLng(_currentPosition!.latitude,
                                      _currentPosition!.longitude),
                              zoom: 16,
                              tilt: 50,
                            ),
                          ),
                        );
                      },
                      child: const Text("Directions",
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor:
          Theme.of(context).colorScheme.surface.withValues(alpha: 0.9),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Filter Options",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 20),
              _filterOption("Nearest"),
              _filterOption("Highest Rating"),
              _filterOption("Lowest Price"),
              _filterOption("Most Popular"),
              const SizedBox(height: 20),
            ],
          ),
        );
      },
    );
  }

  Widget _filterOption(String title) {
    return ListTile(
      title: Text(
        title,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
      ),
      onTap: () {
        Navigator.pop(context);
      },
    );
  }

  Future<void> _drawRoute(LatLng origin, LatLng destination) async {
    final uri = Uri.parse("$baseUrl/get_route.php").replace(queryParameters: {
      "origin": "${origin.latitude},${origin.longitude}",
      "destination": "${destination.latitude},${destination.longitude}",
    });

    final response = await http.get(ApiService.freshUri(uri));
    final data = jsonDecode(response.body);

    if (data["routes"] == null || data["routes"].isEmpty) return;

    if (!mounted) return;
    final points = data["routes"][0]["overview_polyline"]["points"];
    final duration = data["routes"][0]["legs"][0]["duration"]["text"];

    setState(() {
      _duration = duration;
    });

    PolylinePoints polylinePoints = PolylinePoints();
    List<PointLatLng> result = polylinePoints.decodePolyline(points);

    List<LatLng> polylineCoordinates =
        result.map((point) => LatLng(point.latitude, point.longitude)).toList();

    setState(() {
      _polylines = {
        Polyline(
          polylineId: const PolylineId("route"),
          color: Colors.red,
          width: 5,
          points: polylineCoordinates,
        )
      };
    });
  }
}
