import 'package:flutter/material.dart';
import '../../core/services/api_service.dart';
import 'widgets/service_card.dart';
import 'widgets/home_header.dart';
import '../../core/models/state_model.dart';
import '../../core/models/lga_model.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/auth_service.dart';
import 'widgets/home_header_logged_in.dart';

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

  @override
  void initState() {
    super.initState();
    statesFuture = ApiService.fetchStates();
    lgaFuture = ApiService.fetchLgas();

    _recommendedFuture = ApiService.fetchRecommended();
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

  Future<void> _loadNearbyHotels() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return;
    }

    Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    setState(() {
      _nearbyFuture = ApiService.fetchNearby(
        lat: position.latitude,
        lng: position.longitude,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: RefreshIndicator(
        onRefresh: () async {
          setState(() {
            selectedCategoryId = null; // reset filter
            _recommendedFuture = ApiService.fetchRecommended();
          });
          await _loadNearbyHotels();
        },
        color: const Color(0xFF0BBAF9),
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            /// HEADER
            isLoggedIn && user != null
                ? HomeHeaderLoggedIn(
                    user: user!,
                    onFilterTap: _openFilterDialog,
                    onSearch: (value) {
                      setState(() {
                        _recommendedFuture =
                            ApiService.fetchServices(search: value);
                      });
                    },
                  )
                : HomeHeader(
                    onFilterTap: _openFilterDialog,
                    onSearch: (value) {
                      setState(() {
                        _recommendedFuture =
                            ApiService.fetchServices(search: value);
                      });
                    },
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
                                    setState(() {
                                      if (selectedCategoryId ==
                                          category['id']) {
                                        // 🔥 If already selected → deselect
                                        selectedCategoryId = null;

                                        // Reload default recommended
                                        _recommendedFuture =
                                            ApiService.fetchRecommended();
                                      } else {
                                        // 🔥 Select new category
                                        selectedCategoryId = category['id'];

                                        _recommendedFuture =
                                            ApiService.fetchServices(
                                          category:
                                              selectedCategoryId.toString(),
                                        );
                                      }
                                    });
                                  },
                                  child: Container(
                                    width: 100,
                                    height: 100,
                                    padding: const EdgeInsets.all(20),
                                    margin:
                                        const EdgeInsets.fromLTRB(10, 0, 0, 10),
                                    decoration: BoxDecoration(
                                      color: selectedCategoryId ==
                                              category['id']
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
                                          backgroundColor: selectedCategoryId ==
                                                  category['id']
                                              ? Colors.white
                                              : _getCategoryIconColor(
                                                  category['name']),
                                          child: Icon(
                                            _getCategoryIcon(category['name']),
                                            size: 18,
                                            color: selectedCategoryId ==
                                                    category['id']
                                                ? _getCategoryIconColor(
                                                    category['name'])
                                                : Colors.white,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          category['name'],
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: selectedCategoryId ==
                                                    category['id']
                                                ? Colors.white
                                                : _getCategoryIconColor(
                                                    category['name']),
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
                            "No nearby hotels found",
                            style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurface
                                    .withValues(alpha: 0.6)),
                          );
                        }

                        return SizedBox(
                          height: 280,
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
                        "No recommended hotels",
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
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        mainAxisSpacing: 16,
                        crossAxisSpacing: 16,
                        mainAxisExtent: 300, // 👈 increase height here
                      ),
                    ),
                  );
                }

                return SliverToBoxAdapter(
                  child: SizedBox(
                    height: 280,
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

            const SliverToBoxAdapter(
              child: SizedBox(height: 40),
            ),
          ],
        ),
      ),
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

                            setState(() {
                              _recommendedFuture = ApiService.fetchServices(
                                search: searchController.text,
                                state: selectedState?.id.toString(),
                                lga: selectedLga?.id.toString(),
                                rating: selectedRating,
                              );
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

    setState(() {
      isLoggedIn = logged;
      user = userData;
    });
  }
}
