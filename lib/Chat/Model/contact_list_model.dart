class ContactListModelOnlineOffline {
  final String userId;
  final String name;
  final String guid;
  final String? appName;
  final bool isOnline;

  ContactListModelOnlineOffline({
    required this.userId,
    required this.name,
    required this.guid,
    this.appName,
    this.isOnline = false,
  });

  /// Hub sends "True"/"False" as strings, sometimes maybe real bools or 1/0.
  static bool parseBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    return v?.toString().toLowerCase() == 'true';
  }

  factory ContactListModelOnlineOffline.fromJson(Map<String, dynamic> json) {
    return ContactListModelOnlineOffline(
      userId: json['UserId']?.toString() ?? '',
      name: json['Name']?.toString() ?? '',
      guid: json['GUID']?.toString() ?? '',
      appName: json['AppName']?.toString(),
      isOnline: parseBool(json['IsOnline']),
    );
  }

  ContactListModelOnlineOffline copyWith({bool? isOnline}) =>
      ContactListModelOnlineOffline(
        userId: userId,
        name: name,
        guid: guid,
        appName: appName,
        isOnline: isOnline ?? this.isOnline,
      );

  // DB map (no isOnline)
  Map<String, dynamic> toMap() => {
    'userId': userId,
    'name': name,
    'guid': guid,
    'appName': appName,
  };

  factory ContactListModelOnlineOffline.fromMap(Map<String, dynamic> map) {
    return ContactListModelOnlineOffline(
      userId: map['userId'] as String,
      name: map['name'] as String,
      guid: map['guid'] as String,
      appName: map['appName'] as String?,
    );
  }
}
