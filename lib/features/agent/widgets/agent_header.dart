import 'package:flutter/material.dart';
import '../../../routes/app_routes.dart';
import '../../../main.dart';

class AgentHeader extends StatelessWidget {
  final Map<String, dynamic>? user;

  const AgentHeader({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final String? profileImage = user?["profile_image"]?.toString();

    final bool hasImage = profileImage != null && profileImage.isNotEmpty;

    return Row(
      children: [
        /// 🔥 AVATAR (CLICK → SETTINGS)
        GestureDetector(
          onTap: () {
            Navigator.pushNamed(context, AppRoutes.settings);
          },
          child: CircleAvatar(
            radius: 28,
            backgroundColor: Theme.of(context).colorScheme.onSurface,
            backgroundImage: hasImage
                ? NetworkImage(
                    "https://dis-naija.com$profileImage",
                  )
                : null,
            child: !hasImage
                ? Icon(
                    Icons.person,
                    size: 30,
                    color: Theme.of(context).colorScheme.surface,
                  )
                : null,
          ),
        ),

        const SizedBox(width: 12),

        /// 🔥 NAME + ID
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user?["full_name"] ?? "",
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              "#id${user?["id"] ?? ""}",
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurface.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),

        const Spacer(),

        /// 🔔 NOTIFICATION ICON
        CircleAvatar(
          radius: 20,
          backgroundColor: Color(0xFF0BBAF9),
          child: Icon(
            Icons.notifications_outlined,
            color: Colors.white,
            size: 20,
          ),
        ),

        const SizedBox(width: 10),

        GestureDetector(
          onTap: () {
            AmenaApp.of(context).toggleTheme();
          },
          child: Builder(
            builder: (context) {
              final theme = Theme.of(context);

              return CircleAvatar(
                radius: 20,
                backgroundColor: theme.colorScheme.surface,
                child: Icon(
                  theme.brightness == Brightness.dark
                      ? Icons.light_mode
                      : Icons.dark_mode,
                  color: theme.colorScheme.onSurface,
                  size: 20,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
