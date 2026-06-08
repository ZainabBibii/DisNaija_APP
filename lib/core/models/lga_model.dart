class LgaModel {
  final int id;

  final String name;

  const LgaModel({
    required this.id,
    required this.name,
  });

  factory LgaModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return LgaModel(
      id: int.tryParse(
            json["id"].toString(),
          ) ??
          0,

      name:
          json["name"]
                  ?.toString() ??
              "",
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "name": name,
    };
  }
}