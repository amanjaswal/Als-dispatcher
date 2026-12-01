



enum Environment {
  live,
  dev,
  local,
}

class AppConfig {
  AppConfig._();

  static const Environment environment = Environment.local;

  static String get baseUrl {
    switch (environment) {
      case Environment.live:
        return 'https://api.yourdomain.com/';

      case Environment.dev:
        return 'https://dev_dispatchapi.alsrealtime.com/api';

      case Environment.local:
        return 'http://192.168.0.10:9024/api/';
    }
  }
}



class ApiConstants {
  ApiConstants._();
  static const String login = 'MobileAuth/MobileLogin';
  static const String logout = 'api/logout';
}


enum ApiParams {
  loginName,
  password,
  fcmToken,
  appVersion,

  // Add other API parameters here
}
