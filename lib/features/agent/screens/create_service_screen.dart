import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/models/state_model.dart';
import '../../../core/models/lga_model.dart';
import 'create_service_step2.dart';

class CreateServiceStep1 extends StatefulWidget {
  const CreateServiceStep1({super.key});

  @override
  State<CreateServiceStep1> createState() => _CreateServiceStep1State();
}

class _CreateServiceStep1State extends State<CreateServiceStep1> {
  final nameController = TextEditingController();
  final addressController = TextEditingController();
  final contactPersonController = TextEditingController();
  final contactNumberController = TextEditingController();
  final websiteController = TextEditingController();

  String? agentName;
  int? agentId;

  List<dynamic> categories = [];
  int? selectedCategoryId;

  List<StateModel> states = [];
  StateModel? selectedState;

  List<LgaModel> lgas = [];
  LgaModel? selectedLga;

  bool loading = true;

  @override
  void initState() {
    super.initState();
    loadInitialData();
  }

  Future<void> loadInitialData() async {
    final token = await AuthService.getToken();
    final user = await ApiService.getProfile(token!);

    final cats = await ApiService.fetchCategories();
    final statesData = await ApiService.fetchStates();

    int? userStateId = user["state_id"];
    int? userLgaId = int.tryParse(user["lga_id"].toString());

    // ✅ ALWAYS assign state
    StateModel? foundState;
    if (statesData.isNotEmpty) {
      foundState = statesData.firstWhere(
        (s) => s.id == userStateId,
        orElse: () => statesData.first,
      );
    }

    setState(() {
      agentName = user["full_name"];
      agentId = user["id"];
      categories = cats;
      states = statesData;
      selectedCategoryId = cats.isNotEmpty ? cats[0]["id"] : null;
      selectedState = foundState;
      loading = false;
    });

    // ✅ Load LGAs
    if (foundState != null) {
      final lgaData = await ApiService.fetchLgas(stateId: foundState.id);

      LgaModel? foundLga;
      if (lgaData.isNotEmpty) {
        foundLga = lgaData.firstWhere(
          (l) => l.id == userLgaId,
          orElse: () => lgaData.first,
        );
      }

      setState(() {
        lgas = lgaData;
        selectedLga = foundLga;
      });
    }
  }

  Future<void> loadLgas(int stateId) async {
    final lgaData = await ApiService.fetchLgas(stateId: stateId);

    setState(() {
      lgas = lgaData;
    });
  }

  void continueStep() {
    if (nameController.text.isEmpty ||
        addressController.text.isEmpty ||
        selectedCategoryId == null ||
        selectedState == null ||
        selectedLga == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please fill all required fields")),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateServiceStep2(
          step1Data: {
            "business_name": nameController.text,
            "address": addressController.text,
            "contact_person": contactPersonController.text,
            "contact_number": contactNumberController.text,
            "website": websiteController.text,
            "category_id": selectedCategoryId,
            "state_id": selectedState!.id,
            "lga_id": selectedLga!.id,
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 25),
          child: Column(
            children: [
              const SizedBox(height: 20),
              Align(
                alignment: Alignment.centerLeft,
                child: GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: const CircleAvatar(
                    backgroundColor: Color(0xff1EA7D7),
                    child: Icon(Icons.arrow_back, color: Colors.white),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "Property Details",
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 30),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      _input("Name of Establishment", nameController),
                      _input("Address and location", addressController),

                      /// CATEGORY
                      _categoryDropdown(),

                      /// STATE
                      _readonlyField("State", selectedState?.name ?? ""),
                      _readonlyField("LGA", selectedLga?.name ?? ""),

                      _input("Contact person", contactPersonController),
                      _input("Contact Number", contactNumberController),
                      _input("Website/email", websiteController),

                      _readonlyField("Agent Name", agentName ?? ""),
                      _readonlyField("Agent ID", "#ID$agentId"),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff1EA7D7),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: continueStep,
                  child: const Text("Save & Continue  →"),
                ),
              ),
              const SizedBox(height: 25),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Theme.of(context).colorScheme.surface,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _categoryDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: DropdownButtonFormField<int>(
        initialValue: selectedCategoryId,
        items: categories.map<DropdownMenuItem<int>>((cat) {
          return DropdownMenuItem(
            value: cat["id"],
            child: Text(cat["name"]),
          );
        }).toList(),
        onChanged: (val) => setState(() => selectedCategoryId = val),
        decoration: _dropdownDecoration("Service Category"),
      ),
    );
  }

  InputDecoration _dropdownDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
  }

 Widget _readonlyField(String label, String value) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value.isEmpty ? "Loading..." : value,
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ],
    ),
  );
}
}
