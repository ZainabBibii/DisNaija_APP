import 'package:flutter/material.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/theme/app_colors.dart';
import 'payment_webview.dart';

/// Guest details, dates and rooms for one room type, then hands over to the
/// payment gateway. The server prices the stay and checks availability; the
/// amount shown here is an estimate of the same calculation.
class BookingConfirmationSheet extends StatefulWidget {
  final Map service;
  final Map room;
  final String paymentMethod;
  final Map gatewayData;

  const BookingConfirmationSheet({
    super.key,
    required this.service,
    required this.room,
    required this.paymentMethod,
    required this.gatewayData,
  });

  @override
  State<BookingConfirmationSheet> createState() =>
      _BookingConfirmationSheetState();
}

class _BookingConfirmationSheetState extends State<BookingConfirmationSheet> {
  final TextEditingController nameController = TextEditingController();

  DateTime? checkIn;
  DateTime? checkOut;
  int adults = 1;
  int children = 0;
  int rooms = 1;

  bool _isProcessing = false;

  /// Live availability for the chosen dates (null = not checked yet).
  bool _checkingAvailability = false;
  int? _availableRooms;
  String? _availabilityError;
  String? _formError;

  void _showFormError(String message) {
    if (mounted) setState(() => _formError = message);
  }

  int get _serviceId => ApiService.toInt(widget.service["id"]);
  int get _roomId => ApiService.toInt(widget.room["id"]);
  double get _price => ApiService.toDouble(widget.room["price"]);
  int get _maxGuestsPerRoom => ApiService.toInt(widget.room["max_guests"]);

  int get _nights {
    if (checkIn == null || checkOut == null) return 0;
    return checkOut!.difference(checkIn!).inDays;
  }

  int get _guests => adults + children;

  /// rate × nights × rooms (the guest count does not change the room rate)
  double get _estimatedTotal => _price * (_nights > 0 ? _nights : 1) * rooms;

  @override
  void initState() {
    super.initState();
    _prefillName();
  }

  @override
  void dispose() {
    nameController.dispose();
    super.dispose();
  }

  Future<void> _prefillName() async {
    final user = await AuthService.getUser();
    final name = user?["full_name"]?.toString() ?? user?["name"]?.toString();
    if (mounted && name != null && nameController.text.isEmpty) {
      nameController.text = name;
    }
  }

  static String _ymd(DateTime d) =>
      "${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}";

  static String _money(double v) => v
      .toStringAsFixed(2)
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ",");

  Future<void> _checkAvailability() async {
    if (checkIn == null || checkOut == null || _nights <= 0) return;

    setState(() {
      _checkingAvailability = true;
      _availabilityError = null;
    });

    try {
      final list = await ApiService.fetchRoomCategories(
        _serviceId,
        checkIn: _ymd(checkIn!),
        checkOut: _ymd(checkOut!),
      );
      final match = list.cast<dynamic>().firstWhere(
            (r) => ApiService.toInt(r["id"]) == _roomId,
            orElse: () => null,
          );

      if (!mounted) return;
      setState(() {
        _checkingAvailability = false;
        if (match == null) {
          _availableRooms = 0;
          _availabilityError = "This room type is no longer offered.";
        } else {
          _availableRooms = ApiService.toInt(match["available_rooms"]);
          if (rooms > (_availableRooms ?? 1) && (_availableRooms ?? 0) > 0) {
            rooms = _availableRooms!;
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checkingAvailability = false;
        _availableRooms = null;
        _availabilityError =
            "Could not check availability. It will be checked again when you pay.";
      });
    }
  }

  String? _validate() {
    if (nameController.text.trim().isEmpty) return "Please enter the guest name.";
    if (checkIn == null || checkOut == null) return "Please select check-in and check-out dates.";
    if (_nights <= 0) return "Check-out must be after check-in.";
    if (_nights > 90) return "Bookings can be for at most 90 nights.";
    if (adults < 1) return "At least one adult is required.";
    if (_maxGuestsPerRoom > 0 && _guests > _maxGuestsPerRoom * rooms) {
      return "This room type allows up to $_maxGuestsPerRoom guest(s) per room. Add another room.";
    }
    if (_availableRooms != null && _availableRooms! < rooms) {
      return _availableRooms! > 0
          ? "Only $_availableRooms room(s) are available for these dates."
          : "This room type is fully booked for these dates.";
    }
    return null;
  }

  Future<void> _startPayment() async {
    final error = _validate();
    if (error != null) {
      _showFormError(error);
      return;
    }

    setState(() {
      _formError = null;
      _isProcessing = true;
    });
    await _handlePayment();
    if (mounted) setState(() => _isProcessing = false);
  }

  Future<void> _handlePayment() async {
    final navigator = Navigator.of(context);

    try {
      final response = await ApiService.createPayment(
        gateway: widget.paymentMethod.toLowerCase(),
        serviceId: _serviceId,
        roomCategoryId: _roomId,
        checkIn: _ymd(checkIn!),
        checkOut: _ymd(checkOut!),
        guests: _guests,
        rooms: rooms,
        guestName: nameController.text,
      );

      if (response["status"] != true || response["data"] is! Map) {
        _showFormError(response["message"]?.toString() ?? "The payment could not be started.");
        // Dates may have just sold out – refresh the count.
        await _checkAvailability();
        return;
      }

      final data = Map<String, dynamic>.from(response["data"]);
      final url = (data["checkout_url"] ?? data["url"])?.toString();

      if (url == null || url.isEmpty) {
        _showFormError("The payment page could not be opened.");
        return;
      }

      navigator.push(
        MaterialPageRoute(
          builder: (_) => PaymentWebView(
            url: url,
            bookingReference: data["booking_reference"].toString(),
            bookingData: {
              "booking_reference": data["booking_reference"],
              "check_in": data["check_in"] ?? _ymd(checkIn!),
              "check_out": data["check_out"] ?? _ymd(checkOut!),
              "name": nameController.text.trim(),
              "guests": _guests,
              "rooms": rooms,
              "nights": _nights,
              "total_amount": ApiService.toDouble(data["amount"], _estimatedTotal),
            },
            service: widget.service,
            room: widget.room,
          ),
        ),
      );
    } catch (e) {
      _showFormError("Could not reach the server. Check your connection and try again.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final imageUrl = ApiService.absoluteUrl(widget.room["room_image_url"] ?? widget.room["room_image"]);

    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 25,
        bottom: MediaQuery.of(context).viewInsets.bottom + 25,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 5),
            Text(
              "Booking Confirmation",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: colors.onSurface),
            ),
            const SizedBox(height: 25),

            /// SELECTED ROOM
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: imageUrl == null
                      ? Container(width: 90, height: 70, color: Colors.black12, child: const Icon(Icons.bed))
                      : Image.network(
                          imageUrl,
                          height: 70,
                          width: 90,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) =>
                              Container(width: 90, height: 70, color: Colors.black12, child: const Icon(Icons.bed)),
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.room["room_name"]?.toString() ?? "",
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: colors.onSurface),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "₦${_money(_price)} / night",
                        style: const TextStyle(color: AppColors.accentBlue, fontWeight: FontWeight.w600),
                      ),
                      if (_maxGuestsPerRoom > 0)
                        Text(
                          "Up to $_maxGuestsPerRoom guest(s) per room",
                          style: TextStyle(fontSize: 12, color: colors.onSurface.withValues(alpha: 0.6)),
                        ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 25),

            _inputField(label: "Guest name", controller: nameController, hint: "Name on the booking"),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(child: _datePicker(true)),
                const SizedBox(width: 12),
                Expanded(child: _datePicker(false)),
              ],
            ),

            _availabilityLine(colors),

            const SizedBox(height: 20),

            Row(
              children: [
                Expanded(child: _counter("Rooms", rooms, 1, _maxRoomsSelectable, (v) => rooms = v)),
                const SizedBox(width: 12),
                Expanded(child: _counter("Adults", adults, 1, 20, (v) => adults = v)),
                const SizedBox(width: 12),
                Expanded(child: _counter("Children", children, 0, 20, (v) => children = v)),
              ],
            ),

            const SizedBox(height: 20),

            /// PRICE SUMMARY
            if (_nights > 0)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.accentBlue.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("₦${_money(_price)} × $_nights night(s) × $rooms room(s)"),
                    const SizedBox(height: 4),
                    Text(
                      "Total: ₦${_money(_estimatedTotal)}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      "Final amount, including any taxes, is confirmed on the payment page.",
                      style: TextStyle(fontSize: 11, color: colors.onSurface.withValues(alpha: 0.6)),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 24),

            if (_formError != null) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _formError!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.accentBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                ),
                onPressed: (_isProcessing || _checkingAvailability || _availableRooms == 0) ? null : _startPayment,
                child: _isProcessing
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        _availableRooms == 0
                            ? "Fully booked for these dates"
                            : _nights > 0
                                ? "Make Payment ₦${_money(_estimatedTotal)}"
                                : "Make Payment",
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.white),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int get _maxRoomsSelectable {
    final available = _availableRooms;
    if (available != null && available > 0) return available > 10 ? 10 : available;
    final total = ApiService.toInt(widget.room["total_rooms"]);
    if (total > 0) return total > 10 ? 10 : total;
    return 10;
  }

  Widget _availabilityLine(ColorScheme colors) {
    if (_checkingAvailability) {
      return const Padding(
        padding: EdgeInsets.only(top: 10),
        child: Row(children: [
          SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 8),
          Text("Checking availability…"),
        ]),
      );
    }
    if (_availabilityError != null) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(_availabilityError!, style: const TextStyle(color: Colors.orange, fontSize: 12)),
      );
    }
    if (_availableRooms == null) return const SizedBox.shrink();

    final ok = _availableRooms! > 0;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        Icon(ok ? Icons.check_circle : Icons.cancel, size: 16, color: ok ? Colors.green : Colors.red),
        const SizedBox(width: 6),
        Text(
          ok ? "$_availableRooms room(s) available for these dates" : "Fully booked for these dates",
          style: TextStyle(fontSize: 12, color: ok ? Colors.green : Colors.red),
        ),
      ]),
    );
  }

  Widget _inputField({
    required String label,
    required TextEditingController controller,
    required String hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(
            hintText: hint,
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(color: AppColors.accentBlue.withValues(alpha: 0.4)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _datePicker(bool isCheckIn) {
    final label = isCheckIn ? "Check in" : "Check out";
    final selectedDate = isCheckIn ? checkIn : checkOut;
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: () async {
            final first = isCheckIn
                ? todayDate
                : (checkIn ?? todayDate).add(const Duration(days: 1));
            final initial = selectedDate != null && !selectedDate.isBefore(first) ? selectedDate : first;

            final picked = await showDatePicker(
              context: context,
              initialDate: initial,
              firstDate: first,
              lastDate: todayDate.add(const Duration(days: 365)),
            );
            if (picked == null || !mounted) return;

            setState(() {
              if (isCheckIn) {
                checkIn = picked;
                if (checkOut == null || !checkOut!.isAfter(picked)) {
                  checkOut = picked.add(const Duration(days: 1));
                }
              } else {
                checkOut = picked;
              }
              _availableRooms = null;
            });
            await _checkAvailability();
          },
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.4)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(selectedDate != null ? _ymd(selectedDate) : "Select date"),
                const Icon(Icons.calendar_today, size: 18),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _counter(String label, int value, int min, int max, void Function(int) set) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.accentBlue.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove, size: 18),
                onPressed: value > min ? () => setState(() => set(value - 1)) : null,
              ),
              Text("$value", style: const TextStyle(fontWeight: FontWeight.w600)),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add, size: 18),
                onPressed: value < max ? () => setState(() => set(value + 1)) : null,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
