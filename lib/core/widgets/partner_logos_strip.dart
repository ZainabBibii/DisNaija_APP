import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';

/// "In collaboration with" partner logos, managed by the Super Admin
/// (Admin → Partner Logos). Falls back to the bundled logos when the
/// server has none configured or cannot be reached.
class PartnerLogosStrip extends StatefulWidget {
  /// app_login or app_home
  final String placement;
  final String title;
  final List<String> fallbackAssets;
  final double logoHeight;

  const PartnerLogosStrip({
    super.key,
    required this.placement,
    this.title = "In collaboration with",
    this.fallbackAssets = const [],
    this.logoHeight = 35,
  });

  @override
  State<PartnerLogosStrip> createState() => _PartnerLogosStripState();
}

class _PartnerLogosStripState extends State<PartnerLogosStrip> {
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = ApiService.fetchPartnerLogos(widget.placement);
  }

  Future<void> _open(String? url) async {
    final uri = Uri.tryParse(url ?? "");
    if (uri == null || !uri.hasScheme) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        final logos = snapshot.data ?? const [];
        final List<Widget> items;

        if (logos.isNotEmpty) {
          items = logos.map((logo) {
            final image = Image.network(
              ApiService.absoluteUrl(logo["image_url"])!,
              height: widget.logoHeight,
              fit: BoxFit.contain,
              semanticLabel: logo["name"]?.toString(),
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            );
            final link = logo["link_url"]?.toString();
            return (link != null && link.isNotEmpty)
                ? InkWell(onTap: () => _open(link), child: image)
                : image;
          }).toList();
        } else if (snapshot.connectionState == ConnectionState.done &&
            widget.fallbackAssets.isNotEmpty) {
          items = widget.fallbackAssets
              .map((a) => Image.asset(a, height: widget.logoHeight))
              .toList();
        } else {
          items = const [];
        }

        if (items.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          children: [
            Text(
              widget.title,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface.withValues(alpha: 0.7),
              ),
            ),
            const SizedBox(height: 15),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 20,
              runSpacing: 12,
              children: items,
            ),
          ],
        );
      },
    );
  }
}
