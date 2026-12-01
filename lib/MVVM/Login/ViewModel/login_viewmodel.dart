
import 'package:alsdispatcher/MVVM/Login/Model/login_model.dart';
import 'package:alsdispatcher/Service/api_Services.dart';
import 'package:alsdispatcher/Service/app_Config.dart';
import 'package:alsdispatcher/Service/auth_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// API Service Provider
final apiServiceProvider = Provider<ApiService>((ref) {
  return ApiService();
});

// Repository Provider
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.read(apiServiceProvider));
});

// Login ViewModel
final loginViewModelProvider =
    NotifierProvider<LoginViewModel, AsyncValue<dynamic>>(
  LoginViewModel.new,
);

class LoginViewModel extends Notifier<AsyncValue<dynamic>> {
  late AuthRepository _repository;

  @override
  AsyncValue<dynamic> build() {
    _repository = ref.read(authRepositoryProvider);
    return const AsyncData(null);
  }

  Future<LoginResponseModel?> login({
    required String loginName,
    required String password,
  }) async {
    state = const AsyncLoading();

    try {
      final Map<String, dynamic> params = {
        ApiParams.loginName.name: loginName,
        ApiParams.password.name: password,
        ApiParams.fcmToken.name: '',
        ApiParams.appVersion.name: '',
      };

      final response = await _repository.login(params);

      state = AsyncData(response);

      return response;
    } catch (e, stackTrace) {
      state = AsyncError(e, stackTrace);
      return null;
    }
  }
}
