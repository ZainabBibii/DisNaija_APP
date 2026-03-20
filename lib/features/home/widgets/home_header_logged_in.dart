import 'package:flutter/material.dart';
import '../../../main.dart';

class HomeHeaderLoggedIn extends StatelessWidget {
  final Map<String, dynamic> user;
  final VoidCallback onFilterTap;
  final ValueChanged<String> onSearch;

  const HomeHeaderLoggedIn({
    super.key,
    required this.user,
    required this.onFilterTap,
    required this.onSearch,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return SliverAppBar(
      backgroundColor: theme.scaffoldBackgroundColor,
      pinned: true,
      expandedHeight: 450,
      automaticallyImplyLeading: false,
      flexibleSpace: FlexibleSpaceBar(
        background: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              /// ---------------- TOP SECTION ----------------
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Column(
                  children: [
                    /// PROFILE ROW
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        /// PROFILE
                        GestureDetector(
                          onTap: () {
                            Navigator.pushNamed(
                              context,
                              '/settings',
                              arguments: user,
                            );
                          },
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: const Color(0xFF0BBAF9),
                                backgroundImage:
                                    (user["profile_image"] != null &&
                                            user["profile_image"]
                                                .toString()
                                                .isNotEmpty)
                                        ? NetworkImage(
                                            "https://dis-naija.com${user["profile_image"]}",
                                          )
                                        : null,
                                child: (user["profile_image"] == null ||
                                        user["profile_image"]
                                            .toString()
                                            .isEmpty)
                                    ? Icon(
                                        Icons.person,
                                        color: colors.onPrimary,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "Welcome back ${user["full_name"] ?? ""}",
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    "What would you like to do today?",
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurface
                                          .withValues(alpha: 0.6),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        Row(
                          children: [
                            GestureDetector(
                              onTap: () {},
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: const Color(0xFF0BBAF9),
                                child: Icon(
                                  Icons.notifications,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),

                            /// THEME TOGGLE
                            GestureDetector(
                              onTap: () {
                                AmenaApp.of(context).toggleTheme();
                              },
                              child: CircleAvatar(
                                radius: 16,
                                backgroundColor: theme.cardColor,
                                child: Icon(
                                  theme.brightness == Brightness.dark
                                      ? Icons.wb_sunny
                                      : Icons.dark_mode,
                                  color: colors.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    /// SEARCH BAR
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: onSearch,
                            style: TextStyle(
                              color: colors.onSurface,
                            ),
                            decoration: InputDecoration(
                              hintText: "Search",
                              hintStyle: TextStyle(
                                color: colors.onSurface.withValues(alpha: 0.5),
                              ),
                              filled: true,
                              fillColor: theme.cardColor,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        GestureDetector(
                          onTap: onFilterTap,
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0BBAF9),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.tune,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              /// ---------------- PROMO BANNER ----------------
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset(
                          "assets/images/bg-loggedin.jpg",
                          fit: BoxFit.cover,
                        ),

                        /// Overlay for readability
                        Container(
                          color: Colors.black.withValues(alpha: 0.45),
                        ),

                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "Get 50%",
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              RichText(
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text: "HOLIDAY\n",
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                        color: const Color(0xFF0BBAF9),
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    TextSpan(
                                      text: "DISCOUNT",
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                "Escape, relax, and experience comfort at half the price.",
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 18),
                              SizedBox(
                                height: 45,
                                child: ElevatedButton(
                                  onPressed: onFilterTap,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0BBAF9),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                  ),
                                  child: const Text("Get Now"),
                                ),
                              ),
                            ],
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
      ),
    );
  }
}
