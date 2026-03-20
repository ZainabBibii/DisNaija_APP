import 'package:flutter/material.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../agent/widgets/agent_header.dart';
import '../agent/screens/classification_screen.dart';
import '../agent/screens/create_service_screen.dart';

class AgentHomeScreen extends StatefulWidget {
  const AgentHomeScreen({super.key});
  

  @override
  State<AgentHomeScreen> createState() => _AgentHomeScreenState();
}

class _AgentHomeScreenState extends State<AgentHomeScreen> {
  Map<String, dynamic>? dashboard;
  Map<String, dynamic>? user;

  int? selectedCategoryId;
  List<dynamic> filteredHistory = [];
  String _shortLga(String? lga) {
    if (lga == null || lga.isEmpty) return "";
    if (lga.length <= 5) return lga;
    return "${lga.substring(0, 5)}...";
  }

  @override
  void initState() {
    super.initState();
    _loadDashboard(); // ✅ call properly
  }

  Future<void> _loadDashboard() async {
    final u = await AuthService.getUser();
    final token = await AuthService.getToken();

    if (token == null) return;

    final data = await ApiService.fetchAgentDashboard(token);

    setState(() {
      user = u;
      dashboard = data;
      filteredHistory = data["history"]; // initialize list
    });
  }

  @override
  Widget build(BuildContext context) {
    if (dashboard == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AgentHeader(user: user),

                const SizedBox(height: 25),

                /// STATS
                Row(
                  children: [
                    _statCard(
                      color: Colors.blue,
                      value: dashboard!["total_hotels"].toString(),
                      label: "Hotels",
                    ),
                    const SizedBox(width: 15),
                    _statCard(
                      color: Colors.red,
                      value: dashboard!["avg_rating"].toString(),
                      label: "Average rating",
                    ),
                  ],
                ),

                const SizedBox(height: 25),

                const Text("Categories",
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),

                const SizedBox(height: 15),

                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: dashboard!["categories"].length,
                    itemBuilder: (context, index) {
                      final cat = dashboard!["categories"][index];
                      final bool isSelected = selectedCategoryId == cat["id"];

                      final Color baseColor = _getCategoryColor(index);

                      return GestureDetector(
                        onTap: () {
                          setState(() {
                            if (isSelected) {
                              selectedCategoryId = null;
                              filteredHistory = dashboard!["history"];
                            } else {
                              selectedCategoryId = cat["id"];
                              filteredHistory = dashboard!["history"]
                                  .where((item) =>
                                      item["category_id"] == selectedCategoryId)
                                  .toList();
                            }
                          });
                        },
                        child: Container(
                          width: 110,
                          margin: const EdgeInsets.fromLTRB(5, 10, 0, 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? baseColor
                                : baseColor.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              /// 🔹 ICON (Flutter Built-in)
                              Icon(
                                _getCategoryIcon(index),
                                size: 30,
                                color: isSelected ? Colors.white : baseColor,
                              ),

                              const SizedBox(height: 8),

                              /// 🔹 CATEGORY NAME
                              Text(
                                cat["name"],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected ? Colors.white : baseColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 25),

                const Text("Data History",
                    style:
                        TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),

                const SizedBox(height: 15),

                /// ✅ FILTERED LIST
                Expanded(
                  child: ListView.builder(
                    itemCount: filteredHistory.length,
                    itemBuilder: (context, index) {
                      final item = filteredHistory[index];

                      final String status =
                          item["status"].toString().toLowerCase();

                      Color badgeColor;
                      String badgeText;

                      switch (status) {
                        case "pending":
                          badgeColor = Colors.orange;
                          badgeText = "Pending";
                          break;

                        case "submitted":
                          badgeColor = Colors.blue;
                          badgeText = "Submitted";
                          break;

                        case "onboarded":
                          badgeColor = Colors.green;
                          badgeText = "Onboarded";
                          break;

                        case "rejected":
                          badgeColor = Colors.red;
                          badgeText = "Rejected";
                          break;

                        default:
                          badgeColor = Colors.grey;
                          badgeText = status;
                      }

                      return GestureDetector(
                        onTap: () async {
                          if (status == "pending") {
                            final result = await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ClassificationScreen(
                                  serviceId: item["id"],
                                ),
                              ),
                            );

                            if (result == true) {
                              _loadDashboard();
                            }
                          }
                        },
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(2, 10, 2, 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.12),
                                blurRadius: 4,
                              )
                            ],
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.network(
                                  "https://dis-naija.com${item["thumbnail"] ?? ""}",
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) => Container(
                                    width: 60,
                                    height: 60,
                                    color: Colors.grey.shade200,
                                    child: const Icon(Icons.hotel),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item["business_name"] ?? "",
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(Icons.location_on,
                                            size: 14, color: Colors.grey),
                                        const SizedBox(width: 3),
                                        Expanded(
                                          child: Text(
                                            "${_shortLga(item["lga_name"])} , ${item["state_name"] ?? ""}",
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.grey,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 5),
                                        const Icon(Icons.star,
                                            size: 14, color: Colors.amber),
                                        const SizedBox(width: 3),
                                        Text(
                                          "${item["rating"] ?? 0} (${item["review_count"] ?? 0})",
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: badgeColor,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  badgeText,
                                  style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.surface,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                  ),
                                ),
                              )
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                )
              ],
            ),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => const CreateServiceStep1(),
              ),
            );
          },
          child: const Icon(Icons.add),
        ));
  }

  Widget _statCard({
    required Color color,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 32,
                      color: Theme.of(context).colorScheme.surface,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 5),
              Text(label,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.surface))
            ],
          ),
        ),
      ),
    );
  }

  Color _getCategoryColor(int index) {
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.indigo,
    ];

    return colors[index % colors.length];
  }

  IconData _getCategoryIcon(int index) {
    final icons = [
      Icons.hotel,
      Icons.restaurant,
      Icons.apartment,
      Icons.villa,
      Icons.local_activity,
      Icons.spa,
      Icons.pool,
      Icons.local_parking,
    ];

    return icons[index % icons.length];
  }
}
