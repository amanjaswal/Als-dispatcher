class ContactListModelItem {
  final String userId;
  final String name;
  final String guid;
  final String? appName; // optional, your old code used c.appName
  final String? contactType;
  final String? currentpublickey;
  final String? lastMessage;
  final String? lastMessageUtcTime;

  ContactListModelItem({
    required this.userId,
    required this.name,
    required this.guid,
    this.appName,
    this.contactType,
    this.currentpublickey,
    this.lastMessage,
    this.lastMessageUtcTime,
  });

  factory ContactListModelItem.fromJson(Map<String, dynamic> json) {
    return ContactListModelItem(
      userId: json['UserId']?.toString() ?? '',
      name: json['Name']?.toString() ?? '',
      guid: json['GUID']?.toString() ?? '',
      appName: json['AppName']?.toString(),
      contactType: json["ContactType"]?.toString() ?? '',
      currentpublickey: json["Currentpublickey"]?.toString() ?? '',
      lastMessage: json["LastMessage"]?.toString() ?? '',
      lastMessageUtcTime: json["LastMessageUtcTime"]?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'UserId': userId,
    'Name': name,
    'GUID': guid,
    'AppName': appName,
    'ContactType': contactType,
    "Currentpublickey": currentpublickey,
    'LastMessage': lastMessage,
    'LastMessageUtcTime': lastMessageUtcTime,
  };

  // Column names used in the DB
  Map<String, dynamic> toMap() => {
    'userId': userId,
    'name': name,
    'guid': guid,
    'appName': appName,
    'contactType': contactType,
    'currentpublickey': currentpublickey,
    'lastMessage': lastMessage,
    'lastMessageUtcTime': lastMessageUtcTime,
  };

  factory ContactListModelItem.fromMap(Map<String, dynamic> map) {
    return ContactListModelItem(
      userId: map['userId'] as String,
      name: map['name'] as String,
      guid: map['guid'] as String,
      appName: map['appName'] as String?,
      contactType: map['contactType'] as String?,
      currentpublickey: map['currentpublickey'] as String?,
      lastMessage: map['lastMessage'] as String?,
      lastMessageUtcTime: map['lastMessageUtcTime'] as String?,
    );
  }
}
