import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

/// Why a location request did not return a position.
enum LocationIssue {
  none,
  serviceDisabled,
  denied,
  deniedForever,
  timeout,
  error,
}

class LocationResult {
  final Position? position;
  final LocationIssue issue;

  /// true when [position] is the device's last known fix (not a fresh one).
  final bool approximate;

  const LocationResult({
    this.position,
    this.issue = LocationIssue.none,
    this.approximate = false,
  });

  bool get ok => position != null;

  String get message {
    switch (issue) {
      case LocationIssue.none:
        return approximate ? "Using your last known location." : "";
      case LocationIssue.serviceDisabled:
        return "Location is turned off. Turn it on to find places near you.";
      case LocationIssue.denied:
        return "Location permission was not given. Allow it to find places near you.";
      case LocationIssue.deniedForever:
        return "Location permission is blocked. Enable it in the app settings to find places near you.";
      case LocationIssue.timeout:
        return "We could not get your location in time. Move to an open area and try again.";
      case LocationIssue.error:
        return "We could not get your location. Please try again.";
    }
  }

  /// Label for the button that fixes the issue.
  String get actionLabel {
    switch (issue) {
      case LocationIssue.serviceDisabled:
        return "Turn on location";
      case LocationIssue.deniedForever:
        return "Open settings";
      default:
        return "Try again";
    }
  }
}

/// One place for every location request in the app.
///
/// Asks for permission again when it was refused before (unless blocked
/// permanently), times out instead of hanging, and falls back to the last
/// known position so a weak GPS signal does not block the user.
class LocationService {
  static Position? _cached;
  static DateTime? _cachedAt;

  static Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 15),
    bool allowLastKnown = true,
    Duration maxCacheAge = const Duration(minutes: 2),
  }) async {
    try {
      if (_cached != null &&
          _cachedAt != null &&
          DateTime.now().difference(_cachedAt!) < maxCacheAge) {
        return LocationResult(position: _cached);
      }

      if (!await Geolocator.isLocationServiceEnabled()) {
        return const LocationResult(issue: LocationIssue.serviceDisabled);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        // Ask again – the first prompt may have been dismissed.
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(issue: LocationIssue.deniedForever);
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const LocationResult(issue: LocationIssue.denied);
      }

      try {
        final position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: timeout,
        );
        _cached = position;
        _cachedAt = DateTime.now();
        return LocationResult(position: position);
      } on TimeoutException {
        // Second, cheaper attempt before giving up.
        try {
          final position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.medium,
            timeLimit: const Duration(seconds: 10),
          );
          _cached = position;
          _cachedAt = DateTime.now();
          return LocationResult(position: position);
        } catch (_) {}

        if (allowLastKnown) {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) {
            return LocationResult(position: last, approximate: true);
          }
        }
        return const LocationResult(issue: LocationIssue.timeout);
      }
    } catch (_) {
      if (allowLastKnown) {
        try {
          final last = await Geolocator.getLastKnownPosition();
          if (last != null) {
            return LocationResult(position: last, approximate: true);
          }
        } catch (_) {}
      }
      return const LocationResult(issue: LocationIssue.error);
    }
  }

  /// Runs the fix for [issue] (opens settings or asks again).
  /// Returns a fresh result after the user comes back.
  static Future<LocationResult> resolve(LocationIssue issue) async {
    if (issue == LocationIssue.serviceDisabled) {
      await Geolocator.openLocationSettings();
    } else if (issue == LocationIssue.deniedForever) {
      await Geolocator.openAppSettings();
    }
    clearCache();
    return getCurrentLocation();
  }

  static void clearCache() {
    _cached = null;
    _cachedAt = null;
  }

  /// Gets a location and, if it fails, explains why and lets the user retry
  /// or open settings. Returns null only if the user gives up.
  static Future<Position?> requestWithDialog(
    BuildContext context, {
    String purpose = "We use your location to record where this facility is.",
  }) async {
    var result = await getCurrentLocation();

    while (!result.ok) {
      if (!context.mounted) return null;

      final retry = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text("Location needed"),
          content: Text("$purpose\n\n${result.message}"),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text("Not now"),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(result.actionLabel),
            ),
          ],
        ),
      );

      if (retry != true) return null;
      result = await resolve(result.issue);
    }

    return result.position;
  }
}
