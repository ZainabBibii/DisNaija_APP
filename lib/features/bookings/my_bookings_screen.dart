import 'package:flutter/material.dart';

import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_feedback.dart';
import '../../core/widgets/app_network_image.dart';

/// The logged-in user's bookings.
///
/// With [asNotifications] the same data is shown as a feed of booking
/// updates (confirmed, awaiting payment, cancelled) behind the bell icon.
class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key, this.asNotifications = false});

  final bool asNotifications;

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  final List<Map<String, dynamic>> _items = [];
  int _page = 1;
  int _totalPages = 1;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool more = false}) async {
    if (more) {
      if (_loadingMore || _page >= _totalPages) return;
      setState(() => _loadingMore = true);
    } else {
      setState(() {
        _loading = _items.isEmpty;
        _error = null;
      });
    }
    try {
      final page = more ? _page + 1 : 1;
      final data = await ApiService.fetchMyBookings(page: page);
      final list = (data["bookings"] as List? ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        if (!more) _items.clear();
        _items.addAll(list);
        _page = page;
        _totalPages = ApiService.toInt(data["total_pages"], 1);
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        if (!more) _error = e;
      });
      if (more) AppFeedback.error(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.asNotifications ? "Notifications" : "My bookings";
    return Scaffold(
      appBar: AppBar(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        centerTitle: false,
      ),
      body: RefreshIndicator(
        color: AppColors.accentBlue,
        onRefresh: () => _load(),
        child: _body(),
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty && _error.toString().toLowerCase().contains("session")) {
      return ListView(children: [
        const SizedBox(height: 80),
        AppStateView(
          icon: Icons.lock_clock_outlined,
          title: "Please log in again",
          message: "Your session has ended, for example because you logged in on another device.",
          actionLabel: "Log in",
          onAction: () async {
            final navigator = Navigator.of(context);
            await AuthService.logout();
            navigator.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
          },
        ),
      ]);
    }
    if (_error != null && _items.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 80),
        AppStateView.error(error: _error, onRetry: _load),
      ]);
    }
    if (_items.isEmpty) {
      return ListView(children: [
        const SizedBox(height: 80),
        AppStateView.empty(
          icon: widget.asNotifications
              ? Icons.notifications_none_outlined
              : Icons.luggage_outlined,
          title: widget.asNotifications
              ? "No notifications yet"
              : "No bookings yet",
          message: widget.asNotifications
              ? "Updates about your bookings and payments will appear here."
              : "When you book a room, it will appear here with its status and dates.",
        ),
      ]);
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) {
          _load(more: true);
        }
        return false;
      },
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: _items.length + (_loadingMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final b = _items[i];
          return widget.asNotifications
              ? _NotificationTile(booking: b, onTap: () => _showDetails(b))
              : _BookingCard(booking: b, onTap: () => _showDetails(b));
        },
      ),
    );
  }

  void _showDetails(Map<String, dynamic> b) {
    final status = BookingStatus.of(b);
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                (b["business_name"] ?? "Booking").toString(),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              _StatusChip(status: status),
              const SizedBox(height: 16),
              _row("Reference", b["booking_reference"]),
              _row("Room", b["room_name"]),
              _row("Guest", b["guest_name"]),
              _row("Check in", b["check_in"]),
              _row("Check out", b["check_out"]),
              _row("Nights", b["nights"]),
              _row("Rooms", b["rooms_booked"]),
              _row("Guests", b["guests"]),
              _row("Total", "₦${_money(b["total_amount"])}"),
              _row("Payment", _cap(b["payment_gateway"])),
              const SizedBox(height: 12),
              Text(
                status.description,
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, dynamic value) {
    final text = (value ?? "").toString().trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(label,
                style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6))),
          ),
          Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }
}

String _money(dynamic v) {
  final d = ApiService.toDouble(v, 0);
  final whole = d.truncate();
  final s = whole.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ',');
  final cents = ((d - whole).abs() * 100).round();
  return cents == 0 ? s : "$s.${cents.toString().padLeft(2, '0')}";
}

String _cap(dynamic v) {
  final s = (v ?? "").toString();
  if (s.isEmpty) return s;
  return s[0].toUpperCase() + s.substring(1);
}

/// Human-friendly view of a booking's payment/booking status.
class BookingStatus {
  const BookingStatus(this.label, this.color, this.icon, this.description, this.headline);

  final String label;
  final Color color;
  final IconData icon;
  final String description;
  final String headline;

  static BookingStatus of(Map b) {
    final pay = (b["payment_status"] ?? "").toString().toLowerCase();
    final st = (b["booking_status"] ?? "").toString().toLowerCase();
    final name = (b["business_name"] ?? "the property").toString();

    if (st == "cancelled" || st == "canceled" || pay == "failed") {
      return BookingStatus(
        "Cancelled",
        const Color(0xFFD32F2F),
        Icons.cancel_outlined,
        "This booking was cancelled or the payment did not go through. No room is reserved.",
        "Booking at $name was cancelled",
      );
    }
    if (st == "completed" || st == "checked_out") {
      return BookingStatus(
        "Completed",
        Colors.blueGrey,
        Icons.task_alt,
        "Your stay is complete. Thank you for booking with DisNaija.",
        "Your stay at $name is complete",
      );
    }
    if (pay == "paid" || st == "confirmed") {
      return BookingStatus(
        "Confirmed",
        const Color(0xFF2E7D32),
        Icons.check_circle_outline,
        "Payment received. Your room is reserved – show the reference at check-in.",
        "Booking at $name is confirmed",
      );
    }
    return BookingStatus(
      "Awaiting payment",
      Colors.orange,
      Icons.schedule,
      "The room is held while payment is pending. If payment is not completed, the booking is released.",
      "Payment pending for $name",
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final BookingStatus status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 14, color: status.color),
          const SizedBox(width: 4),
          Text(status.label,
              style: TextStyle(color: status.color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({required this.booking, required this.onTap});
  final Map<String, dynamic> booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = BookingStatus.of(booking);
    final location = [booking["lga_name"], booking["state_name"]]
        .where((e) => e != null && e.toString().isNotEmpty)
        .join(", ");
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AppNetworkImage(booking["service_images"], width: 78, height: 78),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (booking["business_name"] ?? "Booking").toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    if ((booking["room_name"] ?? "").toString().isNotEmpty)
                      Text(booking["room_name"].toString(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: colors.onSurface.withValues(alpha: 0.7))),
                    if (location.isNotEmpty)
                      Text(location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6))),
                    const SizedBox(height: 6),
                    Text(
                      "${booking["check_in"] ?? ""} → ${booking["check_out"] ?? ""}",
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _StatusChip(status: status),
                        const Spacer(),
                        Text("₦${_money(booking["total_amount"])}",
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, color: AppColors.accentBlue)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.booking, required this.onTap});
  final Map<String, dynamic> booking;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final status = BookingStatus.of(booking);
    final when = (booking["paid_at"] ?? booking["created_at"] ?? "").toString();
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: CircleAvatar(
          backgroundColor: status.color.withValues(alpha: 0.12),
          child: Icon(status.icon, color: status.color),
        ),
        title: Text(status.headline,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        subtitle: Text(
          [
            "Ref ${booking["booking_reference"] ?? ""}",
            if (when.length >= 16) when.substring(0, 16),
          ].join(" · "),
          style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6)),
        ),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}
