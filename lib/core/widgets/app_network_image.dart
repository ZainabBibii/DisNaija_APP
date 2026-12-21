import 'package:flutter/material.dart';

import '../services/api_service.dart';

/// Placeholder shown when an image is missing or fails to load.
const String kPlaceholderImage = 'assets/images/default_service.png';

/// Network image that never shows a broken image: an empty URL, a missing
/// file or a network error all fall back to [kPlaceholderImage].
/// Relative paths ("/uploads/...") are resolved against the site URL.
class AppNetworkImage extends StatelessWidget {
  const AppNetworkImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  final dynamic url;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiService.absoluteUrl(url);
    if (resolved == null) return _placeholder();

    return Image.network(
      resolved,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => _placeholder(),
    );
  }

  Widget _placeholder() => Image.asset(
        kPlaceholderImage,
        width: width,
        height: height,
        fit: fit,
      );
}

/// Round profile picture. Shows [fallback] (usually a person icon) when the
/// user has no picture or it cannot be loaded.
class AppAvatar extends StatelessWidget {
  const AppAvatar({
    super.key,
    required this.url,
    required this.radius,
    required this.fallback,
    this.backgroundColor,
  });

  final dynamic url;
  final double radius;
  final Widget fallback;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final resolved = ApiService.absoluteUrl(url);
    final size = radius * 2;

    return CircleAvatar(
      radius: radius,
      backgroundColor: backgroundColor,
      child: resolved == null
          ? fallback
          : ClipOval(
              child: Image.network(
                resolved,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => fallback,
              ),
            ),
    );
  }
}
