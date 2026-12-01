
import 'package:alsdispatcher/MVVM/Login/Model/login_model.dart';
import 'package:alsdispatcher/Service/api_Services.dart';
import 'package:alsdispatcher/Service/app_Config.dart';

class AuthRepository {
  final ApiService apiService;

  AuthRepository(this.apiService);

  Future<LoginResponseModel> login(Map<String, dynamic> model) async {
    final response = await apiService.post(
      ApiConstants.login,
      data: model,
    );

    return LoginResponseModel.fromJson(response.data);
  }
}
