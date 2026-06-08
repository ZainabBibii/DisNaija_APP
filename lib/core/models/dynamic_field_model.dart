class DynamicFieldModel {
  /// =====================================================
  /// BASIC FIELD INFO
  /// =====================================================

  final int id;

  final String fieldLabel;

  final String fieldKey;

  final String fieldType;

  /// =====================================================
  /// VALIDATION
  /// =====================================================

  final bool isRequired;

  final int? minLength;

  final int? maxLength;

  final double? minValue;

  final double? maxValue;

  /// =====================================================
  /// UI / DISPLAY
  /// =====================================================

  final String? placeholder;

  final String? hint;

  final String? helpText;

  final String? defaultValue;

  final String? prefixIcon;

  final String? suffixText;

  /// =====================================================
  /// OPTIONS
  /// =====================================================

  final List<dynamic> options;

  /// =====================================================
  /// FIELD STATE
  /// =====================================================

  final bool isActive;

  final bool isReadonly;

  final bool isHidden;

  /// =====================================================
  /// OFFLINE SUPPORT
  /// =====================================================

  final bool availableOffline;

  /// =====================================================
  /// ORDERING
  /// =====================================================

  final int sortOrder;

  /// =====================================================
  /// CONSTRUCTOR
  /// =====================================================

  const DynamicFieldModel({
    required this.id,
    required this.fieldLabel,
    required this.fieldKey,
    required this.fieldType,
    required this.isRequired,
    required this.options,
    this.placeholder,
    this.hint,
    this.helpText,
    this.defaultValue,
    this.prefixIcon,
    this.suffixText,
    this.minLength,
    this.maxLength,
    this.minValue,
    this.maxValue,
    this.isActive = true,
    this.isReadonly = false,
    this.isHidden = false,
    this.availableOffline = true,
    this.sortOrder = 0,
  });

  /// =====================================================
  /// FROM JSON
  /// =====================================================

  factory DynamicFieldModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return DynamicFieldModel(
      /// BASIC
      id: _parseInt(
        json["id"],
      ),

      fieldLabel:
          json["field_label"]
                  ?.toString() ??
              "",

      fieldKey:
          json["field_key"]
                  ?.toString() ??
              "",

      fieldType:
          json["field_type"]
                  ?.toString() ??
              "text",

      /// VALIDATION
      isRequired: _parseBool(
        json["is_required"],
      ),

      minLength: _parseNullableInt(
        json["min_length"],
      ),

      maxLength: _parseNullableInt(
        json["max_length"],
      ),

      minValue: _parseNullableDouble(
        json["min_value"],
      ),

      maxValue: _parseNullableDouble(
        json["max_value"],
      ),

      /// UI
      placeholder:
          json["placeholder"]
              ?.toString(),

      hint:
          json["hint"]
              ?.toString(),

      helpText:
          json["help_text"]
              ?.toString(),

      defaultValue:
          json["default_value"]
              ?.toString(),

      prefixIcon:
          json["prefix_icon"]
              ?.toString(),

      suffixText:
          json["suffix_text"]
              ?.toString(),

      /// OPTIONS
      options: _parseOptions(
        json["options"],
      ),

      /// STATE
      isActive: _parseBool(
        json["is_active"] ?? true,
      ),

      isReadonly: _parseBool(
        json["is_readonly"] ?? false,
      ),

      isHidden: _parseBool(
        json["is_hidden"] ?? false,
      ),

      /// OFFLINE
      availableOffline:
          _parseBool(
        json["available_offline"] ??
            true,
      ),

      /// ORDER
      sortOrder: _parseInt(
        json["sort_order"],
      ),
    );
  }

  /// =====================================================
  /// TO JSON
  /// =====================================================

  Map<String, dynamic> toJson() {
    return {
      /// BASIC
      "id": id,

      "field_label": fieldLabel,

      "field_key": fieldKey,

      "field_type": fieldType,

      /// VALIDATION
      "is_required": isRequired,

      "min_length": minLength,

      "max_length": maxLength,

      "min_value": minValue,

      "max_value": maxValue,

      /// UI
      "placeholder": placeholder,

      "hint": hint,

      "help_text": helpText,

      "default_value": defaultValue,

      "prefix_icon": prefixIcon,

      "suffix_text": suffixText,

      /// OPTIONS
      "options": options,

      /// STATE
      "is_active": isActive,

      "is_readonly": isReadonly,

      "is_hidden": isHidden,

      /// OFFLINE
      "available_offline":
          availableOffline,

      /// ORDER
      "sort_order": sortOrder,
    };
  }

  /// =====================================================
  /// COPY WITH
  /// =====================================================

  DynamicFieldModel copyWith({
    int? id,
    String? fieldLabel,
    String? fieldKey,
    String? fieldType,
    bool? isRequired,
    int? minLength,
    int? maxLength,
    double? minValue,
    double? maxValue,
    String? placeholder,
    String? hint,
    String? helpText,
    String? defaultValue,
    String? prefixIcon,
    String? suffixText,
    List<dynamic>? options,
    bool? isActive,
    bool? isReadonly,
    bool? isHidden,
    bool? availableOffline,
    int? sortOrder,
  }) {
    return DynamicFieldModel(
      id: id ?? this.id,

      fieldLabel:
          fieldLabel ??
              this.fieldLabel,

      fieldKey:
          fieldKey ??
              this.fieldKey,

      fieldType:
          fieldType ??
              this.fieldType,

      isRequired:
          isRequired ??
              this.isRequired,

      minLength:
          minLength ??
              this.minLength,

      maxLength:
          maxLength ??
              this.maxLength,

      minValue:
          minValue ??
              this.minValue,

      maxValue:
          maxValue ??
              this.maxValue,

      placeholder:
          placeholder ??
              this.placeholder,

      hint: hint ?? this.hint,

      helpText:
          helpText ??
              this.helpText,

      defaultValue:
          defaultValue ??
              this.defaultValue,

      prefixIcon:
          prefixIcon ??
              this.prefixIcon,

      suffixText:
          suffixText ??
              this.suffixText,

      options:
          options ?? this.options,

      isActive:
          isActive ??
              this.isActive,

      isReadonly:
          isReadonly ??
              this.isReadonly,

      isHidden:
          isHidden ??
              this.isHidden,

      availableOffline:
          availableOffline ??
              this.availableOffline,

      sortOrder:
          sortOrder ??
              this.sortOrder,
    );
  }

  /// =====================================================
  /// FIELD TYPE HELPERS
  /// =====================================================

  bool get isTextField {
    return fieldType == "text";
  }

  bool get isNumberField {
    return fieldType == "number";
  }

  bool get isTextareaField {
    return fieldType == "textarea";
  }

  bool get isDropdownField {
    return fieldType == "dropdown";
  }

  bool get isYesNoField {
    return fieldType == "yes_no";
  }

  bool get isCheckboxField {
    return fieldType == "checkbox";
  }

  bool get isRadioField {
    return fieldType == "radio";
  }

  bool get isDateField {
    return fieldType == "date";
  }

  bool get isImageField {
    return fieldType == "image";
  }

  bool get isEmailField {
    return fieldType == "email";
  }

  bool get isPhoneField {
    return fieldType == "phone";
  }

  bool get isPasswordField {
    return fieldType == "password";
  }

  bool get hasOptions {
    return options.isNotEmpty;
  }

  /// =====================================================
  /// VALIDATION HELPERS
  /// =====================================================

  bool validate(dynamic value) {
    /// REQUIRED CHECK
    if (isRequired) {
      if (value == null ||
          value.toString().trim().isEmpty) {
        return false;
      }
    }

    /// TEXT LENGTH CHECK
    if (value != null &&
        value.toString().isNotEmpty) {
      final text =
          value.toString();

      if (minLength != null &&
          text.length < minLength!) {
        return false;
      }

      if (maxLength != null &&
          text.length > maxLength!) {
        return false;
      }
    }

    /// NUMBER CHECK
    if (isNumberField &&
        value != null &&
        value.toString().isNotEmpty) {
      final number =
          double.tryParse(
        value.toString(),
      );

      if (number == null) {
        return false;
      }

      if (minValue != null &&
          number < minValue!) {
        return false;
      }

      if (maxValue != null &&
          number > maxValue!) {
        return false;
      }
    }

    return true;
  }

  /// =====================================================
  /// VALIDATION ERROR MESSAGE
  /// =====================================================

  String getValidationMessage(
    dynamic value,
  ) {
    if (isRequired &&
        (value == null ||
            value
                .toString()
                .trim()
                .isEmpty)) {
      return "$fieldLabel is required";
    }

    if (minLength != null &&
        value.toString().length <
            minLength!) {
      return "$fieldLabel minimum $minLength characters required";
    }

    if (maxLength != null &&
        value.toString().length >
            maxLength!) {
      return "$fieldLabel maximum $maxLength characters allowed";
    }

    return "";
  }

  /// =====================================================
  /// HELPERS
  /// =====================================================

  static int _parseInt(
    dynamic value,
  ) {
    return int.tryParse(
          value.toString(),
        ) ??
        0;
  }

  static int? _parseNullableInt(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    return int.tryParse(
      value.toString(),
    );
  }

  static double? _parseNullableDouble(
    dynamic value,
  ) {
    if (value == null) {
      return null;
    }

    return double.tryParse(
      value.toString(),
    );
  }

  static bool _parseBool(
    dynamic value,
  ) {
    final val =
        value.toString().toLowerCase();

    return val == "1" ||
        val == "true" ||
        val == "yes";
  }

  static List<dynamic> _parseOptions(
    dynamic value,
  ) {
    if (value == null) {
      return [];
    }

    if (value is List) {
      return List<dynamic>.from(
        value,
      );
    }

    return [];
  }

  /// =====================================================
  /// DEBUG
  /// =====================================================

  @override
  String toString() {
    return '''
DynamicFieldModel(
  id: $id,
  fieldLabel: $fieldLabel,
  fieldKey: $fieldKey,
  fieldType: $fieldType,
  isRequired: $isRequired,
  placeholder: $placeholder,
  options: $options,
  isActive: $isActive,
  availableOffline: $availableOffline
)
''';
  }

  /// =====================================================
  /// EQUALITY
  /// =====================================================

  @override
  bool operator ==(
    Object other,
  ) {
    if (identical(this, other)) {
      return true;
    }

    return other is DynamicFieldModel &&
        other.id == id &&
        other.fieldKey ==
            fieldKey;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        fieldKey.hashCode;
  }
}