import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/state_model.dart';
import '../models/lga_model.dart';
import '../services/auth_service.dart';

const baseUrl =
    "https://dis-naija.com/api/public";

const authBaseUrl =
    "https://dis-naija.com/api/auth/";

const agentBaseUrl =
    "https://dis-naija.com/api/agent/";

class ApiService {
  static Future<List<dynamic>> fetchServices({
    String? search,
    String? state,
    String? lga,
    String? rating,
    String? category,
  }) async {
    final uri = Uri.parse("$baseUrl/services.php").replace(
      queryParameters: {
        if (search != null && search.isNotEmpty) "search": search,
        if (state != null && state.isNotEmpty) "state": state,
        if (lga != null && lga.isNotEmpty) "lga": lga,
        if (rating != null && rating.isNotEmpty) "rating": rating,
        if (category != null && category.isNotEmpty) "category": category,
      },
    );

    final response = await http.get(uri);
    final data = json.decode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception(data["message"]);
    }
  }

  static Future<List<StateModel>> fetchStates() async {
    final response = await http.get(
      Uri.parse("$baseUrl/states.php"),
    );

    if (response.statusCode == 200) {
      final data = json.decode(response.body);

      if (data["status"] == true) {
        return (data["data"] as List)
            .map((e) => StateModel.fromJson(e))
            .toList();
      } else {
        throw Exception(data["message"]);
      }
    } else {
      throw Exception("Server error: ${response.statusCode}");
    }
  }

  static Future<List<LgaModel>> fetchLgas({int? stateId}) async {
    String url = "$baseUrl/lgas.php";

    if (stateId != null) {
      url += "?state_id=$stateId";
    }

    final response = await http.get(Uri.parse(url));
    final data = json.decode(response.body);

    return (data["data"] as List).map((e) => LgaModel.fromJson(e)).toList();
  }

  static Future<List<dynamic>> fetchNearby({
    required double lat,
    required double lng,
  }) async {
    final uri = Uri.parse("$baseUrl/services-nearby.php?lat=$lat&lng=$lng");

    final response = await http.get(uri);

    final data = json.decode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception(data["message"]);
    }
  }

  static Future<List<dynamic>> fetchRecommended() async {
    final uri = Uri.parse("$baseUrl/services-recommended.php");

    final response = await http.get(uri);

    final data = json.decode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception(data["message"]);
    }
  }

  static Future<Map<String, dynamic>> fetchServiceDetails(int id) async {
    final uri = Uri.parse("$baseUrl/service-details.php?id=$id");
    final response = await http.get(uri);
    final data = json.decode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception(data["message"]);
    }
  }

  static Future<Map<String, dynamic>> login(
      String email, String password) async {
    final response = await http.post(
      Uri.parse("$authBaseUrl/login.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "email": email,
        "password": password,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Login failed");
    }

    final responseData = data["data"];
    final user = responseData["user"];

    int role = int.parse(user["role"].toString());

    // 🚫 Block all except Agent(3) & User(5)
    if (role != 3 && role != 5) {
      throw Exception(
          "Access denied. Only Agents and Regular Users can login.");
    }

    await AuthService.saveToken(responseData["token"]);
    await AuthService.saveUser(user);

    return user;
  }

  static Future<void> register(
    String name,
    String email,
    String password,
  ) async {
    final response = await http.post(
      Uri.parse(
          "https://dis-naija.com/api/auth/register.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "full_name": name,
        "email": email,
        "password": password,
      }),
    );

    final data = json.decode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"]);
    }
  }

  static Future<List<dynamic>> fetchCategories() async {
    final response = await http.get(
      Uri.parse("$baseUrl/service-categories.php"),
    );

    final data = json.decode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception(data["message"]);
    }
  }

  static Future<void> updateProfile(
    String token,
    String? name,
    String? email, {
    double? latitude,
    double? longitude,
    String? stateName,
    String? lgaName,
  }) async {
    final response = await http.post(
      Uri.parse(
        "https://dis-naija.com/api/user/update_profile.php",
      ),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        "full_name": name,
        "email": email,
        "latitude": latitude,
        "longitude": longitude,
        "state_name": stateName,
        "lga_name": lgaName,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Profile update failed");
    }
  }

  static Future<void> changePassword(
      String token, String oldPass, String newPass) async {
    final response = await http.post(
      Uri.parse(
          "https://dis-naija.com/api/user/change_password.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        "old_password": oldPass,
        "new_password": newPass,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Password change failed");
    }
  }

  static Future<Map<String, dynamic>> getProfile(String token) async {
    final response = await http.post(
      Uri.parse(
          "https://dis-naija.com/api/user/get_profile.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"token": token}),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"]);
    }

    return data["data"];
  }

  static Future<void> uploadProfileImage(String token, String imagePath) async {
    var request = http.MultipartRequest(
      'POST',
      Uri.parse(
          "https://dis-naija.com/api/user/upload_profile_image.php"),
    );

    request.fields['token'] = token;
    request.files.add(
      await http.MultipartFile.fromPath('image', imagePath),
    );

    var response = await request.send();
    var responseData = await response.stream.bytesToString();
    final data = jsonDecode(responseData);

    if (data["status"] != true) {
      throw Exception(data["message"]);
    }
  }

  static Future<List<dynamic>> fetchRoomCategories(int serviceId) async {
    final response = await http.post(
      Uri.parse(
          "https://dis-naija.com/api/services/get_room_categories.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "service_id": serviceId,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception(data["message"]);
    }
  }

  static Future<List<dynamic>> fetchPaymentGateways() async {
    final response = await http.get(
      Uri.parse(
          "https://dis-naija.com/api/payments/get_gateways.php"),
    );

    final data = jsonDecode(response.body);

    if (data["status"] == true) {
      return data["data"];
    } else {
      throw Exception("Failed to load gateways");
    }
  }

  static Future<Map<String, dynamic>> getQuestionnaire(int serviceId) async {
    final token = await AuthService.getToken();

    final response = await http.post(
      Uri.parse("${agentBaseUrl}get_questionnaire.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        "service_id": serviceId,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Failed to load questionnaire");
    }

    return data["data"];
  }

  static Future<Map<String, dynamic>> fetchAgentDashboard(String token) async {
    final response = await http.post(
      Uri.parse("${agentBaseUrl}dashboard.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"token": token}),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Failed to load dashboard");
    }

    return data["data"];
  }

  static Future<void> saveAnswer(Map<String, dynamic> payload) async {
    final token = await AuthService.getToken();

    final response = await http.post(
      Uri.parse("${agentBaseUrl}save_answer.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        ...payload,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Failed to save answer");
    }
  }

  static Future<Map<String, dynamic>> submitQuestionnaire(int serviceId) async {
    final token = await AuthService.getToken();

    final response = await http.post(
      Uri.parse("${agentBaseUrl}submit_questionnaire.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        "service_id": serviceId,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Submission failed");
    }

    return data; // 🔥 RETURN FULL RESPONSE
  }

  static Future<Map<String, dynamic>> getServiceDetailsForAgent(
      int serviceId) async {
    final token = await AuthService.getToken();

    final response = await http.post(
      Uri.parse("${agentBaseUrl}get_service_details.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        "service_id": serviceId,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Failed to load service details");
    }

    return data["data"];
  }

  static Future<Map<String, dynamic>> getBillingSummary(int serviceId) async {
  final token = await AuthService.getToken();

  final response = await http.post(
    Uri.parse("${agentBaseUrl}get_billing_summary.php"),
    headers: {"Content-Type": "application/json"},
    body: jsonEncode({
      "token": token,
      "service_id": serviceId,
    }),
  );

  final data = jsonDecode(response.body);

  if (data["status"] != true) {
    throw Exception(data["message"] ?? "Failed to load billing");
  }

  return data["data"]; // ✅ FIXED
}

  static Future<Map<String, dynamic>> createService(
      Map<String, dynamic> payload) async {
    final token = await AuthService.getToken();

    final response = await http.post(
      Uri.parse("${agentBaseUrl}create_service.php"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({
        "token": token,
        ...payload,
      }),
    );

    final data = jsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Failed to create service");
    }

    return data;
  }

  static Future<Map<String, dynamic>> getCurrentUser() async {
    final user = await AuthService.getUser();
    if (user == null) {
      throw Exception("User not found");
    }
    return user;
  }

  static Future<Map<String, dynamic>> createPayment({
  required String gateway,
  required double amount,
  required String email,
}) async {
  final response = await http.post(
    Uri.parse("https://dis-naija.com/api/payments/create_payment.php"),
    headers: {"Content-Type": "application/json"},
    body: jsonEncode({
      "gateway": gateway,
      "amount": amount,
      "email": email,
    }),
  );

  return jsonDecode(response.body);
}

static Future<Map<String, dynamic>> verifyPayment({
  required int serviceId,
  required int roomCategoryId,
  required String checkIn,
  required String checkOut,
  required int guests,
  required double totalAmount,
}) async {

  final user = await AuthService.getUser();

  if (user == null) {
    throw Exception("User not logged in");
  }

  final response = await http.post(
    Uri.parse(
      "https://dis-naija.com/api/payments/verify_payment.php"
    ),
    headers: {"Content-Type": "application/json"},
    body: jsonEncode({
      "service_id": serviceId,
      "room_category_id": roomCategoryId,
      "user_id": user["id"],
      "check_in": checkIn,
      "check_out": checkOut,
      "guests": guests,
      "total_amount": totalAmount,
    }),
  );

  return jsonDecode(response.body);
}

}
