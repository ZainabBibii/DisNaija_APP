import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/state_model.dart';
import '../models/lga_model.dart';
import '../services/auth_service.dart';
import 'local_storage_service.dart';
import 'sync_service.dart';
import 'connectivity_service.dart';

const baseUrl = "https://dis-naija.com/api/public";

const authBaseUrl = "https://dis-naija.com/api/auth/";

const agentBaseUrl = "https://dis-naija.com/api/agent/";

class ApiService {
  /// =====================================================
  /// SAFE JSON DECODE
  /// =====================================================

  static dynamic safeJsonDecode(
    String body,
  ) {
    try {
      final cleaned = body.trim();

      /// CHECK VALID JSON
      if (!cleaned.startsWith("{") && !cleaned.startsWith("[")) {
        throw Exception(
          "Invalid JSON response: $cleaned",
        );
      }

      return jsonDecode(cleaned);
    } catch (e) {
      throw Exception(
        "JSON PARSE ERROR: $e",
      );
    }
  }

  static Future<http.Response> _retryRequest(
    Future<http.Response> Function() requestFunc, {
    int maxAttempts = 3,
    Duration delay = const Duration(seconds: 2),
  }) async {
    int attempt = 0;

    while (attempt < maxAttempts) {
      try {
        final response = await requestFunc().timeout(
          const Duration(seconds: 20),
        );

        /// SUCCESS
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return response;
        }

        /// SERVER ERROR
        throw Exception(
          "Server error ${response.statusCode}: ${response.body}",
        );
      } catch (e) {
        attempt++;

        /// LAST ATTEMPT FAILED
        if (attempt >= maxAttempts) {
          rethrow;
        }

        /// WAIT BEFORE RETRY
        await Future.delayed(delay);
      }
    }

    throw Exception("Request failed");
  }

  static Future<List<dynamic>> fetchServices({
    String? search,
    String? state,
    String? lga,
    String? rating,
    String? category,
  }) async {
    try {
      final uri = Uri.parse(
        "$baseUrl/services.php",
      ).replace(
        queryParameters: {
          if (search != null && search.isNotEmpty) "search": search,
          if (state != null && state.isNotEmpty) "state": state,
          if (lga != null && lga.isNotEmpty) "lga": lga,
          if (rating != null && rating.isNotEmpty) "rating": rating,
          if (category != null && category.isNotEmpty) "category": category,
        },
      );

      final response = await _retryRequest(
        () => http.get(uri),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        /// CACHE SERVICES
        await LocalStorageService.saveServices(
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to load services",
      );
    } catch (e) {
      /// OFFLINE CACHE
      final cached = LocalStorageService.getServices();

      if (cached.isNotEmpty) {
        return cached;
      }

      throw Exception(
        "No offline services found",
      );
    }
  }

  static Future<List<StateModel>> fetchStates() async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =====================================================
      /// OFFLINE CACHE
      /// =====================================================

      if (!online) {
        final cached = LocalStorageService.getStates();

        return cached
            .map<StateModel>(
              (e) => StateModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }

      /// =====================================================
      /// ONLINE REQUEST
      /// =====================================================

      final response = await _retryRequest(
        () => http.get(
          Uri.parse(
            "$baseUrl/states.php",
          ),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        await LocalStorageService.saveStates(
          data["data"],
        );

        return (data["data"] as List)
            .map<StateModel>(
              (e) => StateModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }

      throw Exception(
        "Failed to load states",
      );
    } catch (e) {
      final cached = LocalStorageService.getStates();

      return cached
          .map<StateModel>(
            (e) => StateModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    }
  }

  static Future<List<LgaModel>> fetchLgas({
    int? stateId,
  }) async {
    try {
      /// =====================================================
      /// CHECK INTERNET
      /// =====================================================

      final online = await ConnectivityService.checkInternet();

      /// =====================================================
      /// OFFLINE MODE
      /// =====================================================

      if (!online) {
        final cached = LocalStorageService.getLgas();

        if (cached.isEmpty) {
          return [];
        }

        /// =================================================
        /// FILTER BY STATE
        /// =================================================

        List<dynamic> filtered = cached;

        if (stateId != null) {
          filtered = cached.where((e) {
            final map = Map<String, dynamic>.from(e);

            return map["state_id"].toString() == stateId.toString();
          }).toList();
        }

        return filtered
            .map<LgaModel>(
              (e) => LgaModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }

      /// =====================================================
      /// ONLINE REQUEST
      /// =====================================================

      String url = "$baseUrl/lgas.php";

      if (stateId != null) {
        url += "?state_id=$stateId";
      }

      final response = await _retryRequest(
        () => http.get(
          Uri.parse(url),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        final responseData = List<dynamic>.from(
          data["data"] ?? [],
        );

        /// =================================================
        /// ADD state_id MANUALLY
        /// =================================================

        final updatedData = responseData.map((e) {
          final item = Map<String, dynamic>.from(e);

          item["state_id"] = stateId;

          return item;
        }).toList();

        /// =================================================
        /// OLD CACHE
        /// =================================================

        final oldCache = LocalStorageService.getLgas();

        /// =================================================
        /// MERGE CACHE
        /// =================================================

        final Map<String, dynamic> mergedMap = {};

        for (final item in oldCache) {
          final map = Map<String, dynamic>.from(item);

          mergedMap[map["id"].toString()] = map;
        }

        for (final item in updatedData) {
          final map = Map<String, dynamic>.from(item);

          mergedMap[map["id"].toString()] = map;
        }

        final mergedList = mergedMap.values.toList();

        /// =================================================
        /// SAVE CACHE
        /// =================================================

        await LocalStorageService.saveLgas(
          mergedList,
        );

        /// =================================================
        /// RETURN DATA
        /// =================================================

        return updatedData
            .map<LgaModel>(
              (e) => LgaModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList();
      }

      throw Exception(
        "Failed to load LGAs",
      );
    } catch (e) {
      /// =====================================================
      /// FALLBACK CACHE
      /// =====================================================

      final cached = LocalStorageService.getLgas();

      if (cached.isEmpty) {
        return [];
      }

      List<dynamic> filtered = cached;

      if (stateId != null) {
        filtered = cached.where((e) {
          final map = Map<String, dynamic>.from(e);

          return map["state_id"].toString() == stateId.toString();
        }).toList();
      }

      return filtered
          .map<LgaModel>(
            (e) => LgaModel.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    }
  }

  static Future<List<dynamic>> fetchNearby({
    required double lat,
    required double lng,
  }) async {
    try {
      final uri = Uri.parse(
        "$baseUrl/services-nearby.php?lat=$lat&lng=$lng",
      );

      final response = await _retryRequest(
        () => http.get(uri),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        /// CACHE
        await LocalStorageService.saveNearbyServices(
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to load nearby services",
      );
    } catch (e) {
      final cached = LocalStorageService.getNearbyServices();

      if (cached.isNotEmpty) {
        return cached;
      }

      throw Exception(
        "No offline nearby services found",
      );
    }
  }

  static Future<List<dynamic>> fetchRecommended() async {
    try {
      final uri = Uri.parse(
        "$baseUrl/services-recommended.php",
      );

      final response = await _retryRequest(
        () => http.get(uri),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        /// CACHE
        await LocalStorageService.saveRecommendedServices(
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to load recommended services",
      );
    } catch (e) {
      final cached = LocalStorageService.getRecommendedServices();

      if (cached.isNotEmpty) {
        return cached;
      }

      throw Exception(
        "No offline recommended services found",
      );
    }
  }

  static Future<Map<String, dynamic>> fetchServiceDetails(
    int id,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =========================================
      /// OFFLINE MODE
      /// =========================================

      if (!online) {
        /// CHECK OFFLINE SERVICES
        final offlineServices = LocalStorageService.getOfflineServices();

        Map<String, dynamic>? offlineService;

        for (final item in offlineServices) {
          if (item["id"].toString() == id.toString()) {
            offlineService = Map<String, dynamic>.from(item);

            break;
          }
        }

        if (offlineService != null) {
          return Map<String, dynamic>.from(
            offlineService,
          );
        }

        /// CHECK CACHED DETAILS
        final cached = LocalStorageService.getServiceDetails(
          id,
        );

        if (cached != null) {
          return cached;
        }

        throw Exception(
          "Offline service details not found",
        );
      }

      /// =========================================
      /// ONLINE MODE
      /// =========================================

      final uri = Uri.parse(
        "$baseUrl/service-details.php?id=$id",
      );

      final response = await _retryRequest(
        () => http.get(uri),
      );

      final data = safeJsonDecode(
        response.body,
      );

      if (data["status"] == true && data["data"] != null) {
        await LocalStorageService.saveServiceDetails(
          id,
          Map<String, dynamic>.from(
            data["data"],
          ),
        );

        return Map<String, dynamic>.from(
          data["data"],
        );
      }

      throw Exception(
        "Failed to load service details",
      );
    } catch (e) {
      /// FALLBACK CACHE
      final cached = LocalStorageService.getServiceDetails(
        id,
      );

      if (cached != null) {
        return cached;
      }

      throw Exception(
        "No offline service details found",
      );
    }
  }

  static Future<Map<String, dynamic>> login(
      String email, String password) async {
    final response = await _retryRequest(
      () => http.post(
        Uri.parse("$authBaseUrl/login.php"),
        headers: {
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "email": email,
          "password": password,
        }),
      ),
    );

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Login failed");
    }

    final responseData = data["data"];
    final user = responseData["user"];

    int role = int.parse(user["role"].toString());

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
    final response = await _retryRequest(() => http.post(
          Uri.parse("https://dis-naija.com/api/auth/register.php"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "full_name": name,
            "email": email,
            "password": password,
          }),
        ));

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      return;
    }
  }

  static Future<List<dynamic>> fetchCategories() async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =====================================================
      /// OFFLINE CACHE
      /// =====================================================

      if (!online) {
        final cached = LocalStorageService.getCategories();

        if (cached.isNotEmpty) {
          return cached;
        }

        return [];
      }

      /// =====================================================
      /// ONLINE REQUEST
      /// =====================================================

      final response = await _retryRequest(
        () => http.get(
          Uri.parse(
            "$baseUrl/service-categories.php",
          ),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        await LocalStorageService.saveCategories(
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to load categories",
      );
    } catch (e) {
      final cached = LocalStorageService.getCategories();

      if (cached.isNotEmpty) {
        return cached;
      }

      return [];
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
    final response = await _retryRequest(() => http.post(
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
        ));

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Profile update failed");
    }
  }

  static Future<void> changePassword(
      String token, String oldPass, String newPass) async {
    final response = await _retryRequest(() => http.post(
          Uri.parse("https://dis-naija.com/api/user/change_password.php"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "token": token,
            "old_password": oldPass,
            "new_password": newPass,
          }),
        ));

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(data["message"] ?? "Password change failed");
    }
  }

  static Future<Map<String, dynamic>> getProfile(
    String token,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =====================================================
      /// OFFLINE CACHE
      /// =====================================================

      if (!online) {
        final cached = LocalStorageService.getProfile();

        if (cached != null) {
          return cached;
        }

        throw Exception(
          "No offline profile found",
        );
      }

      /// =====================================================
      /// ONLINE REQUEST
      /// =====================================================

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "https://dis-naija.com/api/user/get_profile.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
          }),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        final profile = Map<String, dynamic>.from(
          data["data"] ?? {},
        );

        /// SAVE CACHE
        await LocalStorageService.saveProfile(profile);

        return profile;
      }

      throw Exception(
        "Failed to load profile",
      );
    } catch (e) {
      /// =====================================================
      /// FALLBACK CACHE
      /// =====================================================

      final cached = LocalStorageService.getProfile();

      if (cached != null) {
        return cached;
      }

      throw Exception(
        "No offline profile found",
      );
    }
  }

  static Future<void> uploadProfileImage(
    String token,
    String imagePath,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =============================================
      /// OFFLINE CHECK
      /// =============================================

      if (!online) {
        throw Exception(
          "Internet required for profile image upload",
        );
      }

      final imageFile = File(imagePath);

      if (!await imageFile.exists()) {
        throw Exception(
          "Image file not found",
        );
      }

      final request = http.MultipartRequest(
        'POST',
        Uri.parse(
          "https://dis-naija.com/api/user/upload_profile_image.php",
        ),
      );

      request.fields['token'] = token;

      request.files.add(
        await http.MultipartFile.fromPath(
          'image',
          imagePath,
        ),
      );

      final response = await request.send();

      final responseBody = await response.stream.bytesToString();

      final data = jsonDecode(responseBody);

      if (response.statusCode != 200 || data["status"] != true) {
        throw Exception(
          data["message"] ?? "Profile image upload failed",
        );
      }
    } catch (e) {
      throw Exception(
        "UPLOAD PROFILE IMAGE ERROR: $e",
      );
    }
  }

  static Future<List<dynamic>> fetchRoomCategories(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =============================================
      /// OFFLINE CACHE
      /// =============================================

      if (!online) {
        final cached = LocalStorageService.get(
          "room_categories_$serviceId",
        );

        if (cached != null && cached is List && cached.isNotEmpty) {
          return List<dynamic>.from(
            cached,
          );
        }

        throw Exception(
          "No offline room categories found",
        );
      }

      /// =============================================
      /// ONLINE REQUEST
      /// =============================================

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "https://dis-naija.com/api/services/get_room_categories.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "service_id": serviceId,
          }),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        /// CACHE
        await LocalStorageService.save(
          "room_categories_$serviceId",
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        data["message"] ?? "Failed to load room categories",
      );
    } catch (e) {
      final cached = LocalStorageService.get(
        "room_categories_$serviceId",
      );

      if (cached != null && cached is List && cached.isNotEmpty) {
        return List<dynamic>.from(
          cached,
        );
      }

      throw Exception(
        "ROOM CATEGORY ERROR: $e",
      );
    }
  }

  static Future<List<dynamic>> fetchPaymentGateways() async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =============================================
      /// OFFLINE CACHE
      /// =============================================

      if (!online) {
        final cached = LocalStorageService.get(
          "payment_gateways",
        );

        if (cached != null && cached is List && cached.isNotEmpty) {
          return List<dynamic>.from(
            cached,
          );
        }

        throw Exception(
          "No offline gateways found",
        );
      }

      /// =============================================
      /// ONLINE REQUEST
      /// =============================================

      final response = await _retryRequest(
        () => http.get(
          Uri.parse(
            "https://dis-naija.com/api/payments/get_gateways.php",
          ),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        /// CACHE
        await LocalStorageService.save(
          "payment_gateways",
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to load payment gateways",
      );
    } catch (e) {
      final cached = LocalStorageService.get(
        "payment_gateways",
      );

      if (cached != null && cached is List && cached.isNotEmpty) {
        return List<dynamic>.from(
          cached,
        );
      }

      throw Exception(
        "PAYMENT GATEWAY ERROR: $e",
      );
    }
  }

  static Future<Map<String, dynamic>> getQuestionnaire(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =====================================================
      /// OFFLINE FIRST
      /// =====================================================

      if (!online) {
        final cached = LocalStorageService.getQuestionnaire(
          serviceId,
        );

        if (cached != null) {
          return cached;
        }

        throw Exception(
          "No offline questionnaire found",
        );
      }

      /// =====================================================
      /// ONLINE REQUEST
      /// =====================================================

      final token = await AuthService.getToken();

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "${agentBaseUrl}get_questionnaire.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
            "service_id": serviceId,
          }),
        ),
      );

      final data = safeJsonDecode(
        response.body,
      );

      if (data["status"] != true || data["data"] == null) {
        throw Exception(
          "Failed to load questionnaire",
        );
      }

      final questionnaire = Map<String, dynamic>.from(
        data["data"],
      );

      /// =====================================================
      /// SAVE CACHE
      /// =====================================================

      await LocalStorageService.saveQuestionnaire(
        serviceId,
        questionnaire,
      );

      return questionnaire;
    } catch (e) {
      /// =====================================================
      /// FALLBACK CACHE
      /// =====================================================

      final cached = LocalStorageService.getQuestionnaire(
        serviceId,
      );

      if (cached != null) {
        return cached;
      }

      throw Exception(
        "No offline questionnaire found",
      );
    }
  }

  static Future<Map<String, dynamic>> fetchAgentDashboard(
    String token,
  ) async {
    try {
      final response = await _retryRequest(
        () => http.post(
          Uri.parse("${agentBaseUrl}dashboard.php"),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
          }),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] != true) {
        throw Exception("Dashboard failed");
      }

      // CACHE
      await LocalStorageService.saveDashboard(
        data["data"],
      );

      return data["data"];
    } catch (e) {
      // OFFLINE CACHE
      final cached = LocalStorageService.getDashboard();

      if (cached != null) {
        return cached;
      }

      throw Exception(
        "No internet and no cached dashboard",
      );
    }
  }

  static Future<void> saveAnswer(
    Map<String, dynamic> payload, {
    bool skipOfflineQueue = false,
  }) async {
    final online = await ConnectivityService.checkInternet();

    /// OFFLINE
    if (!online && !skipOfflineQueue) {
      await SyncService.queueAnswer(
        payload,
      );

      return;
    }

    final token = await AuthService.getToken();

    final response = await _retryRequest(
      () => http.post(
        Uri.parse(
          "${agentBaseUrl}save_answer.php",
        ),
        headers: {
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "token": token,
          ...payload,
        }),
      ),
    );

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(
        data["message"] ?? "Failed to save answer",
      );
    }
  }

  static Future<Map<String, dynamic>> submitQuestionnaire(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =============================================
      /// OFFLINE MODE
      /// =============================================

      if (!online) {
        final queueItem = {
          "id": DateTime.now().millisecondsSinceEpoch.toString(),
          "type": "submit_questionnaire",
          "payload": {
            "service_id": serviceId,
          },
          "synced": false,
          "failed": false,
          "processing": false,
          "retry_count": 0,
          "max_retries": 5,
          "created_at": DateTime.now().toIso8601String(),
        };

        await LocalStorageService.addToQueue(
          queueItem,
        );

        return {
          "status": true,
          "offline": true,
          "queued": true,
          "message": "Questionnaire saved offline and will sync automatically",
        };
      }

      /// =============================================
      /// ONLINE SUBMISSION
      /// =============================================

      final token = await AuthService.getToken();

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "${agentBaseUrl}submit_questionnaire.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
            "service_id": serviceId,
          }),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] != true) {
        throw Exception(
          data["message"] ?? "Questionnaire submission failed",
        );
      }

      return data;
    } catch (e) {
      throw Exception(
        "QUESTIONNAIRE ERROR: $e",
      );
    }
  }

  static Future<Map<String, dynamic>> getServiceDetailsForAgent(
    int serviceId,
  ) async {
    try {
      final token = await AuthService.getToken();

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "${agentBaseUrl}get_service_details.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
            "service_id": serviceId,
          }),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] != true) {
        throw Exception(
          data["message"] ?? "Failed to load service details",
        );
      }

      /// CACHE
      await LocalStorageService.saveAgentServiceDetails(
        serviceId,
        data["data"],
      );

      return data["data"];
    } catch (e) {
      final cached = LocalStorageService.getAgentServiceDetails(
        serviceId,
      );

      if (cached != null) {
        return cached;
      }

      throw Exception(
        "No offline service details found",
      );
    }
  }

  static Future<Map<String, dynamic>> getBillingSummary(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// ============================================
      /// OFFLINE MODE
      /// ============================================

      if (!online) {
        /// EXISTING CACHE
        final cached = LocalStorageService.getBilling(
          serviceId,
        );

        if (cached != null) {
          return cached;
        }

        /// GENERATE NEW OFFLINE BILLING
        return await generateOfflineBillingSummary(
          serviceId,
        );
      }

      /// ============================================
      /// ONLINE
      /// ============================================

      final token = await AuthService.getToken();

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "${agentBaseUrl}get_billing_summary.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
            "service_id": serviceId,
          }),
        ),
      );

      final data = safeJsonDecode(
        response.body,
      );

      if (data["status"] != true) {
        throw Exception(
          "Billing failed",
        );
      }

      /// CACHE
      await LocalStorageService.saveBilling(
        serviceId,
        data["data"],
      );

      return data["data"];
    } catch (e) {
      /// ============================================
      /// FALLBACK CACHE
      /// ============================================

      final cached = LocalStorageService.getBilling(
        serviceId,
      );

      if (cached != null) {
        return cached;
      }

      /// ============================================
      /// LAST FALLBACK
      /// ============================================

      return await generateOfflineBillingSummary(
        serviceId,
      );
    }
  }

  static Future<Map<String, dynamic>> createService(
    Map<String, dynamic> payload, {
    bool skipOfflineQueue = false,
  }) async {
    final online = await ConnectivityService.checkInternet();

    /// =========================
    /// OFFLINE MODE
    /// =========================

    if (!online && !skipOfflineQueue) {
      /// TEMP OFFLINE ID
      final tempServiceId = payload["offline_service_id"] ??
          DateTime.now().millisecondsSinceEpoch;

      /// SAVE TEMP SERVICE LOCALLY
      final offlineReferenceId = SyncService.generateOfflineReferenceId(
        stateName: payload["state_name"]?.toString(),
        lgaName: payload["lga_name"]?.toString(),
        categoryName: payload["category_name"]?.toString(),
      );

      final offlinePayload = {
        ...payload,
        "offline_service_id": tempServiceId,
        "invoice_number": offlineReferenceId,
        "offline_created_at": DateTime.now().toIso8601String(),
        "offline": true,
        "status": "pending",
      };

      await SyncService.queueCreateService(
        offlinePayload,
      );

      return {
        "status": true,
        "offline": true,
        "message": "Saved offline successfully",
        "data": {
          "service_id": tempServiceId,
        },
      };
    }

    /// =========================
    /// ONLINE
    /// =========================

    final token = await AuthService.getToken();

    final response = await _retryRequest(
      () => http.post(
        Uri.parse(
          "${agentBaseUrl}create_service.php",
        ),
        headers: {
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "token": token,
          ...payload,
        }),
      ),
    );

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(
        data["message"] ?? "Failed to create service",
      );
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
    final response = await _retryRequest(() => http.post(
          Uri.parse("https://dis-naija.com/api/payments/create_payment.php"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({
            "gateway": gateway,
            "amount": amount,
            "email": email,
          }),
        ));

    return safeJsonDecode(response.body);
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

    final response = await _retryRequest(() => http.post(
          Uri.parse("https://dis-naija.com/api/payments/verify_payment.php"),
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
        ));

    return safeJsonDecode(response.body);
  }

  static Future<void> uploadServiceImages({
    required int serviceId,
    required List<File> images,
    bool skipOfflineQueue = false,
  }) async {
    final online = await ConnectivityService.checkInternet();

    /// OFFLINE
    if (!online && !skipOfflineQueue) {
      await SyncService.queueImageUpload(
        serviceId: serviceId,
        imagePaths: images.map((e) => e.path).toList(),
      );

      return;
    }

    final token = await AuthService.getToken();

    var request = http.MultipartRequest(
      'POST',
      Uri.parse(
        "${agentBaseUrl}upload_service_images.php",
      ),
    );

    request.fields['token'] = token ?? "";

    request.fields['service_id'] = serviceId.toString();

    for (int i = 0; i < images.length; i++) {
      request.files.add(
        await http.MultipartFile.fromPath(
          'images[]',
          images[i].path,
        ),
      );
    }

    final response = await request.send();

    final resBody = await response.stream.bytesToString();

    final data = safeJsonDecode(resBody);

    if (response.statusCode != 200 || data["status"] != true) {
      throw Exception(
        data["message"] ?? "Image upload failed",
      );
    }
  }

  static Future<List<dynamic>> fetchDynamicFields(
    int categoryId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// =====================================================
      /// OFFLINE CACHE
      /// =====================================================

      if (!online) {
        final cached = LocalStorageService.getDynamicFields(
          categoryId,
        );

        if (cached.isNotEmpty) {
          return cached;
        }

        return [];
      }

      /// =====================================================
      /// ONLINE REQUEST
      /// =====================================================

      final response = await _retryRequest(
        () => http.get(
          Uri.parse(
            "${agentBaseUrl}get_dynamic_fields.php?category_id=$categoryId",
          ),
        ),
      );

      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] != null) {
        await LocalStorageService.saveDynamicFields(
          categoryId,
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to load dynamic fields",
      );
    } catch (e) {
      final cached = LocalStorageService.getDynamicFields(
        categoryId,
      );

      if (cached.isNotEmpty) {
        return cached;
      }

      return [];
    }
  }

  /// =====================================================
  /// LOCAL DRAFT STORAGE
  /// =====================================================

  static const String _draftKey = LocalStorageService.questionnaireDraftKey;

  /// SAVE DRAFT

  static Future<void> saveDraftLocally(
    Map<String, dynamic> draft,
  ) async {
    try {
      /// =========================================
      /// GET EXISTING DRAFT
      /// =========================================

      final existing = LocalStorageService.get(
        _draftKey,
      );

      Map<String, dynamic> merged = {};

      if (existing != null && existing is Map) {
        merged = Map<String, dynamic>.from(
          existing,
        );
      }

      /// =========================================
      /// MERGE NEW DATA
      /// =========================================

      merged.addAll(
        draft,
      );

      /// =========================================
      /// SAVE FINAL MERGED DRAFT
      /// =========================================

      await LocalStorageService.save(
        _draftKey,
        merged,
      );

      // ignore: empty_catches
    } catch (e) {}
  }

  /// GET DRAFT

  static Future<Map<String, dynamic>?> getDraftLocally() async {
    try {
      final data = LocalStorageService.get(
        _draftKey,
      );

      if (data == null) {
        return null;
      }

      return Map<String, dynamic>.from(
        data,
      );
    } catch (e) {
      return null;
    }
  }

  /// CLEAR DRAFT

  static Future<void> clearDraftLocally() async {
    try {
      await LocalStorageService.remove(
        _draftKey,
      );
      // ignore: empty_catches
    } catch (e) {}
  }

  /// =====================================================
  /// FETCH QUESTIONNAIRE TEMPLATE
  /// =====================================================

  static Future<Map<String, dynamic>> fetchQuestionnaireTemplate(
    int categoryId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// ============================================
      /// OFFLINE
      /// ============================================

      if (!online) {
        final cached = LocalStorageService.getQuestionnaireTemplate(
          categoryId,
        );

        if (cached != null) {
          return cached;
        }

        throw Exception(
          "No offline questionnaire template found",
        );
      }

      /// ============================================
      /// ONLINE
      /// ============================================

      final token = await AuthService.getToken();

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "${agentBaseUrl}get_questionnaire.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "token": token,
            "category_id": categoryId,
          }),
        ),
      );

      final data = safeJsonDecode(
        response.body,
      );

      if (data["status"] != true || data["data"] == null) {
        throw Exception(
          data["message"] ?? "Failed to load questionnaire template",
        );
      }

      final template = Map<String, dynamic>.from(
        data["data"],
      );

      /// ============================================
      /// SAVE TEMPLATE CACHE
      /// ============================================

      await LocalStorageService.saveQuestionnaireTemplate(
        categoryId,
        template,
      );

      return template;
    } catch (e) {
      /// ============================================
      /// FALLBACK CACHE
      /// ============================================

      final cached = LocalStorageService.getQuestionnaireTemplate(
        categoryId,
      );

      if (cached != null) {
        return cached;
      }

      throw Exception(
        "QUESTIONNAIRE TEMPLATE ERROR: $e",
      );
    }
  }

  static Future<Map<String, dynamic>> generateOfflineBillingSummary(
    int serviceId,
  ) async {
    try {
      /// ============================================
      /// EXISTING BILLING CACHE
      /// ============================================

      final existing = LocalStorageService.getBilling(
        serviceId,
      );

      if (existing != null) {
        return existing;
      }

      /// ============================================
      /// SERVICE DETAILS
      /// ============================================

      final offlineServices = LocalStorageService.getOfflineServices();

      Map<String, dynamic>? offlineService;

      try {
        // ignore: unused_local_variable
        for (final item in offlineServices) {}

        offlineService = offlineServices.firstWhere(
          (e) => e["id"].toString().trim() == serviceId.toString().trim(),
        );
      } catch (e) {
        offlineService = null;
      }

      final service = LocalStorageService.getAgentServiceDetails(
            serviceId,
          ) ??
          offlineService;

      if (service == null) {
        throw Exception(
          "Offline service details not found",
        );
      }

      /// ============================================
      /// EXTRACT DATA
      /// ============================================

      final businessName =
          service["business_name"] ?? service["hotel_name"] ?? "Unknown Hotel";

      /// ============================================
      /// RATING
      /// ============================================

      double rating = 0;

      if (service["rating"] != null) {
        rating = double.tryParse(
              service["rating"].toString(),
            ) ??
            0;
      }

      /// ============================================
      /// FALLBACK STAR CATEGORY
      /// ============================================

      int star = 1;

      if (rating > 0) {
        star = rating.round();
      }

      /// MANUAL STAR CATEGORY
      if (service["star_category"] != null) {
        star = int.tryParse(
              service["star_category"].toString(),
            ) ??
            star;
      }

      /// SAFETY
      if (star <= 0) {
        star = 1;
      }

      /// IMPORTANT
      /// KEEP RATING IN SYNC
      rating = star.toDouble();

      /// ============================================
      /// OFFLINE RATE TABLE
      /// ============================================

      final rateChart = LocalStorageService.getRateChart();

      Map<String, dynamic>? rate;

      try {
        rate = rateChart.firstWhere(
          (e) => e["star_category"].toString() == star.toString(),
        );
      } catch (_) {
        rate = null;
      }

      if (rate == null) {
        throw Exception(
          "Rate chart not found offline",
        );
      }

      final amount = double.tryParse(
            (rate["fee_amount"] ?? rate["price"] ?? "0").toString(),
          ) ??
          0;

      /// ============================================
      /// GENERATE OFFLINE INVOICE
      /// ============================================

      final now = DateTime.now();

      final invoice = "OFFLINE-$serviceId-${now.millisecondsSinceEpoch}";

      final issueDate = "${now.day}/${now.month}/${now.year}";

      final dueDate = now.add(
        const Duration(days: 7),
      );

      final due = "${dueDate.day}/${dueDate.month}/${dueDate.year}";

      final billing = {
        "reference_id": invoice,
        "hotel_name": businessName,
        "rating": rating,
        "star_category": star,
        "amount": amount.toStringAsFixed(2),
        "raw_amount": amount,
        "issue_date": issueDate,
        "due_date": due,
        "offline": true,
      };

      /// ============================================
      /// SAVE OFFLINE CACHE
      /// ============================================

      await LocalStorageService.saveBilling(
        serviceId,
        billing,
      );

      return billing;
    } catch (e) {
      throw Exception(
        "OFFLINE BILLING ERROR: $e",
      );
    }
  }

  static Future<List<dynamic>> fetchRateChart() async {
    try {
      final online = await ConnectivityService.checkInternet();

      /// OFFLINE
      if (!online) {
        return LocalStorageService.getRateChart();
      }

      final response = await _retryRequest(
        () => http.get(
          Uri.parse(
            "$baseUrl/get_rate_chart.php",
          ),
        ),
      );

      final data = safeJsonDecode(
        response.body,
      );

      if (data["status"] == true && data["data"] != null) {
        await LocalStorageService.saveRateChart(
          data["data"],
        );

        return data["data"];
      }

      throw Exception(
        "Failed to fetch rate chart",
      );
    } catch (e) {
      return LocalStorageService.getRateChart();
    }
  }

  static Future<void> saveDynamicField({
    required Map<String, dynamic> payload,
    bool skipOfflineQueue = false,
  }) async {
    final online = await ConnectivityService.checkInternet();

    /// OFFLINE
    if (!online && !skipOfflineQueue) {
      await SyncService.queueDynamicField(payload);
      return;
    }

    final token = await AuthService.getToken();

    final response = await _retryRequest(
      () => http.post(
        Uri.parse(
          "${agentBaseUrl}save_dynamic_field.php",
        ),
        headers: {
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "token": token,
          ...payload,
        }),
      ),
    );

    final data = safeJsonDecode(response.body);

    if (data["status"] != true) {
      throw Exception(
        data["message"] ?? "Failed to save dynamic field",
      );
    }
  }

  /// =====================================================
  /// DELETE SERVICE
  /// =====================================================

  static Future<void> deleteService(
    dynamic serviceId,
  ) async {
    try {
      final response = await http.post(
        Uri.parse(
          "$baseUrl/agent/delete_service.php",
        ),
        body: {
          "service_id": serviceId.toString(),
        },
      );

      final data = jsonDecode(
        response.body,
      );

      if (response.statusCode != 200) {
        throw Exception(
          "Server error ${response.statusCode}",
        );
      }

      if (data["status"] != true) {
        throw Exception(
          data["message"] ?? "Delete failed",
        );
      }
    } catch (e) {
      rethrow;
    }
  }
}
