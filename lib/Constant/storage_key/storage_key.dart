import 'package:alsdispatcher/MVVM/Login/Model/login_model.dart';
import 'package:alsdispatcher/session_manager/session_manager.dart';

enum StorageKeys {
  loginResponse,
  driverDetails,
  companyDetails,
  appSettings,
  accessToken,
}


final LoginModel? loginData =
    CommonStorageManager.instance.getObject<LoginModel>(
  StorageKeys.loginResponse.name,
  (json) => LoginModel.fromJson(json),
);