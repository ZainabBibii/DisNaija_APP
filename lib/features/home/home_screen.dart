import 'dart:async';

import 'package:flutter/material.dart';
import '../../core/services/api_service.dart';
import 'widgets/service_card.dart';
import 'widgets/home_header.dart';
import '../../core/models/state_model.dart';
import '../../core/models/lga_model.dart';
import '../../../core/services/auth_service.dart';
import '../../core/services/location_service.dart';
import '../../core/widgets/partner_logos_strip.dart';
import '../../core/widgets/status_bar_scrim.dart';
import 'widgets/home_header_logged_in.dart';
import '../../core/widgets/app_feedback.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<dynamic>> _recommendedFuture;
  Future<List<dynamic>>? _nearbyFuture;
  StateModel? selectedState;
  LgaModel? selectedLga;
  Map<String, dynamic>? user;
  bool isLoggedIn = false;
  late Future<List<dynamic>> _categoriesFuture;
  int? selectedCategoryId;

  late Future<List<StateModel>> statesFuture;
  late Future<List<LgaModel>> lgaFuture;
  bool _isRecommendedGrid = false;

  /// Location state for "Hotel around you"
  LocationResult? _locationResult;
  bool _locating = false;

  /// Hospitality Services (paginated)
  static const int _servicesPerPage = 10;
  int _servicesPage = 1;
  Future<Map<String, dynamic>>? _servicesFuture;
  Map<String, String?> _serviceFilters = {};
  final GlobalKey _servicesSectionKey = GlobalKey();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _applyServiceFilters({..._serviceFilters, "search": value});
    });
  }

  void _scrollToServices() {
    void reveal() {
      final ctx = _servicesSectionKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    }

    if (_servicesSectionKey.currentContext != null) {
      reveal();
      return;
    }
    // The section is further down and not built yet: jump towards the end first.
    if (!_scrollController.hasClients) return;
    _scrollController
        .animateTo(_scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut)
        .then((_) =>
            WidgetsBinding.instance.addPostFrameCallback((_) => reveal()));
  }

  @override
  void initState() {
    super.initState();
    statesFuture = ApiService.fetchStates();
    lgaFuture = ApiService.fetchLgas();

    _recommendedFuture = ApiService.fetchRecommended();
    _loadServicesPage(1);
    _loadNearbyHotels();
    _checkLogin();
    _categoriesFuture = ApiService.fetchCategories();
  }

  Color _getCategoryColor(String name) {
    switch (name.toLowerCase()) {
      case "hotels":
        return const Color(0xFFE3F2FD); // light blue
      case "restaurants":
        return const Color(0xFFFFF3E0); // light orange
      case "lounges":
        return const Color(0xFFEDE7F6); // light purple
      case "clubs":
        return const Color(0xFFFCE4EC); // light pink
      case "bars":
        return const Color(0xFFE8F5E9); // light green
      case "event centers":
        return const Color(0xFFFFEBEE); // light red
      case "resorts":
        return const Color(0xFFE0F7FA); // light cyan
      case "guest houses":
        return const Color(0xFFF1F8E9); // light lime
      case "motels":
        return const Color(0xFFFBE9E7); // soft coral
      case "apartments":
        return const Color(0xFFE8EAF6); // light indigo
      default:
        return const Color(0xFFF5F5F5);
    }
  }

  Color _getCategoryIconColor(String name) {
    switch (name.toLowerCase()) {
      case "hotels":
        return Colors.blue;
      case "restaurants":
        return Colors.orange;
      case "lounges":
        return Colors.deepPurple;
      case "clubs":
        return Colors.pink;
      case "bars":
        return Colors.green;
      case "event centers":
        return Colors.red;
      case "resorts":
        return Colors.cyan;
      case "guest houses":
        return Colors.lightGreen;
      case "motels":
        return Colors.deepOrange;
      case "apartments":
        return Colors.indigo;
      default:
        return const Color(0xFF0BBAF9);
    }
  }

  Future<void> _loadNearbyHotels({LocationIssue? fix}) async {
    if (_locating) return;
    setState(() => _locating = true);

    final result = fix != null
        ? await LocationService.resolve(fix)
        : await LocationService.getCurrentLocation();

    if (!mounted) return;

    setState(() {
      _locating = false;
      _locationResult = result;
      if (result.ok) {
        _nearbyFuture = ApiService.fetchNearby(
          lat: result.position!.latitude,
          lng: result.position!.longitude,
        );
      }
    });
  }

  /// Loads one page of Hospitality Services using the current filters.
  void _loadServicesPage(int page, {bool scroll = false}) {
    setState(() {
      _servicesPage = page < 1 ? 1 : page;
      _servicesFuture = ApiService.fetchServicesPage(
        page: _servicesPage,
        perPage: _servicesPerPage,
        search: _serviceFilters["search"],
        state: _serviceFilters["state"],
        lga: _serviceFilters["lga"],
        rating: _serviceFilters["rating"],
        category: _serviceFilters["category"],
      );
    });

    if (scroll) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToServices());
    }
  }

  void _applyServiceFilters(Map<String, String?> filters) {
    _serviceFilters = Map.fromEntries(
      filters.entries
          .where((e) => e.value != null && e.value!.trim().isNotEmpty),
    );
    _loadServicesPage(1, scroll: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: StatusBarScrim(
        threshold: 120,
        child: RefreshIndicator(
          onRefresh: () async {
            setState(() {
              selectedCategoryId = null; // reset filter
              _serviceFilters = {};
              _recommendedFuture = ApiService.fetchRecommended();
            });
            _loadServicesPage(1);
            LocationService.clearCache();
            await _loadNearbyHotels();
          },
          color: const Color(0xFF0BBAF9),
          child: CustomScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            slivers: [
              /// HEADER
              isLoggedIn && user != null
                  ? HomeHeaderLoggedIn(
                      user: user!,
                      onFilterTap: _openFilterDialog,
                      onSearch: _onSearchChanged,
                    )
                  : HomeHeader(
                      onFilterTap: _openFilterDialog,
                      onSearch: _onSearchChanged,
                    ),
              if (isLoggedIn && user != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Categories",
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 16),
                        FutureBuilder<List<dynamic>>(
                          future: _categoriesFuture,
                          builder: (context, snapshot) {
                            if (!snapshot.hasData) {
                              return SizedBox(
                                height: 80,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: const Color(0xFF0BBAF9),
                                  ),
                                ),
                              );
                            }

                            return SizedBox(
                              height: 120,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: snapshot.data!.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 14),
                                itemBuilder: (context, index) {
                                  final category = snapshot.data![index];

                                  return GestureDetector(
                                    onTap: () {
                                      final tappedId =
                                          ApiService.toInt(category['id']);
                                      setState(() {
                                        selectedCategoryId =
                                            selectedCategoryId == tappedId
                                                ? null
                                                : tappedId;
                                      });
                                      _applyServiceFilters({
                                        ..._serviceFilters,
                                        "category":
                                            selectedCategoryId?.toString(),
                                      });
                                    },
                                    child: Container(
                                      width: 100,
                                      height: 100,
                                      padding: const EdgeInsets.all(20),
                                      margin: const EdgeInsets.fromLTRB(
                                          10, 0, 0, 10),
                                      decoration: BoxDecoration(
                                        color: selectedCategoryId ==
                                                ApiService.toInt(category['id'])
                                            ? _getCategoryIconColor(category[
                                                'name']) // strong color when selected
                                            : _getCategoryColor(category[
                                                'name']), // soft color when not selected
                                        borderRadius: BorderRadius.circular(16),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black
                                                .withValues(alpha: 0.08),
                                            blurRadius: 8,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          CircleAvatar(
                                            radius: 20,
                                            backgroundColor:
                                                selectedCategoryId ==
                                                        ApiService.toInt(
                                                            category['id'])
                                                    ? Colors.white
                                                    : _getCategoryIconColor(
                                                        category['name']),
                                            child: Icon(
                                              _getCategoryIcon(
                                                  category['name']),
                                              size: 18,
                                              color: selectedCategoryId ==
                                                      ApiService.toInt(
                                                          category['id'])
                                                  ? _getCategoryIconColor(
                                                      category['name'])
                                                  : Colors.white,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(
                                              category['name'],
                                              maxLines: 1,
                                              textAlign: TextAlign.center,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w600,
                                                color: selectedCategoryId ==
                                                        ApiService.toInt(
                                                            category['id'])
                                                    ? Colors.white
                                                    : _getCategoryIconColor(
                                                        category['name']),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

              /// ===============================
              /// HOTEL AROUND YOU
              /// ===============================
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      /// HEADER ROW
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            "Hotel around you",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onSurface,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_locating && _nearbyFuture == null)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(12),
                            child: CircularProgressIndicator(
                              color: Color(0xFF0BBAF9),
                            ),
                          ),
                        )
                      else if (_locationResult != null && !_locationResult!.ok)
                        _locationPrompt(_locationResult!)
                      else
                        FutureBuilder<List<dynamic>>(
                          future: _nearbyFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return Center(
                                child: CircularProgressIndicator(
                                  color: const Color(0xFF0BBAF9),
                                ),
                              );
                            }

                            if (!snapshot.hasData || snapshot.data!.isEmpty) {
                              return Text(
                                "No hospitality services found near your location.",
                                style: TextStyle(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.6)),
                              );
                            }

                            // Image (~150) + text and button, which grow
                            // with the phone's text size.
                            return SizedBox(
                              height: 150 +
                                  165 *
                                      MediaQuery.textScalerOf(context).scale(1),
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: snapshot.data!.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(width: 16),
                                itemBuilder: (context, index) {
                                  return ServiceCard(
                                    service: snapshot.data![index],
                                    isCompact: true,
                                    isPrimary: index == 0, // 👈 FIRST CARD ONLY
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),

              /// ===============================
              /// RECOMMENDED HOTEL
              /// ===============================
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "Recommended Hotel",
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _isRecommendedGrid = !_isRecommendedGrid;
                          });
                        },
                        child: Icon(
                          _isRecommendedGrid
                              ? Icons.view_carousel
                              : Icons.grid_view,
                          color: const Color(0xFF0BBAF9),
                          size: 22,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 16),
              ),

              FutureBuilder<List<dynamic>>(
                future: _recommendedFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return SliverToBoxAdapter(
                      child: Center(
                        child: CircularProgressIndicator(
                          color: const Color(0xFF0BBAF9),
                        ),
                      ),
                    );
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return SliverToBoxAdapter(
                      child: Center(
                        child: Text(
                          "No recommendations available right now.",
                          style: TextStyle(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.6)),
                        ),
                      ),
                    );
                  }

                  if (_isRecommendedGrid) {
                    return SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      sliver: SliverGrid(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) {
                            return ServiceCard(
                              service: snapshot.data![index],
                            );
                          },
                          childCount: snapshot.data!.length,
                        ),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          mainAxisExtent: 150 +
                              165 * MediaQuery.textScalerOf(context).scale(1),
                        ),
                      ),
                    );
                  }

                  return SliverToBoxAdapter(
                    child: SizedBox(
                      height:
                          150 + 165 * MediaQuery.textScalerOf(context).scale(1),
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: snapshot.data!.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 16),
                        itemBuilder: (context, index) {
                          return ServiceCard(
                            service: snapshot.data![index],
                            isCompact: true,
                          );
                        },
                      ),
                    ),
                  );
                },
              ),

              /// ===============================
              /// HOSPITALITY SERVICES (PAGINATED)
              /// ===============================
              ..._hospitalityServicesSlivers(),

              /// ===============================
              /// PARTNERS
              /// ===============================
              const SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, 30, 16, 0),
                  child: PartnerLogosStrip(placement: "app_home"),
                ),
              ),

              const SliverToBoxAdapter(
                child: SizedBox(height: 40),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Shown when the location could not be read – explains why and lets the
  /// user ask again or open settings.
  Widget _locationPrompt(LocationResult result) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0BBAF9).withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(Icons.location_off_outlined, color: Color(0xFF0BBAF9)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              result.message,
              style: TextStyle(
                color: colors.onSurface.withValues(alpha: 0.8),
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed:
                _locating ? null : () => _loadNearbyHotels(fix: result.issue),
            child: _locating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(result.actionLabel),
          ),
        ],
      ),
    );
  }

  bool get _hasServiceFilters => _serviceFilters.isNotEmpty;

  List<Widget> _hospitalityServicesSlivers() {
    final colors = Theme.of(context).colorScheme;

    return [
      SliverToBoxAdapter(
        key: _servicesSectionKey,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 30, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _hasServiceFilters
                      ? "Search results"
                      : "Hospitality Services",
                  style: TextStyle(
                    color: colors.onSurface,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (_hasServiceFilters)
                TextButton.icon(
                  onPressed: () {
                    setState(() => selectedCategoryId = null);
                    _applyServiceFilters({});
                  },
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text("Clear filters"),
                ),
            ],
          ),
        ),
      ),
      FutureBuilder<Map<String, dynamic>>(
        future: _servicesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: Color(0xFF0BBAF9)),
                ),
              ),
            );
          }

          if (snapshot.hasError) {
            return SliverToBoxAdapter(
              child: AppStateView.error(
                title: "Services could not be loaded",
                error: snapshot.error,
                onRetry: () => _loadServicesPage(_servicesPage),
                compact: true,
              ),
            );
          }

          final items = List<dynamic>.from(snapshot.data?["items"] ?? []);
          final meta = Map<String, dynamic>.from(snapshot.data?["meta"] ?? {});
          final total = ApiService.toInt(meta["total"], items.length);
          final totalPages = ApiService.toInt(meta["total_pages"], 1);
          final page = ApiService.toInt(meta["page"], _servicesPage);

          if (items.isEmpty) {
            return SliverToBoxAdapter(
              child: _hasServiceFilters
                  ? AppStateView.empty(
                      icon: Icons.search_off,
                      title: "No matches",
                      message:
                          "No businesses match your search. Try other words or clear the filters.",
                      compact: true,
                    )
                  : AppStateView.empty(
                      icon: Icons.hotel_outlined,
                      title: "No hospitality services yet",
                      message:
                          "Approved businesses in your state will appear here.",
                      compact: true,
                    ),
            );
          }

          final first = (page - 1) * _servicesPerPage + 1;
          final last = first + items.length - 1;

          return SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (index < items.length) {
                    return ServiceCard(service: items[index]);
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(
                      children: [
                        Text(
                          "Showing $first–$last of $total"
                          "${snapshot.data?["offline"] == true ? " (offline)" : ""}",
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurface.withValues(alpha: 0.6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _paginationBar(page, totalPages),
                      ],
                    ),
                  );
                },
                childCount: items.length + 1,
              ),
            ),
          );
        },
      ),
    ];
  }

  /// Prev · 1 … 4 5 [6] 7 8 … 20 · Next
  Widget _paginationBar(int page, int totalPages) {
    if (totalPages <= 1) return const SizedBox.shrink();

    final pages = <int>{1, totalPages};
    for (var p = page - 1; p <= page + 1; p++) {
      if (p >= 1 && p <= totalPages) pages.add(p);
    }
    final sorted = pages.toList()..sort();

    final children = <Widget>[
      IconButton(
        tooltip: "Previous page",
        onPressed:
            page > 1 ? () => _loadServicesPage(page - 1, scroll: true) : null,
        icon: const Icon(Icons.chevron_left),
      ),
    ];

    int? previous;
    for (final p in sorted) {
      if (previous != null && p - previous > 1) {
        children.add(const Padding(
          padding: EdgeInsets.symmetric(horizontal: 2),
          child: Text("…"),
        ));
      }
      final selected = p == page;
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: selected ? null : () => _loadServicesPage(p, scroll: true),
            child: Container(
              constraints: const BoxConstraints(minWidth: 34),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFF0BBAF9) : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF0BBAF9)),
              ),
              child: Text(
                "$p",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected ? Colors.white : const Color(0xFF0BBAF9),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
      );
      previous = p;
    }

    children.add(
      IconButton(
        tooltip: "Next page",
        onPressed: page < totalPages
            ? () => _loadServicesPage(page + 1, scroll: true)
            : null,
        icon: const Icon(Icons.chevron_right),
      ),
    );

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  void _openFilterDialog() {
    final searchController = TextEditingController();
    String? selectedRating;

    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return Dialog(
              backgroundColor: Theme.of(context).colorScheme.surface,
              insetPadding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      /// HEADER
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Icon(
                              Icons.arrow_back,
                              color: Color(0xFF0BBAF9),
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              "Enter Specification",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onSurface,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 22),
                        ],
                      ),

                      const SizedBox(height: 28),

                      /// STATE DROPDOWN
                      _buildLabel("Country"),
                      const SizedBox(height: 8),
                      FutureBuilder<List<StateModel>>(
                        future: statesFuture,
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                                child: CircularProgressIndicator());
                          }

                          return _buildStyledDropdown<StateModel>(
                            hint: "State",
                            value: selectedState,
                            items: snapshot.data!
                                .map(
                                  (state) => DropdownMenuItem(
                                    value: state,
                                    child: Text(
                                      state.name,
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              setStateDialog(() {
                                selectedState = value;
                                selectedLga = null;

                                if (value != null) {
                                  // 🔥 Load LGAs for selected state
                                  lgaFuture = ApiService.fetchLgas(
                                    stateId: value.id,
                                  );
                                } else {
                                  // 🔥 If state cleared → load ALL LGAs
                                  lgaFuture = ApiService.fetchLgas();
                                }
                              });
                            },
                          );
                        },
                      ),

                      const SizedBox(height: 20),

                      /// LGA DROPDOWN
                      _buildLabel("Local Government"),
                      const SizedBox(height: 8),
                      FutureBuilder<List<LgaModel>>(
                        future: lgaFuture,
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }

                          return _buildStyledDropdown<LgaModel>(
                            hint: "Select LGA",
                            value: selectedLga,
                            items: snapshot.data!
                                .map(
                                  (lga) => DropdownMenuItem(
                                    value: lga,
                                    child: Text(
                                      lga.name,
                                      style: TextStyle(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurface),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              setStateDialog(() {
                                selectedLga = value;
                              });
                            },
                          );
                        },
                      ),

                      const SizedBox(height: 20),

                      /// HOTEL NAME
                      _buildLabel("Hotel Name"),
                      const SizedBox(height: 8),
                      _buildTextField("Type Hotel name here", searchController),

                      const SizedBox(height: 20),

                      /// RATINGS
                      _buildLabel("Ratings"),
                      const SizedBox(height: 8),
                      _buildStyledDropdown<String>(
                        hint: "Choose ratings",
                        value: selectedRating,
                        items: ["1", "2", "3", "4", "5"]
                            .map(
                              (rating) => DropdownMenuItem(
                                value: rating,
                                child: Text(
                                  "$rating Star",
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurface),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setStateDialog(() {
                            selectedRating = value;
                          });
                        },
                      ),

                      const SizedBox(height: 30),

                      /// PROCEED BUTTON
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF0BBAF9),
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            elevation: 0,
                          ),
                          onPressed: () {
                            Navigator.pop(context);

                            _applyServiceFilters({
                              "search": searchController.text,
                              "state": selectedState?.id.toString(),
                              "lga": selectedLga?.id.toString(),
                              "rating": selectedRating,
                              "category": selectedCategoryId?.toString(),
                            });
                          },
                          child: Text(
                            "Proceed",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  IconData _getCategoryIcon(String name) {
    switch (name.toLowerCase()) {
      case "hotels":
        return Icons.hotel;
      case "restaurants":
        return Icons.restaurant;
      case "lounges":
        return Icons.weekend;
      case "clubs":
        return Icons.nightlife;
      case "bars":
        return Icons.local_bar;
      case "event centers":
        return Icons.event;
      case "resorts":
        return Icons.park;
      case "guest houses":
        return Icons.home;
      case "motels":
        return Icons.directions_car;
      case "apartments":
        return Icons.apartment;
      default:
        return Icons.category;
    }
  }

  Widget _buildTextField(String hint, TextEditingController controller) {
    return SizedBox(
      width: double.infinity,
      child: TextField(
        controller: controller,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
              color: Theme.of(context)
                  .colorScheme
                  .onSurface
                  .withValues(alpha: 0.6)),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: const Color(0xFF0BBAF9),
              width: 1,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(
              color: const Color(0xFF0BBAF9),
              width: 2,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStyledDropdown<T>({
    required String hint,
    required T? value,
    required List<DropdownMenuItem<T>> items,
    required Function(T?) onChanged,
  }) {
    return SizedBox(
      width: double.infinity,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF0BBAF9),
            width: 1,
          ),
        ),
        child: DropdownButtonFormField<T>(
          isExpanded: true,
          dropdownColor: Theme.of(context).colorScheme.surface,
          initialValue: items.any((item) => item.value == value) ? value : null,
          decoration: InputDecoration(
            filled: true,
            fillColor:
                Theme.of(context).colorScheme.surface, // 🔵 background color
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
          hint: Text(
            hint,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          icon: Icon(
            Icons.keyboard_arrow_down,
            color: Theme.of(context).colorScheme.onSurface,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Future<void> _checkLogin() async {
    final logged = await AuthService.isLoggedIn();
    final userData = await AuthService.getUser();

    if (!mounted) return;
    setState(() {
      isLoggedIn = logged;
      user = userData;
    });
  }
}
