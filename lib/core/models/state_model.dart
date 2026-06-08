class StateModel {
  final int id;

  final String name;

  const StateModel({
    required this.id,
    required this.name,
  });

  factory StateModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return StateModel(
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