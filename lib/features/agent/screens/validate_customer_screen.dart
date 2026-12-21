// ignore_for_file: empty_catches

import 'package:flutter/material.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/auth_service.dart';
import 'create_service_screen.dart';

/// =====================================================================
/// VALIDATE CUSTOMER SCREEN
/// =====================================================================
///
/// Activated-state ABSSIN flow:
///
/// VALID ABSSIN
///     -> Save customer
///     -> Show customer
///     -> Enable Continue
///
/// INVALID / NO ABSSIN
///     -> Show Create ABSSIN option
///     -> Select Individual / Non-Individual
///     -> Complete registration
///     -> Receive ABSSIN
///     -> Save data
///     -> Enable Continue
///
/// There is NO Skip button.
/// There is NO Validate another customer option.
///

class ValidateCustomerScreen extends StatefulWidget {
  const ValidateCustomerScreen({super.key});

  @override
  State<ValidateCustomerScreen> createState() => _ValidateCustomerScreenState();
}

class _ValidateCustomerScreenState extends State<ValidateCustomerScreen> {
  final TextEditingController abssinController = TextEditingController();

  bool loadingProfile = true;
  bool validating = false;

  int? agentStateId;
  String? agentStateName;

  bool abssinRequired = true;

  Map<String, dynamic>? validatedCustomer;

  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _loadAgentState();
  }

  @override
  void dispose() {
    abssinController.dispose();
    super.dispose();
  }

  // ===================================================================
  // LOAD AGENT STATE
  // ===================================================================

  Future<void> _loadAgentState() async {
    try {
      final token = await AuthService.getToken();

      if (token == null || token.isEmpty) {
        if (!mounted) return;

        setState(() {
          loadingProfile = false;
        });

        return;
      }

      final user = await ApiService.getProfile(token);

      if (!mounted) return;

      final stateId = int.tryParse(
        (user["state_id"] ?? "").toString(),
      );

      // ABSSIN is switched off by the Super Admin (or not required for this
      // state) → go straight to the onboarding form.
      if (!await ApiService.isAbssinRequired(stateId)) {
        if (!mounted) return;
        _openCreateServiceForm();
        return;
      }

      if (!mounted) return;

      setState(() {
        agentStateId = stateId;

        agentStateName = user["state_name"]?.toString();

        loadingProfile = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        loadingProfile = false;
      });
    }
  }

  // ===================================================================
  // VALIDATE CUSTOMER
  // ===================================================================

  Future<void> _validate() async {
    final customerId = abssinController.text.trim();

    if (customerId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            "Enter the ABSSIN number or create a new ABSSIN.",
          ),
        ),
      );

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      validating = true;
      errorMessage = null;
      validatedCustomer = null;
    });

    try {
      final result = await ApiService.validateAbssin(
        customerId: customerId,
        stateId: agentStateId,
      );

      if (!mounted) return;

      final isValidated = result["validated"] == true;

      setState(() {
        validating = false;
      });

      if (result["abssin_required"] == false) {
        _openCreateServiceForm();
        return;
      }

      if (isValidated) {
        final customer = result["customer"];

        if (customer is Map) {
          setState(() {
            validatedCustomer = Map<String, dynamic>.from(customer);
          });

          return;
        }

        setState(() {
          errorMessage =
              "Customer was validated but no customer data was returned.";
        });

        return;
      }

      // ===============================================================
      // INVALID ABSSIN
      // ===============================================================

      setState(() {
        errorMessage = result["message"]?.toString() ??
            "This ABSSIN could not be validated.";
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        validating = false;

        errorMessage = e.toString().replaceFirst("Exception: ", "");
      });
    }
  }

  // ===================================================================
  // CREATE ABSSIN
  // ===================================================================

  Future<void> _openCreateAbssin() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateAbssinScreen(
          stateName: agentStateName,
          stateId: agentStateId,
        ),
      ),
    );

    if (!mounted) return;

    if (result is Map<String, dynamic>) {
      final createdCustomer = result["customer"];

      if (createdCustomer is Map) {
        setState(() {
          validatedCustomer = Map<String, dynamic>.from(createdCustomer);

          errorMessage = null;
        });
      }
    }
  }

  // ===================================================================
  // CONTINUE
  // ===================================================================

  void _goToCreateService() {
    if (validatedCustomer == null) {
      return;
    }

    _openCreateServiceForm();
  }

  void _openCreateServiceForm() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => const CreateServiceStep1(),
      ),
    );
  }

  // ===================================================================
  // BUILD
  // ===================================================================

  @override
  Widget build(BuildContext context) {
    if (loadingProfile) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),

              // =========================================================
              // BACK
              // =========================================================

              GestureDetector(
                onTap: validating ? null : () => Navigator.pop(context),
                child: const CircleAvatar(
                  backgroundColor: Color(0xff1EA7D7),
                  child: Icon(
                    Icons.arrow_back,
                    color: Colors.white,
                  ),
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                "Validate Customer",
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                agentStateName != null
                    ? "Enter the customer's ABSSIN to continue in $agentStateName."
                    : "Enter the customer's ABSSIN to continue.",
                style: TextStyle(
                  fontSize: 14,
                  color: colors.onSurface.withValues(
                    alpha: 0.65,
                  ),
                ),
              ),

              const SizedBox(height: 30),

              // =========================================================
              // ABSSIN INPUT
              // =========================================================

              TextField(
                controller: abssinController,
                keyboardType: TextInputType.number,
                enabled: !validating && validatedCustomer == null,
                decoration: InputDecoration(
                  labelText: "ABSSIN Number",
                  hintText: "Enter customer ABSSIN",
                  prefixIcon: const Icon(
                    Icons.badge_outlined,
                  ),
                  filled: true,
                  fillColor: colors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(
                      color: colors.outline.withValues(
                        alpha: 0.08,
                      ),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                      color: Color(0xff1EA7D7),
                      width: 1.5,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 16),

              // =========================================================
              // ERROR
              // =========================================================

              if (errorMessage != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(
                      alpha: 0.08,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.red.withValues(
                        alpha: 0.30,
                      ),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          errorMessage!,
                          style: const TextStyle(
                            color: Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // =========================================================
              // CREATE ABSSIN
              // =========================================================

              // ===============================================================
// CREATE ABSSIN
// ===============================================================

              if (validatedCustomer == null) ...[
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.outline.withValues(alpha: 0.10),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Customer doesn't have an ABSSIN?",
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        "You can create a new ABSSIN for this customer.",
                        style: TextStyle(
                          fontSize: 13,
                          color: colors.onSurface.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: OutlinedButton(
                          onPressed: validating ? null : _openCreateAbssin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xff1EA7D7),
                            side: const BorderSide(
                              color: Color(0xff1EA7D7),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(25),
                            ),
                          ),
                          child: const Text(
                            "Create ABSSIN",
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // =========================================================
              // VALIDATED CUSTOMER
              // =========================================================

              if (validatedCustomer != null) ...[
                const SizedBox(height: 16),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(
                      alpha: 0.08,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.green.withValues(
                        alpha: 0.30,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.check_circle,
                            color: Colors.green,
                          ),
                          SizedBox(width: 8),
                          Text(
                            "Customer Validated",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _customerRow(
                        "ABSSIN",
                        validatedCustomer!["customerId"]?.toString() ?? "-",
                      ),
                      _customerRow(
                        "Name",
                        validatedCustomer!["name"]?.toString() ?? "-",
                      ),
                      _customerRow(
                        "Phone",
                        validatedCustomer!["phone"]?.toString() ?? "-",
                      ),
                      _customerRow(
                        "Email",
                        validatedCustomer!["email"]?.toString() ?? "-",
                      ),
                    ],
                  ),
                ),
              ],

              const Spacer(),

              // =========================================================
              // VALIDATE BUTTON
              // =========================================================

              if (validatedCustomer == null)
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
                    onPressed: validating ? null : _validate,
                    child: validating
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Text(
                            "Validate Customer",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),

              // =========================================================
              // CONTINUE
              // =========================================================

              if (validatedCustomer != null)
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
                    onPressed: _goToCreateService,
                    child: const Text(
                      "Continue",
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  // ===================================================================
  // CUSTOMER ROW
  // ===================================================================

  Widget _customerRow(
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 75,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// =====================================================================
/// CREATE ABSSIN SCREEN
/// =====================================================================

class CreateAbssinScreen extends StatefulWidget {
  final String? stateName;
  final int? stateId;

  const CreateAbssinScreen({
    super.key,
    this.stateName,
    this.stateId,
  });

  @override
  State<CreateAbssinScreen> createState() => _CreateAbssinScreenState();
}

class _CreateAbssinScreenState extends State<CreateAbssinScreen> {
  String taxpayerType = "individual";

  bool submitting = false;

  final _formKey = GlobalKey<FormState>();

  // Individual
  final titleController = TextEditingController();

  final firstNameController = TextEditingController();

  final middleNameController = TextEditingController();

  final surnameController = TextEditingController();

  final birthDateController = TextEditingController();

  final emailController = TextEditingController();

  final occupationController = TextEditingController();

  final ninController = TextEditingController();

  final nationalityController = TextEditingController(
    text: "Nigeria",
  );

  final stateOriginController = TextEditingController();

  final stateResidenceController = TextEditingController();

  final maritalStatusController = TextEditingController();

  final houseNoController = TextEditingController();

  final streetController = TextEditingController();

  final cityController = TextEditingController();

  final lgaOriginController = TextEditingController();

  final lgaResidenceController = TextEditingController();

  final phoneController = TextEditingController();

  final photoController = TextEditingController();

  // Non individual
  final companyNameController = TextEditingController();

  final companyTinController = TextEditingController();

  final rcNoController = TextEditingController();

  final categoryController = TextEditingController();

  final companyEmailController = TextEditingController();

  final companyCityController = TextEditingController();

  final organisationTypeController = TextEditingController();

  final sectorController = TextEditingController();

  final companyPhoneController = TextEditingController();

  final companyHouseNoController = TextEditingController();

  final companyStreetController = TextEditingController();

  final companyLgaController = TextEditingController();

  final companyStateController = TextEditingController();

  final taxOfficeController = TextEditingController();

  final cdnCategoryIdController = TextEditingController();

  @override
  void dispose() {
    final controllers = [
      titleController,
      firstNameController,
      middleNameController,
      surnameController,
      birthDateController,
      emailController,
      occupationController,
      ninController,
      nationalityController,
      stateOriginController,
      stateResidenceController,
      maritalStatusController,
      houseNoController,
      streetController,
      cityController,
      lgaOriginController,
      lgaResidenceController,
      phoneController,
      photoController,
      companyNameController,
      companyTinController,
      rcNoController,
      categoryController,
      companyEmailController,
      companyCityController,
      organisationTypeController,
      sectorController,
      companyPhoneController,
      companyHouseNoController,
      companyStreetController,
      companyLgaController,
      companyStateController,
      taxOfficeController,
      cdnCategoryIdController,
    ];

    for (final controller in controllers) {
      controller.dispose();
    }

    super.dispose();
  }

  // ===================================================================
  // SUBMIT
  // ===================================================================

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      submitting = true;
    });

    try {
      Map<String, dynamic> result;

      if (taxpayerType == "individual") {
        result = await ApiService.createIndividualTaxpayer(
          indvTitle: titleController.text.trim(),
          firstName: firstNameController.text.trim(),
          middleName: middleNameController.text.trim(),
          surname: surnameController.text.trim(),
          birthDate: birthDateController.text.trim(),
          email: emailController.text.trim(),
          gender: _gender!,
          occupation: occupationController.text.trim(),
          nin: ninController.text.trim(),
          nationality: nationalityController.text.trim(),
          stateOfOrigin: stateOriginController.text.trim(),
          stateOfResidence: stateResidenceController.text.trim(),
          maritalStatus: maritalStatusController.text.trim(),
          houseNo: houseNoController.text.trim(),
          street: streetController.text.trim(),
          city: cityController.text.trim(),
          lgaOfOrigin: lgaOriginController.text.trim(),
          lgaOfResidence: lgaResidenceController.text.trim(),
          phoneNumber: phoneController.text.trim(),
          photo: photoController.text.trim(),
        );
      } else {
        result = await ApiService.createNonIndividualTaxpayer(
          companyName: companyNameController.text.trim(),
          companyTin: companyTinController.text.trim(),
          rcNo: rcNoController.text.trim(),
          category: categoryController.text.trim(),
          email: companyEmailController.text.trim(),
          city: companyCityController.text.trim(),
          typeOfOrganisation: organisationTypeController.text.trim(),
          sector: sectorController.text.trim(),
          phoneNo: companyPhoneController.text.trim(),
          houseNo: companyHouseNoController.text.trim(),
          street: companyStreetController.text.trim(),
          lga: companyLgaController.text.trim(),
          state: companyStateController.text.trim(),
          taxOffice: taxOfficeController.text.trim(),
          cdnCategoryId: int.parse(
            cdnCategoryIdController.text.trim(),
          ),
        );
      }

      if (!mounted) return;

      setState(() {
        submitting = false;
      });

      final abssin = result["ABSSIN"]?.toString();

      if (abssin == null || abssin.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "ABSSIN was not returned by the server.",
            ),
          ),
        );

        return;
      }

      // Backend already stores the full record.
      // Return the generated customer to validation screen.

      await _showAbssinSuccess(
        abssin,
        result,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        submitting = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst(
                  "Exception: ",
                  "",
                ),
          ),
        ),
      );
    }
  }

  String? _gender;

  Future<void> _showAbssinSuccess(
    String abssin,
    Map<String, dynamic> result,
  ) async {
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) {
        return AlertDialog(
          title: const Text(
            "ABSSIN Created Successfully",
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.check_circle,
                color: Colors.green,
                size: 60,
              ),
              const SizedBox(height: 16),
              const Text(
                "The customer's ABSSIN is:",
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                abssin,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text("Continue"),
            ),
          ],
        );
      },
    );

    if (!mounted) return;

    Navigator.pop(
      context,
      {
        "customer": {
          "customerId": abssin,
          "name": taxpayerType == "individual"
              ? "${firstNameController.text.trim()} ${surnameController.text.trim()}"
              : companyNameController.text.trim(),
          "phone": taxpayerType == "individual"
              ? phoneController.text.trim()
              : companyPhoneController.text.trim(),
          "email": taxpayerType == "individual"
              ? emailController.text.trim()
              : companyEmailController.text.trim(),
          "ABSSIN": abssin,
          "taxpayer_type": taxpayerType,
        },
        "api_response": result,
      },
    );
  }

  // ===================================================================
  // BUILD
  // ===================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Create ABSSIN"),
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Taxpayer Type",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _typeCard(
                            "individual",
                            "Individual",
                            Icons.person_outline,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _typeCard(
                            "non_individual",
                            "Company",
                            Icons.business_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    if (taxpayerType == "individual")
                      _individualForm()
                    else
                      _nonIndividualForm(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                24,
                10,
                24,
                20,
              ),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: submitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(
                      0xff1EA7D7,
                    ),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        28,
                      ),
                    ),
                  ),
                  child: submitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          "Create ABSSIN",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================================
  // TYPE CARD
  // ===================================================================

  Widget _typeCard(
    String value,
    String title,
    IconData icon,
  ) {
    final selected = taxpayerType == value;

    return GestureDetector(
      onTap: submitting
          ? null
          : () {
              setState(() {
                taxpayerType = value;
              });
            },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xff1EA7D7).withValues(alpha: 0.10)
              : Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? const Color(
                    0xff1EA7D7,
                  )
                : Theme.of(context).colorScheme.outline.withValues(
                      alpha: 0.15,
                    ),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected
                  ? const Color(
                      0xff1EA7D7,
                    )
                  : null,
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: selected
                    ? const Color(
                        0xff1EA7D7,
                      )
                    : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================================
  // INDIVIDUAL FORM
  // ===================================================================

  Widget _individualForm() {
    return Column(
      children: [
        _field(
          "Title",
          titleController,
          hint: "Mr.",
        ),
        _field(
          "First Name",
          firstNameController,
        ),
        _field(
          "Middle Name",
          middleNameController,
        ),
        _field(
          "Surname",
          surnameController,
        ),
        _field(
          "Date of Birth",
          birthDateController,
          hint: "YYYY-MM-DD",
        ),
        _field(
          "Email",
          emailController,
          keyboard: TextInputType.emailAddress,
        ),
        DropdownButtonFormField<String>(
          initialValue: _gender,
          decoration: _decoration("Gender"),
          items: const [
            DropdownMenuItem(
              value: "Male",
              child: Text("Male"),
            ),
            DropdownMenuItem(
              value: "Female",
              child: Text("Female"),
            ),
          ],
          onChanged: submitting
              ? null
              : (value) {
                  setState(() {
                    _gender = value;
                  });
                },
          validator: (value) {
            if (value == null || value.isEmpty) {
              return "Required";
            }

            return null;
          },
        ),
        const SizedBox(height: 14),
        _field(
          "Occupation",
          occupationController,
        ),
        _field(
          "NIN",
          ninController,
          required: false,
          keyboard: TextInputType.number,
        ),
        _field(
          "Nationality",
          nationalityController,
        ),
        _field(
          "State of Origin",
          stateOriginController,
        ),
        _field(
          "State of Residence",
          stateResidenceController,
        ),
        _field(
          "Marital Status",
          maritalStatusController,
        ),
        _field(
          "House No",
          houseNoController,
        ),
        _field(
          "Street",
          streetController,
        ),
        _field(
          "City",
          cityController,
        ),
        _field(
          "LGA of Origin",
          lgaOriginController,
        ),
        _field(
          "LGA of Residence",
          lgaResidenceController,
        ),
        _field(
          "Phone Number",
          phoneController,
          keyboard: TextInputType.phone,
        ),
        _field(
          "Photo URL",
          photoController,
          hint: "https://example.com/photo.jpg",
        ),
      ],
    );
  }

  // ===================================================================
  // NON INDIVIDUAL FORM
  // ===================================================================

  Widget _nonIndividualForm() {
    return Column(
      children: [
        _field(
          "Company / Organization Name",
          companyNameController,
        ),
        _field(
          "Company TIN",
          companyTinController,
          required: false,
        ),
        _field(
          "RC Number",
          rcNoController,
        ),
        _field(
          "Business Category",
          categoryController,
        ),
        _field(
          "Company Email",
          companyEmailController,
          keyboard: TextInputType.emailAddress,
        ),
        _field(
          "City",
          companyCityController,
        ),
        _field(
          "Type of Organisation",
          organisationTypeController,
        ),
        _field(
          "Sector",
          sectorController,
        ),
        _field(
          "Phone Number",
          companyPhoneController,
          keyboard: TextInputType.phone,
        ),
        _field(
          "House No",
          companyHouseNoController,
        ),
        _field(
          "Street",
          companyStreetController,
        ),
        _field(
          "LGA",
          companyLgaController,
        ),
        _field(
          "State",
          companyStateController,
        ),
        _field(
          "Tax Office",
          taxOfficeController,
        ),
        _field(
          "CDN Category ID",
          cdnCategoryIdController,
          keyboard: TextInputType.number,
        ),
      ],
    );
  }

  // ===================================================================
  // FIELD
  // ===================================================================

  Widget _field(
    String label,
    TextEditingController controller, {
    String? hint,
    bool required = true,
    TextInputType keyboard = TextInputType.text,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboard,
        decoration: _decoration(label).copyWith(
          hintText: hint,
        ),
        validator: required
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return "$label is required";
                }

                return null;
              }
            : null,
      ),
    );
  }

  InputDecoration _decoration(
    String label,
  ) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: Theme.of(context).colorScheme.outline.withValues(
                alpha: 0.10,
              ),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Color(0xff1EA7D7),
          width: 1.5,
        ),
      ),
    );
  }
}
