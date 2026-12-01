class Constant {
  var SecureLoginResponse = "SecureLoginResponse";
  var GetOnlineOfflineUsers = "GetOnlineOfflineUsers";
  var SendMessageLive = "SendMessageLive";
  var ReceiveMessage = 'ReceiveMessage'; // <- your real server method name
  var SaveDispatchMessage = "SaveDispatchMessage";
  var ReceiveMessageList = "ReceiveMessageList";
  var SaveDispatchMediaMessage = "Message/SaveDispatchMediaMessage";

  String ChatDateFormat = "yyyy-MM-dd HH:mm:ss";
  String utc_time = "yyyy-MM-dd'T'HH:mm:ss'Z'";

  static const String Sender = "Sender";
  static const String SenderName = "SenderName";
  static const String Receiptent = "Receiptent";
  static const String AppNamesender = "AppNamesender";
  static const String Appnamereceiver = "Appnamereceiver";

  static const String MediaId = "MediaId";

  static const String ismedia = "ismedia";
  static const String mediaid = "mediaid";
  static const String mediatype = "mediatype";
  static const String mediaName = "mediaName";

  static const String ReceiptentContactType = "ReceiptentContactType";
  static const String Parentmessageid = "Parentmessageid";
  static const String keyelement = "Keyelement";
  static const String Messageblock = "Messageblock";
  static const String WebMessageId = "WebMessageId";
  static const String metaelement = "metaelement";
  static const String Token = "Token";

  /// API Chat MEdia download upload;
  ///
  String UPLOAD_MEDIA = "UploadMedia";
  String DOWNLOAD_MEDIA = "DownloadMedia";

  ////// chat Parameter

  final mediaId = "MediaId";
  final fToken = "fToken";
  final usertype = "usertype";
}
