// ignore_for_file: empty_catches

import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/connectivity_service.dart';
import '../../core/services/local_storage_service.dart';

import '../../core/widgets/offline_banner.dart';

import '../agent/screens/service_detail_screen.dart';
import '../home/screens/service_details_screen.dart';
import '../agent/widgets/agent_header.dart';

import '../auth/login_screen.dart';

import '../../core/services/sync_service.dart';
import '../../core/utils/user_message.dart';
import '../agent/screens/validate_customer_screen.dart';
import '../../core/widgets/app_feedback.dart';

class AgentHomeScreen extends StatefulWidget {
  const AgentHomeScreen({super.key});

  @override
  State<AgentHomeScreen> createState() => _AgentHomeScreenState();
}

class _AgentHomeScreenState extends State<AgentHomeScreen> {
  /// =====================================================
  /// DATA
  /// =====================================================

  Map<String, dynamic>? dashboard;

  Map<String, dynamic>? user;

  List<Map<String, dynamic>> filteredHistory = [];

  /// =====================================================
  /// UI STATE
  /// =====================================================

  bool isLoading = false;

  bool isOffline = false;

  int? selectedCategoryId;

  StreamSubscription? _connectivitySubscription;

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    isOffline = !ConnectivityService.isOnline;

    _listenConnectivity();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboard();
    });
  }

  /// =====================================================
  /// DISPOSE
  /// =====================================================

  @override
  void dispose() {
    _connectivitySubscription?.cancel();

    super.dispose();
  }

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  void _listenConnectivity() {
    _connectivitySubscription = ConnectivityService.connectionStream.listen(
      (connected) async {
        if (!mounted) {
          return;
        }

        setState(() {
          isOffline = !connected;
        });

        /// AUTO RELOAD
        if (connected) {
          await Future.delayed(
            const Duration(seconds: 1),
          );

          if (mounted) {
            await _loadDashboard();
          }
        }
      },
    );
  }

  /// =====================================================
  /// SAFE INT
  /// =====================================================

  int _safeInt(
    dynamic value,
  ) {
    return int.tryParse(
          value.toString(),
        ) ??
        0;
  }

  /// =====================================================
  /// SAFE DOUBLE
  /// =====================================================

  double _safeDouble(
    dynamic value,
  ) {
    return double.tryParse(
          value.toString(),
        ) ??
        0.0;
  }

  /// =====================================================
  /// SAFE STRING
  /// =====================================================

  String _safeString(
    dynamic value,
  ) {
    if (value == null) {
      return "";
    }

    return value.toString();
  }

  /// =====================================================
  /// SHORT LGA
  /// =====================================================

  String _shortLga(
    dynamic value,
  ) {
    final lga = _safeString(value);

    if (lga.isEmpty) {
      return "";
    }

    if (lga.length <= 12) {
      return lga;
    }

    return "${lga.substring(0, 12)}...";
  }

  /// =====================================================
  /// LOAD DASHBOARD
  /// =====================================================

  Future<void> _loadDashboard() async {
    if (!mounted) {
      return;
    }

    final cached = LocalStorageService.getDashboard();

    if (cached != null) {
      final normalized = _normalizeDashboard(
        Map<String, dynamic>.from(cached),
      );

      final mergedHistory = await _mergeOfflineServices(
        normalized["history"],
      );

      normalized["history"] = mergedHistory;

      if (mounted) {
        setState(() {
          dashboard = normalized;

          filteredHistory = List<Map<String, dynamic>>.from(
            mergedHistory,
          );
        });
      }
    }

    try {
      final token = await AuthService.getToken();

      if (token == null || token.isEmpty) {
        _redirectToLogin();

        return;
      }

      final localUser = await AuthService.getUser();

      final response = await ApiService.fetchAgentDashboard(
        token,
      );

      final normalized = _normalizeDashboard(
        response,
      );

      final mergedHistory = await _mergeOfflineServices(
        normalized["history"],
      );

      normalized["history"] = mergedHistory;

      if (!mounted) {
        return;
      }

      setState(() {
        user = localUser;

        dashboard = normalized;

        filteredHistory = List<Map<String, dynamic>>.from(
          mergedHistory,
        );

        isLoading = false;
      });
    } catch (e) {
      await _loadOfflineDashboard();
    }
  }

  /// =====================================================
  /// LOAD OFFLINE DASHBOARD
  /// =====================================================

  Future<void> _loadOfflineDashboard() async {
    try {
      final cached = LocalStorageService.getDashboard();

      if (cached == null) {
        if (!mounted) {
          return;
        }

        setState(() {
          isLoading = false;
        });

        return;
      }

      final normalized = _normalizeDashboard(
        Map<String, dynamic>.from(
          cached,
        ),
      );

      final mergedHistory = await _mergeOfflineServices(
        normalized["history"],
      );

      normalized["history"] = mergedHistory;

      final localUser = await AuthService.getUser();

      if (!mounted) {
        return;
      }

      setState(() {
        user = localUser;

        dashboard = normalized;

        filteredHistory = List<Map<String, dynamic>>.from(
          mergedHistory,
        );

        isLoading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        isLoading = false;
      });

      _showErrorSnack(
        "The dashboard could not be updated. Showing the data saved on this phone.",
      );
    }
  }

  /// =====================================================
  /// NORMALIZE DASHBOARD
  /// =====================================================

  Map<String, dynamic> _normalizeDashboard(
    Map<String, dynamic> data,
  ) {
    final history = List<Map<String, dynamic>>.from(
      (data["history"] ?? []).map(
        (e) => _normalizeHistoryItem(
          Map<String, dynamic>.from(e),
        ),
      ),
    );

    return {
      ...data,
      "total_hotels": _safeInt(
        data["total_hotels"],
      ),
      "avg_rating": _safeDouble(
        data["avg_rating"],
      ),
      "history": history,
      "categories": List<Map<String, dynamic>>.from(
        (data["categories"] ?? []).map(
          (e) => Map<String, dynamic>.from(
            e,
          ),
        ),
      ),
    };
  }

  /// =====================================================
  /// NORMALIZE HISTORY ITEM
  /// =====================================================

  Map<String, dynamic> _normalizeHistoryItem(
    Map<String, dynamic> item,
  ) {
    return {
      // keep everything the server sent (address, progress counts, …)
      ...item,
      "id": item["id"],
      "business_name": _safeString(
        item["business_name"],
      ),
      "status": _safeString(
        item["status"],
      ),
      "rating": _safeDouble(
        item["rating"],
      ),
      "review_count": _safeInt(
        item["review_count"],
      ),
      "category_id": _safeInt(
        item["category_id"],
      ),
      "state_name": _safeString(
        item["state_name"],
      ),
      "lga_name": _safeString(
        item["lga_name"],
      ),
      "thumbnail": _safeString(
        item["thumbnail"],
      ),
      "offline": item["offline"] == true,
    };
  }

  /// =====================================================
  /// MERGE OFFLINE SERVICES
  /// =====================================================

  Future<List<Map<String, dynamic>>> _mergeOfflineServices(
    dynamic serverHistory,
  ) async {
    final merged = List<Map<String, dynamic>>.from(
      serverHistory ?? [],
    );

    try {
      final queue = LocalStorageService.getPendingQueue();

      final offlineServices = queue.where(
        (e) => e["type"] == "create_service",
      );

      for (final raw in offlineServices) {
        final payload = Map<String, dynamic>.from(
          raw["payload"] ?? {},
        );

        final offlineId = payload["offline_service_id"].toString();

        final alreadyExists = merged.any(
          (e) => e["id"].toString() == offlineId,
        );

        if (alreadyExists) {
          continue;
        }

        merged.insert(
          0,
          {
            "id": offlineId,
            "business_name": _safeString(
              payload["business_name"],
            ),
            "state_name": _safeString(
              payload["state_name"],
            ),
            "lga_name": _safeString(
              payload["lga_name"],
            ),
            "thumbnail": "",
            "rating": 0.0,
            "review_count": 0,
            "category_id": _safeInt(
              payload["category_id"],
            ),
            "status": raw["failed"] == true ? "sync_failed" : "pending",
            "sync_error": raw["error_message"]?.toString(),
            "offline": true,
            "payload": payload,
            "offline_created_at": raw["created_at"]?.toString(),
          },
        );
      }
    } catch (e) {}

    return merged;
  }

  /// =====================================================
  /// FILTER CATEGORY
  /// =====================================================

  void _filterCategory(
    int? categoryId,
  ) {
    if (dashboard == null) {
      return;
    }

    final history = List<Map<String, dynamic>>.from(
      dashboard!["history"] ?? [],
    );

    setState(() {
      selectedCategoryId = categoryId;

      if (categoryId == null) {
        filteredHistory = history;
      } else {
        filteredHistory = history
            .where(
              (item) =>
                  _safeInt(
                    item["category_id"],
                  ) ==
                  categoryId,
            )
            .toList();
      }
    });
  }

  /// =====================================================
  /// REDIRECT LOGIN
  /// =====================================================

  void _redirectToLogin() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(
        builder: (_) => const LoginScreen(),
      ),
      (route) => false,
    );
  }

  /// =====================================================
  /// ERROR SNACK
  /// =====================================================

  void _showErrorSnack(
    String message,
  ) {
    if (!mounted) {
      return;
    }

    AppFeedback.error(context, message);
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(BuildContext context) {
    if (dashboard == null) {
      return Scaffold(
        body: Column(
          children: [
            OfflineBanner(
              isOffline: isOffline,
            ),
            const Expanded(
              child: Center(
                child: CircularProgressIndicator(),
              ),
            ),
          ],
        ),
      );
    }

    final categories = List<Map<String, dynamic>>.from(
      dashboard!["categories"] ?? [],
    );

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            OfflineBanner(
              isOffline: isOffline,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(
                  18,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AgentHeader(
                      user: user,
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    /// STATS + CATEGORIES – shrink while the list is scrolled
                    /// so the business list gets more of the screen.
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeInOut,
                      alignment: Alignment.topCenter,
                      child: _headerCollapsed
                          ? _compactHeader(categories)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                /// STATS
                                Row(
                                  children: [
                                    _statCard(
                                      color: Colors.blue,
                                      value: _safeInt(
                                        dashboard!["total_hotels"],
                                      ).toString(),
                                      label: "Hotels",
                                    ),
                                    const SizedBox(
                                      width: 14,
                                    ),
                                    _statCard(
                                      color: Colors.green,
                                      value: _safeDouble(
                                        dashboard!["avg_rating"],
                                      ).toStringAsFixed(
                                        1,
                                      ),
                                      label: "Average Rating",
                                    ),
                                  ],
                                ),

                                const SizedBox(
                                  height: 24,
                                ),

                                const Text(
                                  "Categories",
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),

                                const SizedBox(
                                  height: 14,
                                ),

                                /// CATEGORY LIST
                                SizedBox(
                                  height: 115,
                                  child: ListView.builder(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: categories.length,
                                    itemBuilder: (
                                      context,
                                      index,
                                    ) {
                                      final cat = categories[index];

                                      final categoryId = _safeInt(
                                        cat["id"],
                                      );

                                      final isSelected =
                                          selectedCategoryId == categoryId;

                                      final color = _getCategoryColor(
                                        index,
                                      );

                                      return GestureDetector(
                                        onTap: () {
                                          if (isSelected) {
                                            _filterCategory(
                                              null,
                                            );
                                          } else {
                                            _filterCategory(
                                              categoryId,
                                            );
                                          }
                                        },
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 250,
                                          ),
                                          width: 110,
                                          margin: const EdgeInsets.only(
                                            right: 12,
                                          ),
                                          padding: const EdgeInsets.all(
                                            12,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSelected
                                                ? color
                                                : color.withValues(
                                                    alpha: 0.15,
                                                  ),
                                            borderRadius: BorderRadius.circular(
                                              18,
                                            ),
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              Icon(
                                                _getCategoryIcon(
                                                  index,
                                                ),
                                                size: 30,
                                                color: isSelected
                                                    ? Colors.white
                                                    : color,
                                              ),
                                              const SizedBox(
                                                height: 10,
                                              ),
                                              Flexible(
                                                child: Text(
                                                  _safeString(
                                                    cat["name"],
                                                  ),
                                                  textAlign: TextAlign.center,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w600,
                                                    color: isSelected
                                                        ? Colors.white
                                                        : color,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],
                            ),
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    _syncStatusBanner(),

                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            "Data History",
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        _refreshing
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.4,
                                  ),
                                ),
                              )
                            : TextButton.icon(
                                onPressed: _refreshAll,
                                icon: const Icon(Icons.refresh),
                                label: const Text("Refresh"),
                              ),
                      ],
                    ),

                    const SizedBox(
                      height: 14,
                    ),

                    Expanded(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onHistoryScroll,
                        child: RefreshIndicator(
                          onRefresh: _refreshAll,
                          child: filteredHistory.isEmpty
                              ? ListView(
                                  physics: const AlwaysScrollableScrollPhysics(),
                                  children: [
                                    const SizedBox(height: 40),
                                    selectedCategoryId != null
                                        ? AppStateView.empty(
                                            icon: Icons.filter_alt_off_outlined,
                                            title: "No businesses in this category",
                                            message: "Choose another category, or tap it again to see all businesses.",
                                            actionLabel: "Show all",
                                            onAction: () => _filterCategory(null),
                                            compact: true,
                                          )
                                        : AppStateView.empty(
                                            icon: Icons.storefront_outlined,
                                            title: "No businesses yet",
                                            message: "Businesses you register will appear here. Pull down to refresh.",
                                            compact: true,
                                          ),
                                  ],
                                )
                              : ListView.builder(
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: filteredHistory.length,
                                  itemBuilder: (
                                    context,
                                    index,
                                  ) {
                                    final item = filteredHistory[index];

                                    return _historyCard(
                                      item,
                                    );
                                  },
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
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const ValidateCustomerScreen(),
            ),
          );

          await _loadDashboard();
        },
        child: const Icon(
          Icons.add,
        ),
      ),
    );
  }

  /// =====================================================
  /// SYNC STATUS BANNER + RETRY
  /// =====================================================

  bool _retryingSync = false;

  bool _refreshing = false;

  /// Stats and big category cards fold away while the list is scrolled.
  bool _headerCollapsed = false;

  bool _onHistoryScroll(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical) return false;
    final collapse = n.metrics.pixels > 40;
    final expand = n.metrics.pixels <= 0;
    if (collapse && !_headerCollapsed) {
      setState(() => _headerCollapsed = true);
    } else if (expand && _headerCollapsed) {
      setState(() => _headerCollapsed = false);
    }
    return false;
  }

  /// Folded header: a single line of stats and small category chips.
  Widget _compactHeader(List<Map<String, dynamic>> categories) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => setState(() => _headerCollapsed = false),
            child: Row(
              children: [
                Icon(Icons.apartment, size: 18, color: colors.primary),
                const SizedBox(width: 6),
                Text("${_safeInt(dashboard!["total_hotels"])} hotels",
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 16),
                const Icon(Icons.star, size: 18, color: Colors.amber),
                const SizedBox(width: 4),
                Text(_safeDouble(dashboard!["avg_rating"]).toStringAsFixed(1),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                Icon(Icons.expand_more,
                    color: colors.onSurface.withValues(alpha: 0.6)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (int i = 0; i < categories.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_safeString(categories[i]["name"])),
                      selected:
                          selectedCategoryId == _safeInt(categories[i]["id"]),
                      onSelected: (on) => _filterCategory(
                          on ? _safeInt(categories[i]["id"]) : null),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Refresh button / pull down: send anything waiting to sync, download the
  /// latest data (and the questions + fees needed offline), then redraw.
  Future<void> _refreshAll() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    try {
      if (await ConnectivityService.checkInternet()) {
        await SyncService.startFullSync();
      } else {
        AppFeedback.info(
          context,
          "You are offline. Showing the data saved on this phone.",
        );
      }
    } catch (_) {}
    await _loadDashboard();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _retrySync() async {
    if (_retryingSync) return;

    if (!await ConnectivityService.checkInternet()) {
      AppFeedback.info(context, "You are offline. Sync will start automatically when you reconnect.");
      return;
    }

    if (!mounted) return;
    setState(() => _retryingSync = true);
    try {
      await SyncService.retryFailedItems();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _retryingSync = false);

    await _loadDashboard();

    if (!mounted) return;
    if (SyncService.authExpired) {
      _showErrorSnack(
          "Your session has expired. Log in again to finish syncing.");
    } else {
      final stillFailed = LocalStorageService.getPendingQueue()
          .where((e) => e["failed"] == true)
          .length;
      stillFailed == 0 ? AppFeedback.success(context, "Sync complete") : _showErrorSnack("$stillFailed item(s) still could not sync – tap a card to see why.");
    }
  }

  Future<void> _reLogin() async {
    // Offline data stays in the queue and syncs after the new login.
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
    if (mounted) await _loadDashboard();
  }

  Widget _syncStatusBanner() {
    final queue = LocalStorageService.getPendingQueue();
    final failed = queue.where((e) => e["failed"] == true).length;
    final authExpired = SyncService.authExpired;

    if (failed == 0 && !authExpired) {
      return const SizedBox.shrink();
    }

    final message = authExpired
        ? "Your session has expired. Log in again to sync ${queue.length} saved item(s). Nothing has been lost."
        : "$failed item(s) could not be synced. Open the item menu (⋮) to see why, then retry or delete it.";

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.sync_problem, color: Colors.red),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 13))),
          if (authExpired)
            TextButton(onPressed: _reLogin, child: const Text("Log in"))
          else
            TextButton(
              onPressed: _retryingSync ? null : _retrySync,
              child: _retryingSync
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text("Retry"),
            ),
        ],
      ),
    );
  }

  void _showSyncError(Map<String, dynamic> item) {
    final error = _safeString(item["sync_error"]);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Sync failed"),
        content: Text(
          error.isEmpty
              ? "This service could not be sent to the server yet."
              : error,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text("Close")),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _retrySync();
            },
            child: const Text("Retry sync"),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// HISTORY CARD
  /// =====================================================

  Widget _historyCard(
    Map<String, dynamic> item,
  ) {
    final status = _safeString(
      item["status"],
    ).toLowerCase();

    final isOfflineService = item["offline"] == true;

    Color badgeColor = Colors.grey;

    String badgeText = status;

    switch (status) {
      case "pending":
        badgeColor = Colors.orange;

        badgeText = isOfflineService ? "Waiting Sync" : "Pending";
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

      case "sync_failed":
        badgeColor = Colors.red;

        badgeText = "Sync Failed";
        break;
    }

    return GestureDetector(
      onTap: () async {
        // IDs can arrive as text (server JSON, or services saved offline).
        final rawId = item["id"]?.toString() ?? "";
        final serviceId = int.tryParse(rawId) ??
            int.tryParse(rawId.replaceAll(RegExp(r'[^0-9]'), ''));

        if (serviceId == null) {
          _showErrorSnack(
            "This business could not be opened. Please tap Refresh and try again.",
          );
          return;
        }

        // Submitted / approved businesses open their public page (with the
        // approval and payment status); unfinished ones open their progress.
        final showPublicPage = item["offline"] != true &&
            const {
              "submitted",
              "approved",
              "onboarded",
              "rejected",
              "suspended"
            }.contains(status);

        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (ctx) => showPublicPage
                ? ServiceDetailsScreen(
                    serviceId: serviceId,
                    agentPreview: true,
                    onOpenProgress: () => Navigator.push(
                      ctx,
                      MaterialPageRoute(
                        builder: (_) => ServiceDetailScreen(item: item),
                      ),
                    ),
                  )
                : ServiceDetailScreen(item: item),
          ),
        );

        if (mounted) await _loadDashboard();
      },
      child: Container(
        margin: const EdgeInsets.only(
          bottom: 14,
        ),
        padding: const EdgeInsets.all(
          14,
        ),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(
            18,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: 0.06,
              ),
              blurRadius: 5,
            ),
          ],
        ),
        child: Row(
          children: [
            /// IMAGE
            ClipRRect(
              borderRadius: BorderRadius.circular(
                12,
              ),
              child: _buildImage(
                item["thumbnail"],
              ),
            ),

            const SizedBox(
              width: 12,
            ),

            /// CONTENT
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _safeString(
                      item["business_name"],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(
                    height: 6,
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on,
                        size: 14,
                        color: Colors.grey,
                      ),
                      const SizedBox(
                        width: 4,
                      ),
                      Expanded(
                        child: Text(
                          "${_shortLga(item["lga_name"])} , ${_safeString(item["state_name"])}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(
                    height: 6,
                  ),
                  Row(
                    children: [
                      const Icon(
                        Icons.star,
                        size: 14,
                        color: Colors.amber,
                      ),
                      const SizedBox(
                        width: 4,
                      ),
                      Text(
                        "${_safeDouble(item["rating"]).toStringAsFixed(1)} (${_safeInt(item["review_count"])})",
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

            /// BADGE
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 7,
              ),
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(
                  30,
                ),
              ),
              child: Text(
                badgeText,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),

            const SizedBox(
              width: 10,
            ),

            if (status == "sync_failed")
              PopupMenuButton<String>(
                onSelected: (value) async {
                  if (value == "retry") {
                    await _retrySync();
                    return;
                  }
                  if (value == "details") {
                    _showSyncError(item);
                    return;
                  }
                  if (value == "delete") {
                    try {
                      await SyncService.deleteServiceCompletely(
                        item["id"],
                      );

                      if (!mounted) {
                        return;
                      }

                      AppFeedback.success(context, "Business deleted");

                      await _loadDashboard();
                    } catch (e) {
                      _showErrorSnack(userMessage(e, fallback: "The business could not be deleted. Please try again."));
                    }
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: "retry",
                    child: Text(
                      "Retry sync",
                    ),
                  ),
                  const PopupMenuItem(
                    value: "details",
                    child: Text(
                      "Why did it fail?",
                    ),
                  ),
                  const PopupMenuItem(
                    value: "delete",
                    child: Text(
                      "Delete",
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// BUILD IMAGE
  /// =====================================================

  Widget _buildImage(
    dynamic thumbnail,
  ) {
    final image = _safeString(
      thumbnail,
    );

    if (image.isEmpty) {
      return _placeholderImage();
    }

    return Image.network(
      "$siteRoot$image",
      width: 60,
      height: 60,
      fit: BoxFit.cover,
      errorBuilder: (
        context,
        error,
        stackTrace,
      ) {
        return _placeholderImage();
      },
    );
  }

  /// =====================================================
  /// PLACEHOLDER
  /// =====================================================

  Widget _placeholderImage() {
    return Container(
      width: 60,
      height: 60,
      color: Colors.grey.shade200,
      child: const Icon(
        Icons.hotel,
      ),
    );
  }

  /// =====================================================
  /// STAT CARD
  /// =====================================================

  Widget _statCard({
    required Color color,
    required String value,
    required String label,
  }) {
    return Expanded(
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(
            18,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 28,
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(
                height: 6,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// =====================================================
  /// CATEGORY COLOR
  /// =====================================================

  Color _getCategoryColor(
    int index,
  ) {
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.teal,
      Colors.indigo,
    ];

    return colors[index % colors.length];
  }

  /// =====================================================
  /// CATEGORY ICON
  /// =====================================================

  IconData _getCategoryIcon(
    int index,
  ) {
    final icons = [
      Icons.hotel,
      Icons.restaurant,
      Icons.local_bar,
      Icons.pool,
      Icons.apartment,
      Icons.spa,
      Icons.local_activity,
      Icons.local_parking,
    ];

    return icons[index % icons.length];
  }
}
