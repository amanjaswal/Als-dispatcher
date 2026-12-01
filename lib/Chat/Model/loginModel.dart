import 'contactList.dart';

class ChatLoginModel {
  String? authid;
  String? companyId;
  String? logisticId;
  String? publickey;
  String? privatekey;
  String? userTypeId;
  String? userName;
  String? signature;
  List<ContactListModelItem>? contaclist;
  List<dynamic>? grouplistist;

  ChatLoginModel({
    this.authid,
    this.companyId,
    this.logisticId,
    this.publickey,
    this.privatekey,
    this.userTypeId,
    this.userName,
    this.contaclist,
    this.grouplistist,
    this.signature,
  });

  factory ChatLoginModel.fromJson(Map<String, dynamic> json) => ChatLoginModel(
    authid: json["Authid"],
    companyId: json["CompanyId"],
    logisticId: json["LogisticId"],
    publickey: json["Publickey"],
    privatekey: json["Privatekey"],
    userTypeId: json["UserTypeId"],
    userName: json["UserName"],
    signature: json["Signature"],
    contaclist: json["Contaclist"] == null
        ? []
        : List<ContactListModelItem>.from(
            json["Contaclist"]!.map((x) => ContactListModelItem.fromJson(x)),
          ),
    grouplistist: json["Grouplistist"] == null
        ? []
        : List<dynamic>.from(json["Grouplistist"]!.map((x) => x)),
  );

  Map<String, dynamic> toJson() => {
    "Authid": authid,
    "CompanyId": companyId,
    "LogisticId": logisticId,
    "Publickey": publickey,
    "Privatekey": privatekey,
    "UserTypeId": userTypeId,
    "UserName": userName,
    "Signature": signature,
    "Contaclist": contaclist == null
        ? []
        : List<dynamic>.from(contaclist!.map((x) => x.toJson())),
    "Grouplistist": grouplistist == null
        ? []
        : List<dynamic>.from(grouplistist!.map((x) => x)),
  };
}
