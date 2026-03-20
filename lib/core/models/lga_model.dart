class LgaModel {
  final int id;
  final String name;

  LgaModel({required this.id, required this.name});

  factory LgaModel.fromJson(Map<String, dynamic> json) {
    return LgaModel(
      id: int.parse(json['id'].toString()),
      name: json['name'],
    );
  }
}