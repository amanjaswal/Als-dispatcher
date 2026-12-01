
import 'package:alsdispatcher/Service/app_Config.dart';


class LoginResponseModel {
  final bool success;
  final String? message;
  final LoginModel? data;

  LoginResponseModel({
    required this.success,
    this.message,
    this.data,
  });

  factory LoginResponseModel.fromJson(Map<String, dynamic> json) {
    return LoginResponseModel(
      success: json['success'] ?? false,
      message: json['message'],
      data: json['data'] != null
          ? LoginModel.fromJson(json['data'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'success': success,
      'message': message,
      'data': data?.toJson(),
    };
  }
}

class LoginModel {
  final String logisticUserId;
  final String companyId;
  final String companyName;
  final String logisticUserName;
  final String loginName;
  final String timeZoneId;
  final String? password;
  final String? token;

  LoginModel({
    required this.logisticUserId,
    required this.companyId,
    required this.companyName,
    required this.logisticUserName,
    required this.loginName,
    required this.timeZoneId,
    required this.token,
    this.password,
  });

  factory LoginModel.fromJson(Map<String, dynamic> json) {
    return LoginModel(
      logisticUserId: json['logisticUserId']?.toString() ?? '',
      companyId: json['companyId']?.toString() ?? '',
      companyName: json['companyName'] ?? '',
      logisticUserName: json['logisticUserName'] ?? '',
      loginName: json['loginName'] ?? '',
      timeZoneId: json['timeZoneId']?.toString() ?? '',
      token: json['accessToken'] ??  '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'logisticUserId': logisticUserId,
      'companyId': companyId,
      'companyName': companyName,
      'logisticUserName': logisticUserName,
      'loginName': loginName,
      'timeZoneId': timeZoneId,
      'accessToken': token
    };
  }
}