import 'contactList.dart';

class SecureLoginResponse {
  final String authId;
  final String companyId;
  final String logisticId;
  final String publicKey;
  final String privateKey;
  final String userTypeId;
  final String userName;
  final String signature;
  final List<ContactListModelItem> contactList;
  final List<dynamic> groupList;

  SecureLoginResponse({
    required this.authId,
    required this.companyId,
    required this.logisticId,
    required this.publicKey,
    required this.privateKey,
    required this.userTypeId,
    required this.userName,
    required this.signature,
    required this.contactList,
    required this.groupList,
  });

  factory SecureLoginResponse.fromJson(Map<String, dynamic> json) {
    // Server key is spelled "Contaclist" (typo) and "Grouplistist"
    final rawContacts =
        (json['Contaclist'] ?? json['Contactlist'] ?? []) as List;
    return SecureLoginResponse(
      authId: json['Authid']?.toString() ?? '',
      companyId: json['CompanyId']?.toString() ?? '',
      logisticId: json['LogisticId']?.toString() ?? '',
      publicKey: json['Publickey']?.toString() ?? '',
      privateKey: json['Privatekey']?.toString() ?? '',
      userTypeId: json['UserTypeId']?.toString() ?? '',
      userName: json['UserName']?.toString() ?? '',
      signature: json['Signature']?.toString() ?? '',
      contactList: rawContacts
          .map(
            (e) => ContactListModelItem.fromJson(
              Map<String, dynamic>.from(e as Map),
            ),
          )
          .toList(),
      groupList: (json['Grouplistist'] ?? []) as List,
    );
  }
}
