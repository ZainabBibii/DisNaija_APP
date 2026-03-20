import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import 'create_service_step3.dart';

class CreateServiceStep2 extends StatefulWidget {
  final Map<String, dynamic> step1Data;

  const CreateServiceStep2({
    super.key,
    required this.step1Data,
  });

  @override
  State<CreateServiceStep2> createState() => _CreateServiceStep2State();
}

class _CreateServiceStep2State extends State<CreateServiceStep2> {
  final roomsController = TextEditingController();
  final floorsController = TextEditingController();
  final yearController = TextEditingController();
  final registrationController = TextEditingController();

  List<dynamic> categories = [];

  String ownershipType = "Private";

  bool loadingCategories = true;

  @override
  void initState() {
    super.initState();
    loadCategories();
  }

  /* ===============================
     LOAD CATEGORIES FROM DB
  ================================= */
  Future<void> loadCategories() async {
    try {
      final data = await ApiService.fetchCategories();

      setState(() {
        categories = data;
        loadingCategories = false;
      });
    } catch (e) {
      setState(() => loadingCategories = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to load categories")),
      );
    }
  }

  /* ===============================
     VALIDATE & CONTINUE
  ================================= */
  void continueStep() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateServiceStep3(
          step1Data: widget.step1Data,
          step2Data: {
            "rooms": roomsController.text,
            "floors": floorsController.text,
            "year_established": yearController.text,
            "ownership_type": ownershipType,
            "registration_number": registrationController.text,
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                "Added Information",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
             Text(
                "Enter extra details to make your property listing more attractive and informative.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.54)),
              ),
              const SizedBox(height: 30),
              Expanded(
                child: loadingCategories
                    ? const Center(
                        child: CircularProgressIndicator(),
                      )
                    : SingleChildScrollView(
                        child: Column(
                          children: [
                            _inputField("Number of rooms", roomsController),
                            _inputField("Number of floors", floorsController),
                            _inputField("Year Established", yearController),
                            _dropdownField(
                              "Ownership Type",
                              ownershipType,
                              ["Private", "Government", "Partnership"],
                              (val) => setState(() => ownershipType = val!),
                            ),
                            _inputField(
                              "Business Registration Number",
                              registrationController,
                            ),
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
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  onPressed: continueStep,
                  child: const Text(
                    "Save & Continue  →",
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 25),
            ],
          ),
        ),
      ),
    );
  }

  /* ===============================
     INPUT FIELD
  ================================= */
  Widget _inputField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: "Type here",
              filled: true,
              fillColor: Theme.of(context)
                        .colorScheme
                        .surface  ,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /* ===============================
     DROPDOWN FIELD
  ================================= */
  Widget _dropdownField(
    String label,
    String value,
    List<String> items,
    Function(String?) onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          DropdownButtonFormField(
            initialValue : value,
            items: items
                .map((e) => DropdownMenuItem(
                      value: e,
                      child: Text(e),
                    ))
                .toList(),
            onChanged: onChanged,
            decoration: InputDecoration(
              filled: true,
              fillColor: Theme.of(context)
                        .colorScheme
                        .surface,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
