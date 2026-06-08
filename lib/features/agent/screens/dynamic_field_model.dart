class DynamicFieldModel {
  final int id;
  final String fieldLabel;
  final String fieldKey;
  final String fieldType;
  final bool isRequired;
  final String? placeholder;
  final List<dynamic> options;

  DynamicFieldModel({
    required this.id,
    required this.fieldLabel,
    required this.fieldKey,
    required this.fieldType,
    required this.isRequired,
    this.placeholder,
    required this.options,
  });

  factory DynamicFieldModel.fromJson(Map<String, dynamic> json) {
    return DynamicFieldModel(
      id: int.parse(json["id"].toString()),
      fieldLabel: json["field_label"] ?? "",
      fieldKey: json["field_key"] ?? "",
      fieldType: json["field_type"] ?? "text",
      isRequired: json["is_required"].toString() == "1",
      placeholder: json["placeholder"],
      options: json["options"] ?? [],
    );
  }
}