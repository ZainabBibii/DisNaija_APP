import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../models/state_model.dart';
import '../models/lga_model.dart';
import '../services/auth_service.dart';
import 'local_storage_service.dart';
import 'sync_service.dart';
import 'connectivity_service.dart';

/// Every API address is built from these, so the server moves in one place.
const siteRoot = "https://dis-naija.com";
const apiRoot = "$siteRoot/api";
const baseUrl = "$apiRoot/public";

const authBaseUrl = "$apiRoot/auth";

const agentBaseUrl = "$apiRoot/agent/";

/// An HTTP error with the server's JSON message and machine-readable code.
/// toString() keeps the old `Server error <code>: <body>` text so existing
/// string checks keep working.
class ApiHttpException implements Exception {
  final int statusCode;
  final String body;
  final String? errorCode;
  final String? serverMessage;

  ApiHttpException(this.statusCode, this.body)
      : errorCode = _field(body, "error_code"),
        serverMessage = _field(body, "message");

  static String? _field(String body, String key) {
    try {
      final decoded = jsonDecode(body.trim());
      if (decoded is Map && decoded[key] != null) return decoded[key].toString();
    } catch (_) {}
    return null;
  }

  bool get isAuthExpired => statusCode == 401 || errorCode == "AUTH_EXPIRED";

  @override
  String toString() => "Server error $statusCode: $body";
}

class ApiService {
  /// The site sits behind a CDN that can keep old responses (it served a
  /// cached "301 Moved Permanently" for API addresses). A unique query value
  /// makes every API read come from the server.
  static double rateChartFee(Map rate) {
    final price = double.tryParse(rate["price"]?.toString() ?? "") ?? 0;
    if (price > 0) return price;
    return double.tryParse(rate["fee_amount"]?.toString() ?? "") ?? 0;
  }

  static Uri freshUri(Uri uri) => uri.replace(queryParameters: {
        ...uri.queryParameters,
        "_ts": DateTime.now().millisecondsSinceEpoch.toString(),
      });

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
        throw ApiHttpException(response.statusCode, response.body);
      } catch (e) {
        attempt++;

        /// 4xx answers are final (bad token, validation, duplicate…):
        /// retrying only delays the error.
        if (e is ApiHttpException && e.statusCode < 500) {
          rethrow;
        }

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

  /// =====================================================
  /// SMALL HELPERS
  /// =====================================================

  static const String siteUrl = siteRoot;

  /// Server sends numbers as ints, older responses as strings.
  static int toInt(dynamic v, [int fallback = 0]) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? "") ?? fallback;
  }

  static double toDouble(dynamic v, [double fallback = 0]) {
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? "") ?? fallback;
  }

  /// Turns "uploads/x.jpg", "/uploads/x.jpg" or a full URL into a full URL.
  static String? absoluteUrl(dynamic path) {
    final p = path?.toString().trim() ?? "";
    if (p.isEmpty || p == "null") return null;
    if (p.startsWith("http://") || p.startsWith("https://")) return p;
    return "$siteUrl/${p.startsWith("/") ? p.substring(1) : p}";
  }

  /// Reads the JSON body of any response (including 4xx/5xx) without throwing.
  static Map<String, dynamic> _bodyMap(http.Response response) {
    try {
      final decoded = jsonDecode(response.body.trim());
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {}
    return {
      "status": false,
      "message": "Server error (${response.statusCode}). Please try again.",
    };
  }

  /// =====================================================
  /// HOSPITALITY SERVICES – PAGINATED
  /// Returns {"items": List, "meta": {page, per_page, total, total_pages, has_more}}
  /// =====================================================

  static Future<Map<String, dynamic>> fetchServicesPage({
    int page = 1,
    int perPage = 10,
    String? search,
    String? state,
    String? lga,
    String? rating,
    String? category,
  }) async {
    final cacheKey = "services_page_${page}_${perPage}_${search ?? ""}_${state ?? ""}_${lga ?? ""}_${rating ?? ""}_${category ?? ""}";

    try {
      final uri = Uri.parse("$baseUrl/services.php").replace(
        queryParameters: {
          "page": page.toString(),
          "per_page": perPage.toString(),
          if (search != null && search.isNotEmpty) "search": search,
          if (state != null && state.isNotEmpty) "state": state,
          if (lga != null && lga.isNotEmpty) "lga": lga,
          if (rating != null && rating.isNotEmpty) "rating": rating,
          if (category != null && category.isNotEmpty) "category": category,
        },
      );

      final response = await _retryRequest(() => http.get(freshUri(uri)));
      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] is List) {
        final result = {
          "items": List<dynamic>.from(data["data"]),
          "meta": Map<String, dynamic>.from(data["meta"] ?? {
            "page": page,
            "per_page": perPage,
            "total": (data["data"] as List).length,
            "total_pages": 1,
            "has_more": false,
          }),
        };
        await LocalStorageService.save(cacheKey, result);
        return result;
      }

      throw Exception(data["message"] ?? "Failed to load services");
    } catch (e) {
      final cached = LocalStorageService.get(cacheKey);
      if (cached is Map) {
        return {
          "items": List<dynamic>.from(cached["items"] ?? []),
          "meta": Map<String, dynamic>.from(cached["meta"] ?? {}),
          "offline": true,
        };
      }
      throw Exception("Could not load hospitality services. Check your connection and try again.");
    }
  }

  /// Partner logos managed by the Super Admin. placement: app_login | app_home | web_login
  static Future<List<Map<String, dynamic>>> fetchPartnerLogos(String placement) async {
    final cacheKey = "partner_logos_$placement";
    try {
      final response = await _retryRequest(
        () => http.get(freshUri(Uri.parse("$baseUrl/partner-logos.php?placement=$placement"))),
        maxAttempts: 2,
      );
      final data = safeJsonDecode(response.body);
      if (data["status"] == true && data["data"] is List) {
        final logos = List<dynamic>.from(data["data"])
            .map((e) => Map<String, dynamic>.from(e))
            .where((e) => absoluteUrl(e["image_url"]) != null)
            .toList();
        await LocalStorageService.save(cacheKey, logos);
        return logos;
      }
    } catch (_) {}

    final cached = LocalStorageService.get(cacheKey);
    if (cached is List) {
      return cached.map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return [];
  }

  /// Feature switches controlled from the admin panel (e.g. ABSSIN on/off).
  static Future<Map<String, dynamic>> fetchAppConfig() async {
    const cacheKey = "app_config";
    try {
      final response = await _retryRequest(
        () => http.get(freshUri(Uri.parse("$baseUrl/app-config.php"))),
        maxAttempts: 2,
      );
      final data = safeJsonDecode(response.body);
      if (data["status"] == true && data["data"] is Map) {
        final config = Map<String, dynamic>.from(data["data"]);
        await LocalStorageService.save(cacheKey, config);
        return config;
      }
    } catch (_) {}

    final cached = LocalStorageService.get(cacheKey);
    if (cached is Map) return Map<String, dynamic>.from(cached);
    return {};
  }

  /// true when the agent must validate an ABSSIN before onboarding in [stateId].
  /// Unknown (offline, never fetched) → keep the existing ABSSIN step.
  static Future<bool> isAbssinRequired(int? stateId) async {
    final config = await fetchAppConfig();
    final abssin = config["abssin"];
    if (abssin is! Map) return true;
    if (abssin["active"] != true) return false;
    // Same rule as the server: only states switched on in "ABSSIN States".
    final states = (abssin["required_state_ids"] as List? ?? []).map((e) => toInt(e)).toList();
    return stateId != null && states.contains(stateId);
  }

  /// =====================================================
  /// CACHED LIST REQUEST
  /// One implementation of "fetch online → save to cache → fall back to
  /// the cache when offline or the server fails", used by every list below.
  /// If [emptyError] is set it is thrown when nothing is available at all.
  /// =====================================================

  static Future<List<dynamic>> _fetchListWithCache({
    required Uri uri,
    required List<dynamic> Function() readCache,
    required Future<void> Function(List<dynamic> data) writeCache,
    String? emptyError,
  }) async {
    List<dynamic> fromCache() {
      final cached = readCache();
      if (cached.isEmpty && emptyError != null) {
        throw Exception(emptyError);
      }
      return cached;
    }

    if (!await ConnectivityService.checkInternet()) {
      return fromCache();
    }

    try {
      final response = await _retryRequest(() => http.get(freshUri(uri)));
      final data = safeJsonDecode(response.body);

      if (data["status"] == true && data["data"] is List) {
        final list = List<dynamic>.from(data["data"]);
        await writeCache(list);
        return list;
      }
    } catch (_) {
      // fall through to the cache
    }

    return fromCache();
  }

  /// Reads a list stored with LocalStorageService.save().
  static List<dynamic> _cachedList(String key) {
    final cached = LocalStorageService.get(key);
    return cached is List ? List<dynamic>.from(cached) : <dynamic>[];
  }

  static Future<List<dynamic>> fetchServices({
    String? search,
    String? state,
    String? lga,
    String? rating,
    String? category,
  }) {
    return _fetchListWithCache(
      uri: Uri.parse("$baseUrl/services.php").replace(
        queryParameters: {
          if (search != null && search.isNotEmpty) "search": search,
          if (state != null && state.isNotEmpty) "state": state,
          if (lga != null && lga.isNotEmpty) "lga": lga,
          if (rating != null && rating.isNotEmpty) "rating": rating,
          if (category != null && category.isNotEmpty) "category": category,
        },
      ),
      readCache: LocalStorageService.getServices,
      writeCache: LocalStorageService.saveServices,
      emptyError: "No offline services found",
    );
  }

  static Future<List<StateModel>> fetchStates() async {
    final list = await _fetchListWithCache(
      uri: Uri.parse("$baseUrl/states.php"),
      readCache: LocalStorageService.getStates,
      writeCache: LocalStorageService.saveStates,
    );
    return list
        .map<StateModel>((e) => StateModel.fromJson(Map<String, dynamic>.from(e)))
        .toList();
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
        () => http.get(freshUri(Uri.parse(url)),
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
  }) {
    return _fetchListWithCache(
      uri: Uri.parse("$baseUrl/services-nearby.php?lat=$lat&lng=$lng"),
      readCache: LocalStorageService.getNearbyServices,
      writeCache: LocalStorageService.saveNearbyServices,
      emptyError: "No offline nearby services found",
    );
  }

  static Future<List<dynamic>> fetchRecommended() {
    return _fetchListWithCache(
      uri: Uri.parse("$baseUrl/services-recommended.php"),
      readCache: LocalStorageService.getRecommendedServices,
      writeCache: LocalStorageService.saveRecommendedServices,
      emptyError: "No offline recommended services found",
    );
  }

  static Future<Map<String, dynamic>> fetchServiceDetails(
    int id, {
    bool asAgent = false,
  }) async {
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

      // The registering agent may preview a business before approval.
      final agentToken = asAgent ? await AuthService.getToken() : null;

      final response = await _retryRequest(
        () => http.get(
          freshUri(uri),
          headers: {
            if (agentToken != null) "X-Agent-Token": agentToken,
          },
        ),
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
    SyncService.clearAuthExpired();
    await AuthService.saveUser(user);

    return user;
  }

  /// Forgot password, step 1: e-mails a 6-digit code. Returns the message.
  static Future<String> requestPasswordReset(String email) async {
    final response = await _retryRequest(() => http.post(
          Uri.parse("$authBaseUrl/forgot_password.php"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"email": email}),
        ));
    final data = safeJsonDecode(response.body);
    if (data["status"] != true) {
      throw Exception(data["message"] ?? "The reset code could not be sent.");
    }
    return (data["message"] ?? "A reset code has been sent.").toString();
  }

  /// Forgot password, step 2: sets the new password with the e-mailed code.
  static Future<String> resetPassword(
      String email, String code, String password) async {
    final response = await _retryRequest(() => http.post(
          Uri.parse("$authBaseUrl/reset_password.php"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode(
              {"email": email, "code": code, "password": password}),
        ));
    final data = safeJsonDecode(response.body);
    if (data["status"] != true) {
      throw Exception(data["message"] ?? "The password could not be changed.");
    }
    return (data["message"] ?? "Your password has been changed.").toString();
  }

  /// Bookings made by the logged-in user, newest first.
  static Future<Map<String, dynamic>> fetchMyBookings({int page = 1, int perPage = 20}) async {
    final token = await AuthService.getToken();
    final response = await _retryRequest(() => http.post(
          Uri.parse("$apiRoot/user/my_bookings.php"),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode({"token": token, "page": page, "per_page": perPage}),
        ));
    final data = safeJsonDecode(response.body);
    if (data["status"] != true || data["data"] is! Map) {
      throw Exception(data["message"] ?? "Your bookings could not be loaded.");
    }
    return Map<String, dynamic>.from(data["data"]);
  }

  static Future<void> register(
    String name,
    String email,
    String password,
  ) async {
    final response = await _retryRequest(() => http.post(
          Uri.parse("$apiRoot/auth/register.php"),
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

  static Future<List<dynamic>> fetchCategories() {
    return _fetchListWithCache(
      uri: Uri.parse("$baseUrl/service-categories.php"),
      readCache: LocalStorageService.getCategories,
      writeCache: LocalStorageService.saveCategories,
    );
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
    final response = await _retryRequestAllowingErrors(() => http.post(
          Uri.parse(
            "$apiRoot/user/update_profile.php",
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
    final response = await _retryRequestAllowingErrors(() => http.post(
          Uri.parse("$apiRoot/user/change_password.php"),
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
            "$apiRoot/user/get_profile.php",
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
          "$apiRoot/user/upload_profile_image.php",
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
    int serviceId, {
    String? checkIn,
    String? checkOut,
    bool asAgent = false,
  }) async {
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

      final agentToken = asAgent ? await AuthService.getToken() : null;

      final response = await _retryRequest(
        () => http.post(
          Uri.parse(
            "$apiRoot/services/get_room_categories.php",
          ),
          headers: {
            "Content-Type": "application/json",
          },
          body: jsonEncode({
            "service_id": serviceId,
            if (agentToken != null) "agent_token": agentToken,
            if (checkIn != null) "check_in": checkIn,
            if (checkOut != null) "check_out": checkOut,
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

  static Future<List<dynamic>> fetchPaymentGateways() {
    return _fetchListWithCache(
      uri: Uri.parse("$apiRoot/payments/get_gateways.php"),
      readCache: () => _cachedList("payment_gateways"),
      writeCache: (data) => LocalStorageService.save("payment_gateways", data),
      emptyError: "Payment methods could not be loaded. Check your connection and try again.",
    );
  }

  static Future<Map<String, dynamic>> getQuestionnaire(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      final serverId = online ? await serverServiceId(serviceId) : null;

      /// =====================================================
      /// OFFLINE FIRST (or business still waiting to sync)
      /// =====================================================

      if (!online || serverId == null) {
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
            "service_id": serverId,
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

  /// =====================================================
  /// OFFLINE SERVICE IDS
  /// A business registered offline gets a temporary ID (a millisecond
  /// timestamp, or "temp_…"). Until it has synced, the server does not know
  /// that ID, so anything done to the business must wait in the sync queue.
  /// =====================================================

  static bool isOfflineServiceId(dynamic id) {
    final text = id?.toString().trim() ?? "";
    if (text.isEmpty) return false;
    if (text.startsWith("temp_")) return true;
    final n = int.tryParse(text);
    if (n != null && n > 100000000000) return true; // timestamp, not a DB id
    return LocalStorageService.getPendingQueue().any((e) =>
        e["type"] == "create_service" &&
        e["payload"]?["offline_service_id"]?.toString() == text);
  }

  /// The server's ID for a business, or null while it is still waiting to sync.
  static Future<int?> serverServiceId(dynamic id) async {
    final text = id?.toString().trim() ?? "";
    if (text.isEmpty) return null;
    final mappings = await LocalStorageService.getServiceIdMappings();
    final mapped = mappings[text];
    if (mapped != null) return int.tryParse(mapped.toString());
    if (isOfflineServiceId(text)) return null;
    final n = int.tryParse(text);
    return (n != null && n > 0) ? n : null;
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

    /// BUSINESS NOT SYNCED YET – the answer waits in the queue
    final serverId = await serverServiceId(payload["service_id"]);
    if (serverId == null) {
      if (skipOfflineQueue) throw Exception("SERVICE NOT YET SYNCED");
      await SyncService.queueAnswer(payload);
      return;
    }
    payload = {...payload, "service_id": serverId};

    final token = await AuthService.getToken();

    try {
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
    } catch (e) {
      // A dropped connection must never lose an answer: keep it on the
      // phone and send it with the next sync. Expired logins still surface.
      if (skipOfflineQueue ||
          (e is ApiHttpException && e.errorCode == "AUTH_EXPIRED")) {
        rethrow;
      }
      await SyncService.queueAnswer(payload);
    }
  }

  /// =====================================================
  /// OFFLINE RATING (worked out on the phone from the answers)
  /// =====================================================

  static String _localRatingKey(dynamic serviceId) =>
      "local_rating_${serviceId.toString()}";

  /// Same rule as the server: choice answers score their option, multi-choice
  /// answers add up their ticked options (max 5), text answers score 0, and the
  /// rating is the average rounded to one decimal place.
  static double? calculateLocalRating(List<Map<String, dynamic>> questions) {
    final scores = <double>[];
    for (final q in questions) {
      final saved = q["saved_answer"];
      if (saved is! Map) continue;
      scores.add(scoreForAnswer(q, Map<String, dynamic>.from(saved)));
    }
    if (scores.isEmpty) return null;
    final avg = scores.reduce((a, b) => a + b) / scores.length;
    return (avg * 10).round() / 10;
  }

  static double scoreForAnswer(
    Map<String, dynamic> question,
    Map<String, dynamic> saved,
  ) {
    final options = (question["options"] as List?) ?? const [];
    double optionScore(dynamic id) {
      for (final o in options) {
        if (o is Map && o["id"].toString() == id.toString()) {
          return double.tryParse(o["score"]?.toString() ?? "") ?? 0;
        }
      }
      return 0;
    }

    final ids = saved["selected_option_ids"];
    if (ids is List) {
      final total = ids.fold<double>(0, (sum, id) => sum + optionScore(id));
      return total > 5 ? 5 : total;
    }
    if (saved["selected_option_id"] != null) {
      return optionScore(saved["selected_option_id"]);
    }
    return 0;
  }

  static Future<void> saveLocalRating(dynamic serviceId, double rating) async {
    await LocalStorageService.save(_localRatingKey(serviceId), rating);
  }

  static double? getLocalRating(dynamic serviceId) {
    final v = LocalStorageService.get(_localRatingKey(serviceId));
    return v == null ? null : double.tryParse(v.toString());
  }

  static Future<Map<String, dynamic>> submitQuestionnaire(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      final serverId = online ? await serverServiceId(serviceId) : null;

      /// =============================================
      /// OFFLINE MODE (or business still waiting to sync)
      /// =============================================

      if (!online || serverId == null) {
        final alreadyQueued = LocalStorageService.getPendingQueue().any((e) =>
            e["type"] == "submit_questionnaire" &&
            e["payload"]?["service_id"]?.toString() == serviceId.toString());

        if (alreadyQueued) {
          return {
            "status": true,
            "offline": true,
            "queued": true,
            "message": "Questionnaire saved and will sync automatically",
          };
        }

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
            "service_id": serverId,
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
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> getBillingSummary(
    int serviceId,
  ) async {
    try {
      final online = await ConnectivityService.checkInternet();

      final serverId = online ? await serverServiceId(serviceId) : null;

      /// ============================================
      /// OFFLINE MODE (or business still waiting to sync)
      /// ============================================

      if (!online || serverId == null) {
        /// BILLING LAST RECEIVED FROM THE SERVER
        final cached = LocalStorageService.getBilling(
          serviceId,
        );

        if (cached != null && cached["offline"] != true) {
          return cached;
        }

        /// OFFLINE ESTIMATE – rebuilt each time so a rating added later is used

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
            "service_id": serverId,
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
      // Keeps the server's error_code (VALIDATION, EMAIL_IN_USE, …) so sync
      // can tell a rejection from a network problem.
      throw ApiHttpException(response.statusCode, response.body);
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

  /// Starts a room booking. The server prices the stay, checks availability
  /// and holds the room; the app never sends an amount.
  /// Returns the full server response: {status, message, data:{url, booking_reference, amount, quote, ...}}
  static Future<Map<String, dynamic>> createPayment({
    required String gateway,
    required int serviceId,
    required int roomCategoryId,
    required String checkIn,
    required String checkOut,
    required int guests,
    int rooms = 1,
    String? guestName,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) {
      return {"status": false, "message": "Please log in to book a room."};
    }

    final response = await http
        .post(
          Uri.parse("$apiRoot/payments/create_payment.php"),
          headers: {
            "Content-Type": "application/json",
            "Authorization": "Bearer $token",
          },
          body: jsonEncode({
            "token": token,
            "gateway": gateway,
            "service_id": serviceId,
            "room_category_id": roomCategoryId,
            "check_in": checkIn,
            "check_out": checkOut,
            "guests": guests,
            "rooms": rooms,
            if (guestName != null && guestName.trim().isNotEmpty) "guest_name": guestName.trim(),
          }),
        )
        .timeout(const Duration(seconds: 30));

    // Not retried: a retry could hold the room twice.
    return _bodyMap(response);
  }

  /// Asks the server to verify the payment with the gateway.
  /// data.state is "confirmed", "pending" or "failed".
  static Future<Map<String, dynamic>> verifyPayment({
    required String bookingReference,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) {
      return {"status": false, "message": "Please log in again."};
    }

    final response = await _retryRequestAllowingErrors(() => http.post(
          Uri.parse("$apiRoot/payments/verify_payment.php"),
          headers: {
            "Content-Type": "application/json",
            "Authorization": "Bearer $token",
          },
          body: jsonEncode({
            "token": token,
            "booking_reference": bookingReference,
          }),
        ));

    return _bodyMap(response);
  }

  /// Like _retryRequest but returns 4xx responses (they carry a useful
  /// message) and only retries network errors and 5xx.
  static Future<http.Response> _retryRequestAllowingErrors(
    Future<http.Response> Function() requestFunc, {
    int maxAttempts = 3,
  }) async {
    for (var attempt = 1;; attempt++) {
      try {
        final response = await requestFunc().timeout(const Duration(seconds: 25));
        if (response.statusCode < 500 || attempt >= maxAttempts) {
          return response;
        }
      } catch (e) {
        if (attempt >= maxAttempts) rethrow;
      }
      await Future.delayed(Duration(seconds: 2 * attempt));
    }
  }

  static Future<void> uploadServiceImages({
    required int serviceId,
    required List<File> images,
    bool skipOfflineQueue = false,
  }) async {
    final online = await ConnectivityService.checkInternet();

    final serverId = online ? await serverServiceId(serviceId) : null;

    /// OFFLINE (or business still waiting to sync)
    if ((!online || serverId == null) && !skipOfflineQueue) {
      await SyncService.queueImageUpload(
        serviceId: serviceId,
        imagePaths: images.map((e) => e.path).toList(),
      );

      return;
    }

    if (serverId == null) throw Exception("SERVICE NOT YET SYNCED");

    final token = await AuthService.getToken();

    var request = http.MultipartRequest(
      'POST',
      Uri.parse(
        "${agentBaseUrl}upload_service_images.php",
      ),
    );

    request.fields['token'] = token ?? "";

    request.fields['service_id'] = serverId.toString();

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
        () => http.get(freshUri(Uri.parse(
            "${agentBaseUrl}get_dynamic_fields.php?category_id=$categoryId",
          )),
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

      if (existing != null && existing["offline"] != true) {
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
          offlineService ??
          LocalStorageService.getServiceDetails(serviceId) ??
          _findInDashboardCache(serviceId);

      if (service == null) {
        throw Exception(
          "Billing for this business is not saved on this phone yet. "
          "Please connect to the internet once to load it.",
        );
      }

      /// ============================================
      /// EXTRACT DATA
      /// ============================================

      final businessName =
          service["business_name"] ?? service["hotel_name"] ?? "Unnamed business";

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

      /// RATING WORKED OUT ON THE PHONE FROM THE QUESTIONNAIRE
      if (rating <= 0) {
        rating = getLocalRating(serviceId) ??
            getLocalRating(service["offline_service_id"] ?? service["id"]) ??
            0;
      }

      /// ============================================
      /// FALLBACK STAR CATEGORY
      /// ============================================

      int star = 1;

      if (rating > 0) {
        star = rating.round();
      }

      /// MANUAL STAR CATEGORY (only when no rating is known)
      if (rating <= 0 && service["star_category"] != null) {
        star = int.tryParse(
              service["star_category"].toString(),
            ) ??
            star;
      }

      /// SAFETY
      if (star <= 0) {
        star = 1;
      }

      if (rating <= 0) {
        rating = star.toDouble();
      }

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
          "The fee list is not saved on this phone yet. "
          "Please connect to the internet once so billing can be shown offline.",
        );
      }

      // Same rule as the server: "price" when set, otherwise "fee_amount".
      final amount = rateChartFee(rate);

      /// ============================================
      /// GENERATE OFFLINE INVOICE
      /// ============================================

      final now = DateTime.now();

      final invoice = existing?["reference_id"]?.toString() ??
          service["reference_id"]?.toString() ??
          "OFFLINE-$serviceId-${now.millisecondsSinceEpoch}";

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
      rethrow;
    }
  }

  /// A service from the cached agent dashboard (works for services that were
  /// registered online or have already synced).
  static Map<String, dynamic>? _findInDashboardCache(int serviceId) {
    final history = LocalStorageService.getDashboard()?["history"];
    if (history is! List) return null;
    for (final item in history) {
      if (item is Map && item["id"]?.toString() == serviceId.toString()) {
        return Map<String, dynamic>.from(item);
      }
    }
    return null;
  }

  static Future<List<dynamic>> fetchRateChart() {
    return _fetchListWithCache(
      uri: Uri.parse("$baseUrl/get_rate_chart.php"),
      readCache: LocalStorageService.getRateChart,
      writeCache: LocalStorageService.saveRateChart,
    );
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
      final token = await AuthService.getToken();

      final response = await http
          .post(
            Uri.parse(
              "${agentBaseUrl}delete_service.php",
            ),
            headers: {
              "Content-Type": "application/json",
            },
            body: jsonEncode({
              "token": token,
              "service_id": serviceId.toString(),
            }),
          )
          .timeout(const Duration(seconds: 20));

      final data = _bodyMap(response);

      if (data["status"] != true) {
        throw Exception(
          data["message"] ?? "Delete failed",
        );
      }
    } catch (e) {
      rethrow;
    }
  }

/// =====================================================================
/// VALIDATE ABSSIN / CUSTOMER
/// =====================================================================

static Future<Map<String, dynamic>> validateAbssin({
  required String customerId,
  int? stateId,
}) async {
  final token = await AuthService.getToken();

  if (token == null || token.isEmpty) {
    throw Exception("Authentication token is missing.");
  }

  final response = await _retryRequest(
    () => http.post(
      Uri.parse(
        "$apiRoot/edric_validate_customer.php",
      ),
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: jsonEncode({
        "token": token,
        "customerId": customerId,
        if (stateId != null) "state_id": stateId,
      }),
    ),
  );

  final data = safeJsonDecode(response.body);

  if (response.statusCode < 200 || response.statusCode >= 300) {
    throw Exception(
      data["message"]?.toString() ??
          "Customer validation request failed.",
    );
  }

  if (data["success"] != true) {
    throw Exception(
      data["message"]?.toString() ??
          "ABSSIN verification failed.",
    );
  }

  return Map<String, dynamic>.from(data);
}

/// =====================================================================
/// CREATE INDIVIDUAL TAXPAYER / ABSSIN
/// =====================================================================

static Future<Map<String, dynamic>>
    createIndividualTaxpayer({
  required String indvTitle,
  required String firstName,
  required String middleName,
  required String surname,
  required String birthDate,
  required String email,
  required String gender,
  required String occupation,
  String nin = "",
  required String nationality,
  required String stateOfOrigin,
  required String stateOfResidence,
  required String maritalStatus,
  required String houseNo,
  required String street,
  required String city,
  required String lgaOfOrigin,
  required String lgaOfResidence,
  required String phoneNumber,
  required String photo,
}) async {
  final token = await AuthService.getToken();

  if (token == null || token.isEmpty) {
    throw Exception("Authentication token is missing.");
  }

  final response = await _retryRequest(
    () => http.post(
      Uri.parse(
        "$apiRoot/edric_create_individual.php",
      ),
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: jsonEncode({
        "token": token,
        "indv_title": indvTitle,
        "first_name": firstName,
        "middle_name": middleName,
        "surname": surname,
        "birth_date": birthDate,
        "email": email,
        "gender": gender,
        "occupation": occupation,
        "nin": nin,
        "nationality": nationality,
        "state_of_origin": stateOfOrigin,
        "state_of_residence": stateOfResidence,
        "marital_status": maritalStatus,
        "house_no": houseNo,
        "street": street,
        "city": city,
        "lga_of_origin": lgaOfOrigin,
        "lga_of_residence": lgaOfResidence,
        "phone_number": phoneNumber,
        "photo": photo,
      }),
    ),
  );

  final data = safeJsonDecode(response.body);

  if (response.statusCode < 200 ||
      response.statusCode >= 300) {
    throw Exception(
      data["message"]?.toString() ??
          "Failed to create individual taxpayer.",
    );
  }

  if (data["success"] != true) {
    throw Exception(
      data["message"]?.toString() ??
          "Failed to create individual taxpayer.",
    );
  }

  return Map<String, dynamic>.from(data);
}

/// =====================================================================
/// CREATE NON-INDIVIDUAL TAXPAYER / ABSSIN
/// =====================================================================

static Future<Map<String, dynamic>>
    createNonIndividualTaxpayer({
  required String companyName,
  String companyTin = "",
  required String rcNo,
  required String category,
  required String email,
  required String city,
  required String typeOfOrganisation,
  required String sector,
  required String phoneNo,
  required String houseNo,
  required String street,
  required String lga,
  required String state,
  required String taxOffice,
  required int cdnCategoryId,
}) async {
  final token = await AuthService.getToken();

  if (token == null || token.isEmpty) {
    throw Exception("Authentication token is missing.");
  }

  final response = await _retryRequest(
    () => http.post(
      Uri.parse(
        "$apiRoot/edric_create_non_individual.php",
      ),
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
      },
      body: jsonEncode({
        "token": token,
        "coy_name": companyName,
        "companytin": companyTin,
        "rcno": rcNo,
        "category": category,
        "e_mail": email,
        "city": city,
        "type_of_organisation":
            typeOfOrganisation,
        "sector": sector,
        "phone_no": phoneNo,
        "house_no": houseNo,
        "street": street,
        "lga": lga,
        "state": state,
        "tax_office": taxOffice,
        "cdn_category_id": cdnCategoryId,
      }),
    ),
  );

  final data = safeJsonDecode(response.body);

  if (response.statusCode < 200 ||
      response.statusCode >= 300) {
    throw Exception(
      data["message"]?.toString() ??
          "Failed to create non-individual taxpayer.",
    );
  }

  if (data["success"] != true) {
    throw Exception(
      data["message"]?.toString() ??
          "Failed to create non-individual taxpayer.",
    );
  }

  return Map<String, dynamic>.from(data);
}

}