import 'package:flutter/material.dart';
import '../../../core/services/api_service.dart';
import 'classification_screen.dart';

class CreateServiceStep3 extends StatefulWidget {
  final Map<String, dynamic> step1Data;
  final Map<String, dynamic> step2Data;

  const CreateServiceStep3({
    super.key,
    required this.step1Data,
    required this.step2Data,
  });

  @override
  State<CreateServiceStep3> createState() => _CreateServiceStep3State();
}

class _CreateServiceStep3State extends State<CreateServiceStep3> {
  String licensedAuthority = "Yes";
  String publicDisplay = "Yes";
  String affiliation = "Yes";

  bool loading = false;

  Future<void> submitService() async {
    setState(() => loading = true);

    try {
      final payload = {
        ...widget.step1Data,
        ...widget.step2Data,
        "licensed_authority": licensedAuthority,
        "public_display": publicDisplay,
        "affiliation": affiliation,
      };

      final result = await ApiService.createService(payload);

      if (!mounted) return;

      if (result["status"] == true) {
        if (result["data"] == null || result["data"]["service_id"] == null) {
          throw Exception("Service ID missing from server");
        }

        int newServiceId = int.parse(result["data"]["service_id"].toString());

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ClassificationScreen(serviceId: newServiceId),
          ),
        );
      } else {
        throw Exception(result["message"] ?? "Failed to create service");
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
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
                "Legal Information",
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                "Provide legal information about your establishment.",
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.54)),
              ),
              const SizedBox(height: 30),
              _dropdown("Licensed to Appropriate Authority", licensedAuthority,
                  (v) => setState(() => licensedAuthority = v!)),
              _dropdown("Licensed Current and Public Display?", publicDisplay,
                  (v) => setState(() => publicDisplay = v!)),
              _dropdown("Affiliation with Hospitality Association?",
                  affiliation, (v) => setState(() => affiliation = v!)),
              const Spacer(),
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
                  onPressed: loading ? null : submitService,
                  child: loading
                      ? CircularProgressIndicator(
                          color: Theme.of(context).colorScheme.surface)
                      : const Text(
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

  Widget _dropdown(String label, String value, Function(String?) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          DropdownButtonFormField(
            initialValue : value,
            items: ["Yes", "No"]
                .map((e) => DropdownMenuItem(value: e, child: Text(e)))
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
