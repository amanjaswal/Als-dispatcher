
import 'package:alsdispatcher/Service/app_Config.dart';
import 'package:dio/dio.dart';

class ApiService {
  late final Dio dio;

  ApiService() {
    dio = Dio(
      BaseOptions(
        baseUrl: AppConfig.baseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );
  }

  Future<Response> post(
    String endpoint, {
    required Map<String, dynamic> data,
  }) async {
    return dio.post(endpoint, data: data);
  }
}
