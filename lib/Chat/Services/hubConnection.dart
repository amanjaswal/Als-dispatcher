import 'package:get/get.dart';

import 'verifytoken.dart';

class HubConnection extends GetxController {
  RxString authId = "".obs;
  RxString publicKey = "".obs;
  RxString privateKey = "".obs;
  RxString emailAddress = "".obs;
  String finalEncryptedMsg = "";
  String userAuth = "";

  getAuthKey({force = false}) async {
    loginProvider.getChatSignInLocalData().then((onValue) {
      print(loginProvider.chatLoginModal?.value.privatekey);
      authId.value = loginProvider.chatLoginModal?.value.authid ?? "";
      publicKey.value = loginProvider.chatLoginModal?.value.publickey ?? "";
      privateKey.value = loginProvider.chatLoginModal?.value.privatekey ?? "";

      setUpHubConnection(force: force);
    });
  }

  setUpHubConnection({force = false}) async {
    bool verifyToken = await AuthHelper.logoutUser();
    if (verifyToken) {
      final url = Uri.parse("$HUB_URL/hubs/chatHub")
          .replace(
            queryParameters: {
              'usertype': "1",
              'ftoken': fcmToken,
              'loginfrom': 'Mobile',
              'version': localVersion,
            },
          )
          .toString();

      signalRModel.startHubConnection(url, force: force);
    }
  }
}
