
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class CommonStorageManager {
  CommonStorageManager._();

  static final CommonStorageManager instance =
      CommonStorageManager._();

  late SharedPreferences _preferences;

  Future<void> init() async {
    _preferences = await SharedPreferences.getInstance();
  }

  // Save any object as JSON
 Future<bool> saveObject<T>(
  String key, {
  T? object,
  Map<String, dynamic> Function(T)? toJson,
}) async {
  if (object == null || toJson == null) {
    return false;
  }

  try {
    final jsonString = jsonEncode(toJson(object));
    return await _preferences.setString(key, jsonString);
  } catch (e) {
    return false;
  }
}

  // Get any object from JSON
  T? getObject<T>(
    String key,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    final jsonString = _preferences.getString(key);

    if (jsonString == null) return null;

    try {
      final Map<String, dynamic> json =
          jsonDecode(jsonString);

      return fromJson(json);
    } catch (e) {
      return null;
    }
  }

  // Save simple values
  Future<bool> saveString(String key, String value) async {
    return await _preferences.setString(key, value);
  }

  Future<bool> saveInt(String key, int value) async {
    return await _preferences.setInt(key, value);
  }

  Future<bool> saveBool(String key, bool value) async {
    return await _preferences.setBool(key, value);
  }

  // Get simple values
  String? getString(String key) {
    return _preferences.getString(key);
  }

  int? getInt(String key) {
    return _preferences.getInt(key);
  }

  bool? getBool(String key) {
    return _preferences.getBool(key);
  }

  // Remove single value
  Future<bool> remove(String key) async {
    return await _preferences.remove(key);
  }

  // Clear all stored values
  Future<bool> clearAll() async {
    return await _preferences.clear();
  }
}
