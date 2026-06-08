// ignore_for_file: empty_catches

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  /// =====================================================
  /// STORAGE KEYS
  /// =====================================================

  static const String tokenKey =
      "auth_token";

  static const String userKey =
      "auth_user";

  static const String loginTimeKey =
      "login_time";

  /// =====================================================
  /// SAVE TOKEN
  /// =====================================================

  static Future<void> saveToken(
    String token,
  ) async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      await prefs.setString(
        tokenKey,
        token,
      );
    } catch (e) {
    }
  }

  /// =====================================================
  /// GET TOKEN
  /// =====================================================

  static Future<String?> getToken() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      final token =
          prefs.getString(
        tokenKey,
      );

      if (token == null ||
          token.trim().isEmpty) {
        return null;
      }

      return token;
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// SAVE USER
  /// =====================================================

  static Future<void> saveUser(
    Map<String, dynamic> user,
  ) async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      final cleanedUser = {
        ...user,
        "cached_at":
            DateTime.now()
                .toIso8601String(),
      };

      await prefs.setString(
        userKey,
        jsonEncode(
          cleanedUser,
        ),
      );

      await prefs.setString(
        loginTimeKey,
        DateTime.now()
            .toIso8601String(),
      );
    } catch (e) {
    }
  }

  /// =====================================================
  /// GET USER
  /// =====================================================

  static Future<Map<String, dynamic>?>
      getUser() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      final userString =
          prefs.getString(
        userKey,
      );

      if (userString == null ||
          userString.isEmpty) {
        return null;
      }

      final decoded =
          jsonDecode(userString);

      if (decoded is! Map) {
        return null;
      }

      return Map<String, dynamic>.from(
        decoded,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// GET USER ID
  /// =====================================================

  static Future<int?> getUserId() async {
    try {
      final user =
          await getUser();

      if (user == null) {
        return null;
      }

      return int.tryParse(
        user["id"]
            .toString(),
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// CHECK LOGIN
  /// =====================================================

  static Future<bool> isLoggedIn() async {
    try {
      final token =
          await getToken();

      final user =
          await getUser();

      return token != null &&
          token.isNotEmpty &&
          user != null;
    } catch (e) {

      return false;
    }
  }

  /// =====================================================
  /// CHECK AGENT
  /// =====================================================

  static Future<bool> isAgent() async {
    try {
      final user =
          await getUser();

      if (user == null) {
        return false;
      }

      final role =
          int.tryParse(
                user["role"]
                    .toString(),
              ) ??
              0;

      return role == 3;
    } catch (e) {

      return false;
    }
  }

  /// =====================================================
  /// CHECK REGULAR USER
  /// =====================================================

  static Future<bool>
      isRegularUser() async {
    try {
      final user =
          await getUser();

      if (user == null) {
        return false;
      }

      final role =
          int.tryParse(
                user["role"]
                    .toString(),
              ) ??
              0;

      return role == 5;
    } catch (e) {

      return false;
    }
  }

  /// =====================================================
  /// UPDATE LOCAL USER
  /// =====================================================

  static Future<void>
      updateLocalUser({
    String? fullName,
    String? email,
    String? profileImage,
    String? phone,
  }) async {
    try {
      final user =
          await getUser();

      if (user == null) {
        return;
      }

      if (fullName != null) {
        user["full_name"] =
            fullName;
      }

      if (email != null) {
        user["email"] = email;
      }

      if (profileImage != null) {
        user["profile_image"] =
            profileImage;
      }

      if (phone != null) {
        user["phone"] = phone;
      }

      await saveUser(user);

    } catch (e) {
    }
  }

  /// =====================================================
  /// GET LOGIN TIME
  /// =====================================================

  static Future<String?>
      getLoginTime() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      return prefs.getString(
        loginTimeKey,
      );
    } catch (e) {

      return null;
    }
  }

  /// =====================================================
  /// LOGOUT
  /// =====================================================

  static Future<void> logout() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      await prefs.remove(
        tokenKey,
      );

      await prefs.remove(
        userKey,
      );

      await prefs.remove(
        loginTimeKey,
      );

    } catch (e) {
    }
  }

  /// =====================================================
  /// CLEAR ALL SESSION
  /// =====================================================

  static Future<void> clearAll() async {
    try {
      final prefs =
          await SharedPreferences.getInstance();

      await prefs.clear();

    } catch (e) {
    }
  }
}