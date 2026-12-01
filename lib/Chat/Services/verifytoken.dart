import 'dart:convert';

import 'package:als_dispatch/Initialised%20Getx%20Controller.dart';
import 'package:als_dispatch/constants/constant.dart';
import 'package:flutter/foundation.dart';
import 'package:crypto/crypto.dart';

class JWTUtils {
  static const String secretKey = "73AE92E6113F4369A713A94C5A9C6B15";

  /// Decode JWT payload and verify signature
  static String decodeAndVerifyJWT(String jwt) {
    try {
      jwt = jwt.trim();
      if (jwt.startsWith("Bearer ")) jwt = jwt.substring(7);

      final parts = jwt.split('.');
      if (parts.length != 3) return "invalid_token";

      final header = parts[0];
      final payload = parts[1];
      final signature = parts[2];

      final recreatedSignature = hMacSha256("$header.$payload", secretKey);

      if (recreatedSignature != signature) return "invalid_signature";

      final payloadDecoded = utf8.decode(
        base64Url.decode(base64Url.normalize(payload)),
      );
      final Map<String, dynamic> payloadJson = jsonDecode(payloadDecoded);

      return const JsonEncoder.withIndent('  ').convert(payloadJson);
    } catch (e) {
      if (kDebugMode) {
        print("Error decoding or verifying JWT: $e");
      }
      return "error";
    }
  }

  /// HMAC-SHA256 calculation
  static String hMacSha256(String data, String secret) {
    final key = utf8.encode(secret);
    final bytes = utf8.encode(data);
    final hmacSha256 = Hmac(sha256, key);
    final digest = hmacSha256.convert(bytes);
    return base64Url.encode(digest.bytes).replaceAll('=', '');
  }

  /// Check if JWT token is expired (UTC-safe)
  static bool isTokenExpired(String jwt) {
    try {
      jwt = jwt.trim();
      if (jwt.startsWith("Bearer ")) jwt = jwt.substring(7);

      final parts = jwt.split('.');
      if (parts.length != 3) return true;

      final payloadDecoded = utf8.decode(
        base64Url.decode(base64Url.normalize(parts[1])),
      );
      final Map<String, dynamic> payloadJson = jsonDecode(payloadDecoded);

      if (!payloadJson.containsKey('exp')) return false;

      final expiry = DateTime.fromMillisecondsSinceEpoch(
        payloadJson['exp'] * 1000,
      ).toUtc();
      final now = DateTime.now().toUtc();

      return now.isAfter(expiry);
    } catch (e) {
      if (kDebugMode) {
        print("Error decoding JWT: $e");
      }
      return true;
    }
  }
}

class AuthHelper {
  /// Logout user logic
  static Future<bool> logoutUser() async {
    final token = loginProvider.token.value;

    if (token.isEmpty) {
      return false;
    }

    // First validate JWT structure/signature
    final decodedPayload = JWTUtils.decodeAndVerifyJWT(token);

    if (decodedPayload == "invalid_token" ||
        decodedPayload == "invalid_signature" ||
        decodedPayload == "error") {
      clearData();
      return false;
    }

    // Check token expiration
    final isExpired = JWTUtils.isTokenExpired(token);

    if (isExpired) {
      print("JWT Token is expired");

      // If you want to refresh token:
      // final refreshed = await refreshTokenApi();
      // if (refreshed) {
      //   return true;
      // }

      clearData();
      return false;
    }

    // Token is valid and not expired
    print("JWT Token is valid and not expired");

    return true;
  }
}
