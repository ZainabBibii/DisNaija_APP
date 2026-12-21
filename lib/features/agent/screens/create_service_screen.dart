// ignore_for_file: empty_catches

import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/models/lga_model.dart';
import '../../../core/models/state_model.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/connectivity_service.dart';
import '../../../core/services/location_service.dart';
import '../../../core/widgets/offline_banner.dart';
import 'create_service_step2.dart';
import '../../../core/utils/user_message.dart';

class CreateServiceStep1 extends StatefulWidget {
  const CreateServiceStep1({
    super.key,
  });

  @override
  State<CreateServiceStep1> createState() => _CreateServiceStep1State();
}

class _CreateServiceStep1State extends State<CreateServiceStep1> {
  /// =====================================================
  /// CONTROLLERS
  /// =====================================================

  final TextEditingController nameController = TextEditingController();

  final TextEditingController addressController = TextEditingController();

  final TextEditingController contactPersonController = TextEditingController();

  final TextEditingController contactNumberController = TextEditingController();

  final TextEditingController emailController = TextEditingController();

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  StreamSubscription<bool>? _connectivitySubscription;

  Timer? _draftTimer;

  bool isOffline = false;

  /// =====================================================
  /// USER
  /// =====================================================

  String? agentName;

  int? agentId;

  /// =====================================================
  /// DATA
  /// =====================================================

  List<dynamic> categories = [];

  int? selectedCategoryId;

  List<StateModel> states = [];

  StateModel? selectedState;

  List<LgaModel> lgas = [];

  LgaModel? selectedLga;

  /// =====================================================
  /// UI
  /// =====================================================

  bool loading = true;

  bool submitting = false;

  /// =====================================================
  /// INIT
  /// =====================================================

  @override
  void initState() {
    super.initState();

    _listenConnectivity();

    _initialize();
  }

  /// =====================================================
  /// DISPOSE
  /// =====================================================

  @override
  void dispose() {
    _connectivitySubscription?.cancel();

    _draftTimer?.cancel();

    nameController.dispose();

    addressController.dispose();

    contactPersonController.dispose();

    contactNumberController.dispose();

    emailController.dispose();

    super.dispose();
  }

  /// =====================================================
  /// INITIALIZE
  /// =====================================================

  Future<void> _initialize() async {
    await _loadDraft();

    _startDraftAutoSave();

    await loadInitialData();
  }

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  void _listenConnectivity() {
    isOffline = !ConnectivityService.isOnline;

    _connectivitySubscription?.cancel();

    _connectivitySubscription =
        ConnectivityService.connectionStream.listen((connected) {
      if (!mounted) return;

      setState(() {
        isOffline = !connected;
      });
    });
  }

  /// =====================================================
  /// AUTO SAVE DRAFT
  /// =====================================================

  void _startDraftAutoSave() {
    _draftTimer?.cancel();

    _draftTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) async {
        await _saveDraft();
      },
    );
  }

  /// =====================================================
  /// SAVE DRAFT
  /// =====================================================

  Future<void> _saveDraft() async {
    try {
      await ApiService.saveDraftLocally(
        {
          "business_name": nameController.text.trim(),
          "address": addressController.text.trim(),
          "contact_person": contactPersonController.text.trim(),
          "phone": contactNumberController.text.trim(),
          "email": emailController.text.trim(),
          "category_id": selectedCategoryId,
          "state_id": selectedState?.id,
          "lga_id": selectedLga?.id,
          "state_name": selectedState?.name,
          "lga_name": selectedLga?.name,
        },
      );
    } catch (_) {}
  }

  /// =====================================================
  /// LOAD DRAFT
  /// =====================================================

  Future<void> _loadDraft() async {
    try {
      final draft = await ApiService.getDraftLocally();

      if (draft == null) {
        return;
      }

      final step1Data = draft["step1Data"];

      if (step1Data == null) {
        return;
      }

      final data = Map<String, dynamic>.from(
        step1Data,
      );

      nameController.text = data["business_name"] ?? "";

      addressController.text = data["address"] ?? "";

      contactPersonController.text = data["contact_person"] ?? "";

      contactNumberController.text = data["phone"] ?? "";

      emailController.text = data["email"] ?? "";

      selectedCategoryId = data["category_id"];
    } catch (e) {
    }
  }

  /// =====================================================
  /// LOAD INITIAL DATA
  /// =====================================================

  Future<void> loadInitialData() async {
    try {
      final token = await AuthService.getToken();

      if (token == null || token.isEmpty) {
        if (!mounted) return;

        setState(() {
          loading = false;
        });

        return;
      }

      final user = await ApiService.getProfile(
        token,
      );

      final fetchedCategories = await ApiService.fetchCategories();

      final fetchedStates = await ApiService.fetchStates();

      final draft = await ApiService.getDraftLocally();

      final step1Draft = draft?["step1Data"];

      int? draftStateId;
      int? draftLgaId;

      if (step1Draft != null) {
        final draftMap = Map<String, dynamic>.from(
          step1Draft,
        );

        draftStateId = draftMap["state_id"];

        draftLgaId = draftMap["lga_id"];
      }

      int? userStateId = draftStateId ??
          int.tryParse(
            user["state_id"].toString(),
          );

      int? userLgaId = draftLgaId ??
          int.tryParse(
            user["lga_id"].toString(),
          );

      StateModel? defaultState;

      if (fetchedStates.isNotEmpty) {
        defaultState = fetchedStates.firstWhere(
          (state) {
            return state.id.toString() == userStateId.toString();
          },
          orElse: () => fetchedStates.first,
        );
      }

      /// LOAD LGAS FIRST
      List<LgaModel> fetchedLgas = [];

      LgaModel? defaultLga;

      if (defaultState != null) {
        fetchedLgas = await ApiService.fetchLgas(
          stateId: defaultState.id,
        );

        if (fetchedLgas.isNotEmpty) {
          defaultLga = fetchedLgas.firstWhere(
            (lga) {
              return lga.id.toString() == userLgaId.toString();
            },
            orElse: () => fetchedLgas.first,
          );
        }
      }

      if (!mounted) return;

      /// SET EVERYTHING ONCE
      setState(() {
        agentName = user["full_name"];

        agentId = int.tryParse(
          user["id"].toString(),
        );

        categories = fetchedCategories;

        states = fetchedStates;

        selectedCategoryId ??=
            fetchedCategories.isNotEmpty ? fetchedCategories.first["id"] : null;

        selectedState = defaultState;

        lgas = fetchedLgas;

        selectedLga = defaultLga;

        loading = false;
      });

    } catch (e) {

      if (!mounted) return;

      setState(() {
        loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(userMessage(e)),
        ),
      );
    }
  }

  /// =====================================================
  /// LOAD LGAS
  /// =====================================================

  Future<void> loadLgas(
    int stateId,
  ) async {
    try {
      final fetchedLgas = await ApiService.fetchLgas(
        stateId: stateId,
      );

      if (!mounted) return;

      setState(() {
        lgas = fetchedLgas;

        selectedLga = fetchedLgas.isNotEmpty ? fetchedLgas.first : null;
      });
    } catch (_) {}
  }

  /// =====================================================
  /// VALIDATE
  /// =====================================================

  bool _validate() {
    if (nameController.text.trim().isEmpty ||
        addressController.text.trim().isEmpty ||
        contactPersonController.text.trim().isEmpty ||
        contactNumberController.text.trim().isEmpty ||
        emailController.text.trim().isEmpty ||
        selectedCategoryId == null ||
        selectedState == null ||
        selectedLga == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please fill all required fields",
          ),
        ),
      );

      return false;
    }

    if (!emailController.text.trim().contains("@")) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Please enter a valid email",
          ),
        ),
      );

      return false;
    }

    return true;
  }

  /// =====================================================
  /// CONTINUE
  /// =====================================================

  Future<void> continueStep() async {
    if (submitting) return;

    final valid = _validate();

    if (!valid) {
      return;
    }

    if (isOffline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Offline mode active. Data will sync automatically later.",
          ),
        ),
      );
    }

    if (!mounted) return;

    // Record where the facility is (shown on the admin facility profile and
    // used for "Hotels near you"). If the first request fails the agent is
    // told why and can retry or open settings; they may also skip it.
    setState(() => submitting = true);
    final position = await LocationService.requestWithDialog(
      context,
      purpose: "Stand at the facility so its GPS location can be recorded.",
    );
    if (!mounted) return;
    setState(() => submitting = false);

    await ApiService.saveDraftLocally(
      {
        "step": 1,
        "step1Data": {
          "business_name": nameController.text.trim(),
          "address": addressController.text.trim(),
          "contact_person": contactPersonController.text.trim(),
          "phone": contactNumberController.text.trim(),
          "email": emailController.text.trim(),
          "category_id": selectedCategoryId,
          "state_id": selectedState?.id,
          "lga_id": selectedLga?.id,
          "state_name": selectedState?.name,
          "lga_name": selectedLga?.name,
          if (position != null) "latitude": position.latitude,
          if (position != null) "longitude": position.longitude,
        },
      },
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateServiceStep2(
          step1Data: {
            "business_name": nameController.text.trim(),
            "address": addressController.text.trim(),
            "contact_person": contactPersonController.text.trim(),
            "phone": contactNumberController.text.trim(),
            "email": emailController.text.trim(),
            "category_id": selectedCategoryId,
            "state_id": selectedState!.id,
            "state_name": selectedState!.name,
            "lga_id": selectedLga!.id,
            "lga_name": selectedLga!.name,
            if (position != null) "latitude": position.latitude,
            if (position != null) "longitude": position.longitude,
          },
        ),
      ),
    );
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(BuildContext context) {
    if (loading) {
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                ),
                child: Column(
                  children: [
                    const SizedBox(
                      height: 20,
                    ),

                    /// BACK BUTTON

                    Align(
                      alignment: Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.pop(
                            context,
                          );
                        },
                        child: const CircleAvatar(
                          backgroundColor: Color(
                            0xff1EA7D7,
                          ),
                          child: Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 24,
                    ),

                    const Text(
                      "Property Details",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 8,
                    ),

                    Text(
                      isOffline
                          ? "Offline mode enabled. Your progress will sync automatically."
                          : "Enter establishment information to continue.",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color:
                            Theme.of(context).colorScheme.onSurface.withValues(
                                  alpha: 0.65,
                                ),
                      ),
                    ),

                    const SizedBox(
                      height: 30,
                    ),

                    Expanded(
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Column(
                          children: [
                            _input(
                              "Name of Establishment",
                              nameController,
                              icon: Icons.business,
                            ),
                            _input(
                              "Address and Location",
                              addressController,
                              icon: Icons.location_on,
                              maxLines: 2,
                            ),
                            _categoryDropdown(),
                            _readonlyField(
                              "State",
                              selectedState?.name ?? "",
                              icon: Icons.map,
                            ),
                            _readonlyField(
                              "LGA",
                              selectedLga?.name ?? "",
                              icon: Icons.location_city,
                            ),
                            _input(
                              "Contact Person",
                              contactPersonController,
                              icon: Icons.person,
                            ),
                            _input(
                              "Contact Number",
                              contactNumberController,
                              icon: Icons.phone,
                              keyboardType: TextInputType.phone,
                            ),
                            _input(
                              "Email Address",
                              emailController,
                              icon: Icons.email,
                              keyboardType: TextInputType.emailAddress,
                            ),
                            _readonlyField(
                              "Agent Name",
                              agentName ?? "",
                              icon: Icons.badge,
                            ),
                            _readonlyField(
                              "Agent ID",
                              "#ID$agentId",
                              icon: Icons.numbers,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    SizedBox(
                      width: double.infinity,
                      height: 58,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(
                            0xff1EA7D7,
                          ),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              30,
                            ),
                          ),
                        ),
                        onPressed: continueStep,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Text(
                              "Save & Continue",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            SizedBox(
                              width: 8,
                            ),
                            Icon(
                              Icons.arrow_forward,
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 25,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// INPUT FIELD
  /// =====================================================

  Widget _input(
    String label,
    TextEditingController controller, {
    IconData? icon,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 18,
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: icon != null ? Icon(icon) : null,
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              14,
            ),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              14,
            ),
            borderSide: BorderSide(
              color: Theme.of(context).colorScheme.outline.withValues(
                    alpha: 0.08,
                  ),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(
              14,
            ),
            borderSide: const BorderSide(
              color: Color(
                0xff1EA7D7,
              ),
              width: 1.5,
            ),
          ),
        ),
      ),
    );
  }

  /// =====================================================
  /// CATEGORY DROPDOWN
  /// =====================================================

  Widget _categoryDropdown() {
    return Padding(
      padding: const EdgeInsets.only(
        bottom: 18,
      ),
      child: DropdownButtonFormField<int>(
        initialValue: selectedCategoryId,
        items: categories.map<DropdownMenuItem<int>>(
          (cat) {
            return DropdownMenuItem(
              value: cat["id"],
              child: Text(
                cat["name"],
              ),
            );
          },
        ).toList(),
        onChanged: (value) async {
          setState(() {
            selectedCategoryId = value;
          });

          if (value != null) {
            /// PRELOAD DYNAMIC FIELDS
            await ApiService.fetchDynamicFields(
              value,
            );

            /// PRELOAD QUESTIONNAIRE TEMPLATE
            await ApiService.fetchQuestionnaireTemplate(
              value,
            );

          }
        },
        decoration: _dropdownDecoration(
          "Service Category",
        ),
      ),
    );
  }

  /// =====================================================
  /// DROPDOWN DECORATION
  /// =====================================================

  InputDecoration _dropdownDecoration(
    String label,
  ) {
    return InputDecoration(
      labelText: label,
      prefixIcon: const Icon(
        Icons.category,
      ),
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          14,
        ),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          14,
        ),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(
                alpha: 0.08,
              ),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(
          14,
        ),
        borderSide: const BorderSide(
          color: Color(
            0xff1EA7D7,
          ),
          width: 1.5,
        ),
      ),
    );
  }

  /// =====================================================
  /// READONLY FIELD
  /// =====================================================

  Widget _readonlyField(
    String label,
    String value, {
    IconData? icon,
  }) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(
            height: 6,
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 16,
            ),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(
                14,
              ),
              border: Border.all(
                color: colors.outline.withValues(
                  alpha: 0.15,
                ),
              ),
            ),
            child: Row(
              children: [
                if (icon != null)
                  Padding(
                    padding: const EdgeInsets.only(
                      right: 10,
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: colors.primary,
                    ),
                  ),
                Expanded(
                  child: Text(
                    value.isEmpty ? "Loading..." : value,
                    style: TextStyle(
                      fontSize: 16,
                      color: colors.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
