import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/models/dynamic_field_model.dart';

import '../../../core/services/api_service.dart';
import '../../../core/services/connectivity_service.dart';

import '../../../core/widgets/offline_banner.dart';

import 'create_service_step3.dart';

class CreateServiceStep2 extends StatefulWidget {
  final Map<String, dynamic> step1Data;

  const CreateServiceStep2({
    super.key,
    required this.step1Data,
  });

  @override
  State<CreateServiceStep2> createState() =>
      _CreateServiceStep2State();
}

class _CreateServiceStep2State
    extends State<CreateServiceStep2> {
  /// =====================================================
  /// UI STATES
  /// =====================================================

  bool loading = true;

  bool isOffline = false;

  bool submitting = false;

  /// =====================================================
  /// DATA
  /// =====================================================

  List<DynamicFieldModel> fields = [];

  Map<String, dynamic>? restoredStep1Data;

  /// =====================================================
  /// CONTROLLERS
  /// =====================================================

  final Map<String, TextEditingController>
      controllers = {};

  /// =====================================================
  /// VALUES
  /// =====================================================

  final Map<String, dynamic>
      selectedValues = {};

  /// =====================================================
  /// STREAMS
  /// =====================================================

  StreamSubscription<bool>?
      _connectivitySubscription;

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

    for (final controller
        in controllers.values) {
      controller.dispose();
    }

    super.dispose();
  }

  /// =====================================================
  /// INITIALIZE
  /// =====================================================

  Future<void> _initialize() async {
    try {
      /// ============================================
      /// STEP1 DATA FROM NAVIGATION
      /// ============================================

      restoredStep1Data =
          widget.step1Data;

      /// ============================================
      /// RESTORE FROM LOCAL CACHE
      /// ============================================

      if (restoredStep1Data == null ||
          restoredStep1Data!.isEmpty ||
          restoredStep1Data![
                  "category_id"] ==
              null) {
        final draft =
            await ApiService
                .getDraftLocally();

        if (draft != null &&
            draft["step1Data"] != null) {
          restoredStep1Data =
              Map<String, dynamic>.from(
            draft["step1Data"],
          );

        }
      }

      await loadDynamicFields();
    } catch (e) {

      if (!mounted) return;

      setState(() {
        loading = false;
      });
    }
  }

  /// =====================================================
  /// CONNECTIVITY
  /// =====================================================

  void _listenConnectivity() {
    isOffline =
        !ConnectivityService.isOnline;

    _connectivitySubscription?.cancel();

    _connectivitySubscription =
        ConnectivityService
            .connectionStream
            .listen((connected) {
      if (!mounted) return;

      setState(() {
        isOffline = !connected;
      });
    });
  }

  /// =====================================================
  /// LOAD DYNAMIC FIELDS
  /// =====================================================

  Future<void> loadDynamicFields() async {
    try {
      final categoryId =
          restoredStep1Data?[
              "category_id"];

      /// ============================================
      /// CATEGORY NULL
      /// ============================================

      if (categoryId == null) {

        if (!mounted) return;

        setState(() {
          loading = false;
        });

        showMessage(
          "Category not found offline",
        );

        return;
      }


      final response =
          await ApiService
              .fetchDynamicFields(
        categoryId,
      );


      final List<DynamicFieldModel>
          loadedFields = response
              .map<DynamicFieldModel>(
                (item) =>
                    DynamicFieldModel
                        .fromJson(
                  Map<String, dynamic>.from(
                    item,
                  ),
                ),
              )
              .toList();

      /// ============================================
      /// CREATE CONTROLLERS
      /// ============================================

      for (final field
          in loadedFields) {
        final type = field
            .fieldType
            .toLowerCase();

        if (type == "text" ||
            type == "number" ||
            type == "textarea") {
          controllers[field.fieldKey] =
              TextEditingController();
        }
      }

      if (!mounted) return;

      setState(() {
        fields = loadedFields;

        loading = false;
      });
    } catch (e) {

      if (!mounted) return;

      setState(() {
        loading = false;
      });

      showMessage(
        "Failed to load dynamic fields",
      );
    }
  }

  /// =====================================================
  /// MESSAGE
  /// =====================================================

  void showMessage(
    String message,
  ) {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      SnackBar(
        behavior:
            SnackBarBehavior.floating,
        content: Text(
          message,
        ),
      ),
    );
  }

  /// =====================================================
  /// CONTINUE
  /// =====================================================

  Future<void> continueStep() async {
    if (submitting) return;

    setState(() {
      submitting = true;
    });

    try {
      final Map<String, dynamic>
          formData = {};

      for (final field in fields) {
        dynamic value;

        final type = field
            .fieldType
            .toLowerCase();

        /// TEXT FIELDS

        if (type == "text" ||
            type == "number" ||
            type == "textarea") {
          value = controllers[
                  field.fieldKey]
              ?.text
              .trim();
        } else {
          value = selectedValues[
              field.fieldKey];
        }

        /// REQUIRED VALIDATION

        if (field.isRequired) {
          if (value == null ||
              value
                  .toString()
                  .trim()
                  .isEmpty) {
            showMessage(
              "${field.fieldLabel} is required",
            );

            setState(() {
              submitting = false;
            });

            return;
          }
        }

        formData[field.fieldKey] =
            value;
      }

      /// ============================================
      /// SAVE STEP2 DRAFT
      /// ============================================

      await ApiService
          .saveDraftLocally(
        {
          "step": 3,
          "step1Data":
              restoredStep1Data,
          "step2Data": formData,
        },
      );

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              CreateServiceStep3(
            step1Data:
                restoredStep1Data ??
                    {},
            step2Data: formData,
          ),
        ),
      );
    } catch (e) {

      showMessage(
        "Something went wrong",
      );
    } finally {
      if (mounted) {
        setState(() {
          submitting = false;
        });
      }
    }
  }

  /// =====================================================
  /// BUILD
  /// =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor:
          Theme.of(context)
              .scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            /// OFFLINE BANNER

            OfflineBanner(
              isOffline: isOffline,
            ),

            /// MAIN CONTENT

            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(
                  horizontal: 24,
                ),
                child: Column(
                  children: [
                    const SizedBox(
                      height: 20,
                    ),

                    /// BACK BUTTON

                    Align(
                      alignment:
                          Alignment.centerLeft,
                      child: GestureDetector(
                        onTap: () {
                          Navigator.pop(
                            context,
                          );
                        },
                        child:
                            const CircleAvatar(
                          backgroundColor:
                              Color(
                            0xff1EA7D7,
                          ),
                          child: Icon(
                            Icons.arrow_back,
                            color:
                                Colors.white,
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(
                      height: 24,
                    ),

                    /// TITLE

                    const Text(
                      "Additional Information",
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight:
                            FontWeight.bold,
                      ),
                    ),

                    const SizedBox(
                      height: 10,
                    ),

                    /// DESCRIPTION

                    Text(
                      isOffline
                          ? "Offline mode enabled. Your progress will sync automatically."
                          : "Provide extra details to improve your service listing.",
                      textAlign:
                          TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: Theme.of(
                                context)
                            .colorScheme
                            .onSurface
                            .withValues(
                              alpha: 0.65,
                            ),
                      ),
                    ),

                    const SizedBox(
                      height: 30,
                    ),

                    /// CONTENT

                    Expanded(
                      child: loading
                          ? const Center(
                              child:
                                  CircularProgressIndicator(),
                            )
                          : fields.isEmpty
                              ? _emptyState()
                              : SingleChildScrollView(
                                  physics:
                                      const BouncingScrollPhysics(),
                                  child:
                                      Column(
                                    children:
                                        fields
                                            .map(
                                              (
                                                field,
                                              ) =>
                                                  buildDynamicField(
                                                field,
                                              ),
                                            )
                                            .toList(),
                                  ),
                                ),
                    ),

                    const SizedBox(
                      height: 20,
                    ),

                    /// BUTTON

                    SizedBox(
                      width:
                          double.infinity,
                      height: 58,
                      child:
                          ElevatedButton(
                        style:
                            ElevatedButton.styleFrom(
                          backgroundColor:
                              const Color(
                            0xff1EA7D7,
                          ),
                          foregroundColor:
                              Colors.white,
                          elevation: 0,
                          shape:
                              RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(
                              30,
                            ),
                          ),
                        ),
                        onPressed:
                            submitting
                                ? null
                                : continueStep,
                        child: submitting
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child:
                                    CircularProgressIndicator(
                                  strokeWidth:
                                      2.5,
                                  color:
                                      Colors.white,
                                ),
                              )
                            : Row(
                                mainAxisAlignment:
                                    MainAxisAlignment
                                        .center,
                                children: const [
                                  Text(
                                    "Save & Continue",
                                    style:
                                        TextStyle(
                                      fontSize:
                                          16,
                                      fontWeight:
                                          FontWeight
                                              .w600,
                                    ),
                                  ),
                                  SizedBox(
                                    width: 8,
                                  ),
                                  Icon(
                                    Icons
                                        .arrow_forward,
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
  /// EMPTY STATE
  /// =====================================================

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding:
            const EdgeInsets.symmetric(
          horizontal: 20,
        ),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            Icon(
              Icons.dynamic_form,
              size: 72,
              color: Theme.of(context)
                  .colorScheme
                  .primary
                  .withValues(
                    alpha: 0.45,
                  ),
            ),

            const SizedBox(
              height: 20,
            ),

            const Text(
              "No additional information is needed for this category.",
              style: TextStyle(
                fontSize: 22,
                fontWeight:
                    FontWeight.bold,
              ),
            ),

            const SizedBox(
              height: 10,
            ),

            Text(
              "This category currently has no extra questions configured.",
              textAlign:
                  TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Theme.of(
                        context)
                    .colorScheme
                    .onSurface
                    .withValues(
                      alpha: 0.6,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// =====================================================
  /// BUILD FIELD
  /// =====================================================

  Widget buildDynamicField(
    DynamicFieldModel field,
  ) {
    switch (
        field.fieldType.toLowerCase()) {
      case "text":
      case "number":
        return _textField(field);

      case "textarea":
        return _textareaField(field);

      case "dropdown":
        return _dropdownField(field);

      case "yes_no":
        return _yesNoField(field);

      default:
        return const SizedBox();
    }
  }

  /// =====================================================
  /// TEXT FIELD
  /// =====================================================

  Widget _textField(
    DynamicFieldModel field,
  ) {
    final isNumber =
        field.fieldType == "number";

    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _fieldTitle(field),

          const SizedBox(
            height: 8,
          ),

          TextField(
            controller:
                controllers[
                    field.fieldKey],
            keyboardType: isNumber
                ? TextInputType.number
                : TextInputType.text,
            inputFormatters: isNumber
                ? [
                    FilteringTextInputFormatter
                        .digitsOnly,
                  ]
                : null,
            decoration:
                _inputDecoration(
              hint:
                  field.placeholder ??
                      "Type here",
              icon: isNumber
                  ? Icons.numbers
                  : Icons.text_fields,
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// TEXTAREA FIELD
  /// =====================================================

  Widget _textareaField(
    DynamicFieldModel field,
  ) {
    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _fieldTitle(field),

          const SizedBox(
            height: 8,
          ),

          TextField(
            controller:
                controllers[
                    field.fieldKey],
            maxLines: 5,
            decoration:
                _inputDecoration(
              hint:
                  field.placeholder ??
                      "Type here",
              icon: Icons.notes,
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// DROPDOWN FIELD
  /// =====================================================

  Widget _dropdownField(
    DynamicFieldModel field,
  ) {
    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _fieldTitle(field),

          const SizedBox(
            height: 8,
          ),

          DropdownButtonFormField(
            initialValue: selectedValues[
                field.fieldKey],
            items: field.options
                .map<
                    DropdownMenuItem>(
              (option) {
                return DropdownMenuItem(
                  value: option[
                      "option_value"],
                  child: Text(
                    option[
                        "option_label"],
                  ),
                );
              },
            ).toList(),
            onChanged: (value) {
              setState(() {
                selectedValues[
                        field.fieldKey] =
                    value;
              });
            },
            decoration:
                _inputDecoration(
              hint:
                  "Select option",
              icon: Icons
                  .arrow_drop_down_circle,
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// YES / NO FIELD
  /// =====================================================

  Widget _yesNoField(
    DynamicFieldModel field,
  ) {
    return Padding(
      padding:
          const EdgeInsets.only(
        bottom: 18,
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          _fieldTitle(field),

          const SizedBox(
            height: 8,
          ),

          DropdownButtonFormField(
            initialValue: selectedValues[
                field.fieldKey],
            items: ["Yes", "No"]
                .map(
                  (item) =>
                      DropdownMenuItem(
                    value: item,
                    child: Text(
                      item,
                    ),
                  ),
                )
                .toList(),
            onChanged: (value) {
              setState(() {
                selectedValues[
                        field.fieldKey] =
                    value;
              });
            },
            decoration:
                _inputDecoration(
              hint:
                  "Choose option",
              icon:
                  Icons.help_outline,
            ),
          ),
        ],
      ),
    );
  }

  /// =====================================================
  /// FIELD TITLE
  /// =====================================================

  Widget _fieldTitle(
    DynamicFieldModel field,
  ) {
    return Row(
      children: [
        Expanded(
          child: Text(
            field.fieldLabel,
            style: const TextStyle(
              fontWeight:
                  FontWeight.w600,
              fontSize: 15,
            ),
          ),
        ),

        if (field.isRequired)
          Container(
            padding:
                const EdgeInsets.symmetric(
              horizontal: 8,
              vertical: 4,
            ),
            decoration:
                BoxDecoration(
              color:
                  Colors.red.shade50,
              borderRadius:
                  BorderRadius.circular(
                20,
              ),
            ),
            child: Text(
              "Required",
              style: TextStyle(
                color:
                    Colors.red.shade700,
                fontSize: 11,
                fontWeight:
                    FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  /// =====================================================
  /// INPUT DECORATION
  /// =====================================================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor:
          Theme.of(context)
              .colorScheme
              .surface,
      contentPadding:
          const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
      border:
          OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(
          14,
        ),
        borderSide:
            BorderSide.none,
      ),
      enabledBorder:
          OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(
          14,
        ),
        borderSide:
            BorderSide(
          color: Theme.of(
                  context)
              .colorScheme
              .outline
              .withValues(
                alpha: 0.08,
              ),
        ),
      ),
      focusedBorder:
          OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(
          14,
        ),
        borderSide:
            const BorderSide(
          color: Color(
            0xff1EA7D7,
          ),
          width: 1.5,
        ),
      ),
    );
  }
}