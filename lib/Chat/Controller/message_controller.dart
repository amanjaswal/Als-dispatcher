import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:dio/dio.dart' as dio;
import 'package:flutter/cupertino.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pointycastle/export.dart';
import 'package:uuid/uuid.dart';

import '../Model/chat_record.dart';
import '../Messaging/crypto_service.dart';
import '../Model/contactList.dart';
import '../Model/data_elements.dart';
import '../Model/media_item.dart';
import '../Messaging/dispatch_message_packet.dart';
import '../Messaging/encrypted_dispatch_packet.dart';
import '../Messaging/load_element.dart';
import '../DbHelper/message_db_helper.dart';
import '../Messaging/message_packet_service.dart';
import '../Messaging/message_type.dart';
import '../Messaging/meta_data_elements.dart';
import '../Model/recent_trip.dart';
import '../Services/constant.dart';
import 'contact_controller.dart';

DateTime parseUtc(String s) {
  final hasZone = RegExp(r'(Z|[+-]\d\d:?\d\d)$').hasMatch(s);
  return DateTime.parse(hasZone ? s : '${s}Z').toUtc();
}

/// File name + size of a media file (kept apart from the packet).
class MediaMeta {
  final String name;
  final int? size;
  const MediaMeta(this.name, this.size);
}

/// A file picked but not sent yet.
class PendingMedia {
  final File file;
  final String type; // 'image' | 'document'
  const PendingMedia(this.file, this.type);
}

/// Send / receive / history for the chat screens.
///
/// KEYS
///  - my private key         : loginProvider.chatLoginModal.value.privatekey   (login)
///  - receiver public key    : ContactListModelItem.currentpublickey           (contact list)
///  - universal public key   : static constant below (used for metaKey, SEND only)
///  - signature              : loginProvider.chatLoginModal.value.signature    (login)
///
/// MEDIA
///  - one message can carry MANY files (server `Media` list)
///  - every received file is downloaded by its MediaId: /Message/Media/{MediaId}
class MessageController extends GetxController {
  // ===== UNIVERSAL STATIC PUBLIC KEY (public key only, safe to ship) =====
  static const String universalPublicKey = '''-----BEGIN PUBLIC KEY-----
MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCDfgWfFDKMJ88BLCFiI7w3NbArhKjWQMWJ4ukH0Qwg0vbzgzSVj2AsyzrVgRrsIKl9mscycp9dWBsJuD94jpCjJWFh3wAm4BJFIZhWqwCVH4L25jiQUnPoFpJj9bFtwd6gxe0CFjZBTtWB0YJMhxZ8vgNofaTKzsm0u0mfWbluYwIDAQAB
-----END PUBLIC KEY-----''';
  // The universal PRIVATE key was removed from the app. Never ship it.
  // ========================================================================

  static const _uuid = Uuid();
  final _db = MessageDbHelper.instance;

  /// Messages of the OPEN chat, newest first (index 0 = newest, for ListView(reverse: true)).
  final RxList<ChatRecord> messages = <ChatRecord>[].obs;
  bool _lastMsgSynced = false;
  RxBool showAttach = false.obs;

  // ------------------------------------------------------------- MEDIA STATE
  static const int maxMediaMb = 5; // max size of ONE file (change here)
  static const int maxMediaBytes = maxMediaMb * 1024 * 1024;
  static const int maxFilesPerSend =
      5; // max files in one message (change here)
  static const bool autoDownloadImages = true; // false = tap to download
  static const String _senderContactType = '1'; // SendercontactType query value

  final mediaPaths = <String, String>{}.obs; // item id -> local file path
  final mediaProgress = <String, double>{}.obs; // item id -> 0..1
  final mediaMeta = <String, MediaMeta>{}.obs; // item id -> name + size

  /// lower-case messageId -> the files of that message (in order)
  final messageMedia = <String, List<MediaItem>>{}.obs;

  final uploading = false.obs; // bar while uploading
  final sendingIds = <String>{}.obs; // messageIds being sent right now
  final sendErrors = <String, String>{}.obs; // messageId -> last error text
  final _dio = dio.Dio();
  bool _mediaLoaded = false;
  final Set<String> _downloading = {};
  int _uploadJobs = 0; // the progress bar stays on until all jobs are done

  void _beginUpload() {
    _uploadJobs++;
    uploading.value = true;
  }

  void _endUpload() {
    if (--_uploadJobs <= 0) {
      _uploadJobs = 0;
      uploading.value = false;
    }
  }

  // ------------------------------------------------------------ login data
  dynamic get _login => loginProvider.chatLoginModal!.value; // ChatLoginModel

  /// My GUID. ASSUMPTION: ChatLoginModel.authid. Change here if your own GUID is elsewhere.
  String get myGuid => (_login.authid ?? '').toString();
  RxString openGuid = "".obs;
  RxBool isOnetoOneChatOpen = false.obs;

  // ------------------------------------------------------------- contacts
  final Map<String, ContactListModelItem> _contacts = {};

  RxInt selectedTripId = 0.obs;
  final recentTrips = <RecentTripModel>[].obs;
  DateTime? _lastTs; // last timestamp handed out, guards fast double sends

  // Incremented every time a chat is opened. Lets delayed callbacks know
  // that a newer chat has been opened and they must not touch the state.
  int _chatSession = 0;

  // ---- serial queue: runs one handler at a time ----
  Future<void> _queue = Future.value();

  Future<void> _serial(Future<void> Function() job) {
    final r = _queue.then((_) => job());
    _queue = r.catchError((_) {}); // an error must not block the next job
    return r;
  }

  // ---------------- pagination state ----------------
  static const int pageSize = 20;
  final isLoadingOlder = false.obs;
  final hasMoreOlder = true.obs;
  final Map<String, int> _oldestServerId =
      {}; // conversation -> smallest server id seen
  final Set<String> _hubExhausted =
      {}; // conversations with no older history on server
  Completer<void>? _pageWait;

  // ---------------- duplicate matching ----------------
  /// A history item and a local message count as "the same message" when
  /// direction + content match and their times are this close. Must be bigger
  /// than the clock difference between phone and server.
  static const Duration _twinWindow = Duration(minutes: 3);

  int? _serverIdOf(Map m) {
    for (final k in const [
      'Id',
      'ID',
      'id',
      'SrNo',
      'MessageSeq',
      'RowId',
      'MessageNo',
      'MessageId',
    ]) {
      final v = m[k];
      if (v == null) continue;
      final n = v is int ? v : int.tryParse(v.toString());
      if (n != null) return n;
    }
    return null;
  }

  void _updateCursor(String guid, List<Map<String, dynamic>> items) {
    if (guid.isEmpty) return;
    for (final m in items) {
      final id = _serverIdOf(m);
      if (id == null) continue;
      final cur = _oldestServerId[guid];
      if (cur == null || id < cur) _oldestServerId[guid] = id;
    }
  }

  /// The other person of a history page (taken from the items, NOT from the
  /// chat that happens to be open right now).
  String? _pageGuid(List<Map<String, dynamic>> items) {
    for (final m in items) {
      final s = (m['SenderGuid'] ?? '').toString();
      final r = (m['RecieverGuid'] ?? m['ReceiverGuid'] ?? '').toString();
      if (s.isEmpty && r.isEmpty) continue;
      return canonical(_same(s, myGuid) ? r : s);
    }
    return null;
  }

  void _completePage() {
    final w = _pageWait;
    if (w != null && !w.isCompleted) w.complete();
  }

  // ------------------------------------------------------- single message
  Future<void> onMessageList(List<dynamic>? args) =>
      _serial(() => _onMessageList(args));

  Future<void> _onMessageList(List<dynamic>? args) async {
    if (args == null || args.isEmpty) return;

    try {
      final raw = args.first;
      final json = Map<String, dynamic>.from(
        (raw is String ? jsonDecode(raw) : raw) as Map,
      );
      await _ensureDb();
      await _storeLive(json);
    } on PacketException catch (e) {
      dev.log('dropped packet: $e', name: 'MessageController');
    } catch (e, st) {
      dev.log('receive error: $e', name: 'MessageController', stackTrace: st);
    }
  }

  final Map<String, String> _alias =
      {}; // any known id -> canonical contact guid

  void setContacts(List<ContactListModelItem> list) {
    _contacts.clear();
    _alias.clear();
    for (final c in list) {
      final canon = c.guid.toLowerCase();
      _contacts[canon] = c;
      _alias[canon] = canon;
    }
  }

  String canonical(String id) => _alias[id.toLowerCase()] ?? id.toLowerCase();

  // ----------------------------------------------------------- key parsing
  final Map<String, RSAPublicKey> _pubCache = {};
  final Map<String, RSAPrivateKey> _privCache = {};

  String _receiverContactType(String guid) {
    final src = _contacts[guid.toLowerCase()]?.contactType;
    if (src == null || src.trim().isEmpty) {
      throw PacketException('No contactType for contact $guid');
    }
    return src;
  }

  String get _myPrivateKey {
    final src = _login.privatekey as String?;
    if (src == null || src.trim().isEmpty) {
      throw const PacketException('No Privatekey in login model');
    }
    return src;
  }

  bool _same(String a, String b) => a.toLowerCase() == b.toLowerCase();

  Future<void> _loadMediaInfo() async {
    if (_mediaLoaded) return;
    _mediaLoaded = true;
    mediaPaths.assignAll(await _db.getAllMediaPaths());

    final rows = await _db.getAllMediaMeta();
    mediaMeta.assignAll({
      for (final r in rows)
        (r['media_id'] ?? '').toString(): MediaMeta(
          (r['file_name'] ?? '').toString(),
          r['size'] as int?,
        ),
    });

    // files of every message
    final grouped = <String, List<MediaItem>>{};
    for (final r in await _db.getAllMessageMedia()) {
      try {
        grouped
            .putIfAbsent((r['message_id'] ?? '').toString(), () => [])
            .add(
              MediaItem.fromJson(
                Map<String, dynamic>.from(jsonDecode(r['json'] as String)),
              ),
            );
      } catch (_) {}
    }
    messageMedia.assignAll(grouped);
  }

  Future<void> openDbOnly() async {
    await _db.openFor(myGuid);
    await _loadMediaInfo();
  }

  Future<void> _ensureDb() async {
    await _db.openFor(myGuid);
    await _loadMediaInfo();

    // sync only once, after the message DB is open
    if (!_lastMsgSynced) {
      _lastMsgSynced = true;
      _refreshLastMessages();
    }
  }

  void _refreshLastMessages() {
    if (Get.isRegistered<ContactController>()) {
      Get.find<ContactController>().syncLastMessages();
    }
  }

  Future<void> fetchHistory(String otherGuid, String contactType) {
    return signalRModel.getChatHistory(otherGuid, pageSize: pageSize);
  }

  Future<void> openChat(String otherGuid) async {
    await _ensureDb();
    final g = otherGuid.toLowerCase();
    final session = ++_chatSession;

    openGuid.value = g;

    // fresh pagination state for this chat
    _oldestServerId.remove(g);
    _hubExhausted.remove(g);
    hasMoreOlder.value = true;
    isLoadingOlder.value = false;

    messages.clear();
    final fromDb = await _db.getConversation(g, limit: 100);

    // another chat was opened while we were reading the DB
    if (session != _chatSession || openGuid.value != g) return;

    // keep messages that were published while we were reading the DB
    final ids = fromDb.map((e) => e.messageId).toSet();
    final extra = messages.where((m) => !ids.contains(m.messageId)).toList();
    final merged = [...fromDb, ...extra]
      ..sort(
        (a, b) => b.packet.metaData.utcTimestamp.compareTo(
          a.packet.metaData.utcTimestamp,
        ),
      );
    messages.assignAll(merged);
  }

  Future<void> closeChat() async {
    final session = _chatSession;
    openGuid.value = "";

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (session != _chatSession) return; // a chat was opened meanwhile
      messages.clear();
      isOnetoOneChatOpen.value = false;
      selectedTripId.value = 0;
    });
  }

  Future<void> loadOlder() async {
    if (isLoadingOlder.value || !hasMoreOlder.value) return;
    final guid = openGuid.value;
    if (guid.isEmpty) return;

    isLoadingOlder.value = true;
    try {
      await _ensureDb();

      // 1) older rows already in the local DB
      if (messages.isNotEmpty) {
        final oldest = messages.last.packet.metaData.utcTimestamp;
        final older = await _db.getConversation(
          guid,
          limit: pageSize,
          before: oldest,
        );
        if (guid != openGuid.value) return; // chat changed meanwhile
        if (older.isNotEmpty) {
          final have = messages.map((m) => m.messageId).toSet();
          messages.addAll(older.where((o) => !have.contains(o.messageId)));
          return;
        }
      }

      // 2) nothing local: ask the hub for the page before the oldest server id
      if (_hubExhausted.contains(guid)) {
        hasMoreOlder.value = false;
        return;
      }
      final cursor = _oldestServerId[guid];
      if (cursor == null) return; // first page has not arrived yet

      _pageWait = Completer<void>();
      await signalRModel.getChatHistory(
        guid,
        beforeMessageId: cursor,
        pageSize: pageSize,
      );
      final arrived = await _pageWait!.future
          .then((_) => true)
          .timeout(const Duration(seconds: 8), onTimeout: () => false);

      if (guid != openGuid.value) return;

      // page arrived but the cursor did not move: nothing older on the server
      if (arrived && _oldestServerId[guid] == cursor) {
        _hubExhausted.add(guid);
        hasMoreOlder.value = false;
      }
    } finally {
      isLoadingOlder.value = false;
    }
  }

  Future<List<ChatRecord>> tripMessages(String tripId) async {
    await _ensureDb();
    return _db.getTripMessages(tripId);
  }

  Future<List<ChatRecord>> search(String text, {String? otherGuid}) async {
    await _ensureDb();
    return _db.search(text, otherGuid: otherGuid);
  }

  // ------------------------------------------------------------------ SEND

  Future<void> sendText(
    String receiverGuid,
    String text, {
    String? tripId,
    String? tripNumber,
    String? loadNumber,
  }) async {
    final hasTrip = tripId != null && tripId.isNotEmpty;

    final type = hasTrip
        ? MessageType.normalMessageWithTripLoad
        : MessageType.normalMessage;

    await sendMessage(
      receiverGuid: receiverGuid,
      type: type,
      data: DataElements(
        Message: text,
        messageType: type.value.toString(),
        tripId: tripId,
        tripNumber: tripNumber,
      ),
      tripId: tripId,
      tripNumber: tripNumber,
    );
  }

  // ----------------------------------------------------------------- MEDIA

  Future<Directory> _mediaDir() async {
    final base = await getApplicationDocumentsDirectory();
    final d = Directory(p.join(base.path, 'chat_media'));
    if (!d.existsSync()) d.createSync(recursive: true);
    return d;
  }

  /// Small base64 JPEG for images. Documents have no thumbnail.
  Future<String?> _makeThumb(File file, String type) async {
    if (type != 'image') return null;
    try {
      final bytes = await FlutterImageCompress.compressWithFile(
        file.path,
        minWidth: 200,
        minHeight: 200,
        quality: 40,
      );
      return bytes == null ? null : base64Encode(bytes);
    } catch (e) {
      dev.log('thumbnail failed: $e', name: 'MessageController');
      return null;
    }
  }

  Future<void> _saveMediaMeta(String mediaId, String name, int? size) async {
    if (mediaId.isEmpty) return;
    if (name.isEmpty && size == null) return;
    final old = mediaMeta[mediaId];
    final n = name.isNotEmpty ? name : (old?.name ?? '');
    final s = size ?? old?.size;
    if (old != null && old.name == n && old.size == s) return;
    mediaMeta[mediaId] = MediaMeta(n, s);
    await _db.saveMediaMeta(mediaId, n, s);
  }

  // image compression settings (change here)
  static const int imageMaxSide = 1600; // longest side in pixels
  static const int imageQuality = 70; // JPEG quality 1..100

  /// Shrinks an image to a JPEG (max ~1600 px, quality 70) in the temp folder.
  /// Returns the ORIGINAL file if compression fails or does not make it smaller.
  Future<File> _compressImage(File file) async {
    try {
      final tmp = await getTemporaryDirectory();
      final target = p.join(tmp.path, '${_uuid.v4()}.jpg');
      final out = await FlutterImageCompress.compressAndGetFile(
        file.path,
        target,
        minWidth: imageMaxSide,
        minHeight: imageMaxSide,
        quality: imageQuality,
        format: CompressFormat.jpeg,
      );
      if (out == null) return file;

      final compressed = File(out.path);
      if (await compressed.length() >= await file.length()) {
        _deleteQuietly(compressed.path);
        return file;
      }
      return compressed;
    } catch (e) {
      dev.log('image compress failed: $e', name: 'MessageController');
      return file;
    }
  }

  // ------------------------------------------------ media list helpers

  /// `Media` list of a live or history item. Also accepts a single map.
  List<MediaItem> _mediaListOf(Map json) {
    dynamic v = json['Media'] ?? json['media'];
    if (v == null && json['MetaData'] is Map) {
      v = (json['MetaData'] as Map)['Media'];
    }
    if (v is Map) v = [v];
    if (v is! List) return const [];

    final out = <MediaItem>[];
    for (final e in v) {
      if (e is! Map) continue;
      final it = MediaItem.fromServer(e);
      if (it.id.isNotEmpty) out.add(it);
    }
    return out;
  }

  /// Files of a record: the saved list, or one item built from old
  /// single-file data (messages saved before multi-file support).
  List<MediaItem> mediaOf(ChatRecord r) {
    final list = messageMedia[r.messageId.toLowerCase()];
    if (list != null && list.isNotEmpty) return list;

    final d = r.packet.data;
    final id = d.mediaId ?? '';
    if (id.isEmpty) return const [];
    final meta = mediaMeta[id];
    return [
      MediaItem(
        id: id,
        serverId: r.serverIdInt?.toString(), // old rows: the url number
        name: meta?.name ?? '',
        type: d.mediaType ?? 'document',
        size: meta?.size,
        thumbnail: d.thumbnail,
      ),
    ];
  }

  bool _sameItems(List<MediaItem>? a, List<MediaItem> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].id != b[i].id ||
          a[i].serverId != b[i].serverId ||
          a[i].name != b[i].name ||
          a[i].size != b[i].size) {
        return false;
      }
    }
    return true;
  }

  Future<void> _setMessageMedia(String messageId, List<MediaItem> items) async {
    if (items.isEmpty) return;
    final key = messageId.toLowerCase();
    if (_sameItems(messageMedia[key], items)) return;
    messageMedia[key] = items;
    for (final it in items) {
      await _saveMediaMeta(it.id, it.name, it.size);
    }
    await _db.saveMessageMedia(key, [
      for (final i in items) jsonEncode(i.toJson()),
    ]);
  }

  /// Media list inside an upload response (best effort).
  List<MediaItem> _extractMedia(dynamic body) {
    dynamic v = body;
    if (v is String) {
      try {
        v = jsonDecode(v);
      } catch (_) {
        return const [];
      }
    }
    if (v is Map) {
      final direct = _mediaListOf(v);
      if (direct.isNotEmpty) return direct;
      final data = v['Data'] ?? v['data'];
      if (data != null && !identical(data, v)) return _extractMedia(data);
    }
    return const [];
  }

  String _contentTypeOf(String name, String type) {
    switch (p.extension(name).toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.pdf':
        return 'application/pdf';
      case '.doc':
        return 'application/msword';
      case '.docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case '.xls':
        return 'application/vnd.ms-excel';
      case '.xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case '.txt':
        return 'text/plain';
    }
    return type == 'image' ? 'image/jpeg' : 'application/octet-stream';
  }

  /// Puts the FIRST file into the packet's data (id, type, thumbnail), so old
  /// "is this a media message" checks keep working. The full list lives in
  /// [messageMedia]. The text of the message stays the caption.
  DispatchMessagePacket _attachMedia(
    DispatchMessagePacket p,
    List<MediaItem> items,
  ) {
    if (items.isEmpty) return p;
    final first = items.first;
    final d = p.data;

    return DispatchMessagePacket(
      metaKey: p.metaKey,
      metaData: p.metaData,
      data: DataElements(
        Message: d.Message,
        messageType: d.messageType,
        tripId: d.tripId,
        tripNumber: d.tripNumber,
        mediaId: first.id,
        mediaType: first.type,
        thumbnail: (first.thumbnail ?? '').isNotEmpty
            ? first.thumbnail
            : d.thumbnail,
      ),
      messageType: p.messageType,
      signature: p.signature,
    );
  }

  /// Pick -> compress (images) -> thumbnail -> local copies -> ONE media message
  /// with all files (caption optional). _deliver() uploads files + packet.
  Future<void> sendMedia(
    String receiverGuid,
    List<PendingMedia> files, {
    String? caption,
    String? tripId,
    String? tripNumber,
  }) async {
    if (files.isEmpty) return;
    if (files.length > maxFilesPerSend) {
      throw Exception('Max $maxFilesPerSend files at a time');
    }

    _beginUpload();
    final createdIds = <String>[]; // cleaned up again if preparing fails
    try {
      await _ensureDb();
      final items = <MediaItem>[];

      for (final f in files) {
        // images: shrink before upload (camera photos are 3-8 MB)
        final upload = f.type == 'image'
            ? await _compressImage(f.file)
            : f.file;
        final size = await upload.length();
        if (size > maxMediaBytes) {
          throw Exception(
            '${p.basename(f.file.path)} is too large (max $maxMediaMb MB)',
          );
        }

        // a compressed image is always a JPEG
        final fileName = identical(upload, f.file)
            ? p.basename(f.file.path)
            : '${p.basenameWithoutExtension(f.file.path)}.jpg';
        final thumb = await _makeThumb(upload, f.type);

        final id = _uuid.v4(); // local key of THIS file
        final dest = p.join(
          (await _mediaDir()).path,
          '$id${p.extension(fileName)}',
        );
        await upload.copy(dest);
        if (!identical(upload, f.file)) _deleteQuietly(upload.path); // temp

        createdIds.add(id);
        mediaPaths[id] = dest;
        await _db.saveMediaPath(id, dest, fileName: fileName);
        await _saveMediaMeta(id, fileName, size);

        items.add(
          MediaItem(
            id: id,
            name: fileName,
            type: f.type,
            contentType: _contentTypeOf(fileName, f.type),
            size: size,
            thumbnail: thumb,
          ),
        );
      }

      final hasTrip = tripId != null && tripId.isNotEmpty;
      final mType = hasTrip
          ? MessageType.mediaMessageWithTripLoad
          : MessageType.mediaMessage;
      final first = items.first;

      await sendMessage(
        receiverGuid: receiverGuid,
        type: mType,
        media: items,
        data: DataElements(
          Message: (caption ?? '').trim(), // caption only; '' = files alone
          messageType: mType.value.toString(),
          mediaId: first.id,
          mediaType: first.type,
          thumbnail: first.thumbnail,
          tripId: tripId,
          tripNumber: tripNumber,
        ),
        tripId: tripId,
        tripNumber: tripNumber,
      );
    } catch (_) {
      for (final id in createdIds) {
        _deleteQuietly(mediaPaths.remove(id));
      }
      rethrow;
    } finally {
      _endUpload();
    }
  }

  /// One call: query contact types + multipart { request, files[] }.
  /// Returns the response body.
  Future<dynamic> _sendMediaViaApi({
    required List<MediaItem> items,
    required String base64Packet,
    required String receiverContactType,
  }) async {
    final form = dio.FormData();
    form.fields.add(MapEntry('request', base64Packet));

    for (final it in items) {
      final path = mediaPaths[it.id];
      if (path == null || !File(path).existsSync()) {
        throw Exception('Local file missing: ${it.name}');
      }
      form.files.add(
        MapEntry(
          'files', // same key repeated = array
          await dio.MultipartFile.fromFile(path, filename: it.name),
        ),
      );
    }
    print(loginProvider.token.value);
    final res = await _dio.post(
      chatBaseUrlMedia + Constant().SaveDispatchMediaMessage,
      queryParameters: {
        'SendercontactType': _senderContactType,
        'RecivercontactType': receiverContactType,
      },
      data: form,
      options: dio.Options(
        headers: {'Authorization': 'Bearer ${loginProvider.token.value}'},
        sendTimeout: const Duration(minutes: 5),
        receiveTimeout: const Duration(minutes: 5),
      ),
      onSendProgress: (sent, total) {
        if (total <= 0) return;
        final v = sent / total; // one request = one shared progress
        for (final it in items) {
          mediaProgress[it.id] = v;
        }
      },
    );

    final code = res.statusCode ?? 0;
    if (code < 200 || code >= 300) {
      throw Exception('Upload failed ($code)');
    }
    return res.data;
  }

  /// Looks for a numeric message id in an API response (best effort).
  int? _extractServerId(dynamic body) {
    dynamic v = body;
    if (v is String) {
      try {
        v = jsonDecode(v);
      } catch (_) {
        return int.tryParse(v);
      }
    }
    if (v is int) return v;
    if (v is Map) {
      for (final k in const ['MessageId', 'messageId', 'Id', 'id']) {
        final x = v[k];
        final n = x is int ? x : int.tryParse('${x ?? ''}');
        if (n != null) return n;
      }
      final data = v['Data'] ?? v['data'];
      if (data != null && !identical(data, v)) return _extractServerId(data);
    }
    return null;
  }

  // ---------------------------------------------------- server id handling

  Future<void> _applyServerId(String messageId, int sid) async {
    final key = messageId.toLowerCase();
    final i = messages.indexWhere((m) => m.messageId.toLowerCase() == key);
    if (i >= 0 && messages[i].serverId == sid.toString()) return;

    await _db.setServerId(messageId, sid);

    final j = messages.indexWhere((m) => m.messageId.toLowerCase() == key);
    if (j >= 0) messages[j] = messages[j].copyWith(serverId: sid.toString());
  }

  // -------------------------------------------------------------- DOWNLOAD

  /// Download ONE file by its server MediaId, save it, remember the path.
  /// URL: {chatBaseUrlIndianMedia}/Message/Media/{MediaId}
  Future<String?> downloadMedia(MediaItem item) async {
    final known = mediaPaths[item.id];
    if (known != null && File(known).existsSync()) return known;

    final sid = item.serverId ?? '';
    if (sid.isEmpty) {
      dev.log('no media id for ${item.name}', name: 'MediaDownload');
      return null;
    }
    if (!_downloading.add(item.id)) return null;

    mediaProgress[item.id] = 0.01; // spinner while downloading
    String? savePath;
    try {
      var ext = p.extension(item.name);
      if (ext.isEmpty && item.type == 'image') ext = '.jpg';

      savePath = p.join((await _mediaDir()).path, '${item.id}$ext');
      await _dio.download(
        '$chatBaseUrlMedia'
        'Message/Media/$sid',
        savePath,
        queryParameters: {'download': true},
        options: dio.Options(
          headers: {'Authorization': 'Bearer ${loginProvider.token.value}'},
        ),
        onReceiveProgress: (r, t) {
          if (t > 0) mediaProgress[item.id] = r / t;
        },
      );
      await _ensureDb();
      mediaPaths[item.id] = savePath;
      await _db.saveMediaPath(item.id, savePath, fileName: item.name);
      return savePath;
    } on dio.DioException catch (e) {
      dev.log(
        'download failed: status=${e.response?.statusCode} uri=${e.requestOptions.uri}',
        name: 'MediaDownload',
      );
      _deleteQuietly(savePath);
      return null;
    } catch (e) {
      dev.log('download failed: $e', name: 'MediaDownload');
      _deleteQuietly(savePath);
      return null;
    } finally {
      mediaProgress.remove(item.id);
      _downloading.remove(item.id);
    }
  }

  void _deleteQuietly(String? path) {
    if (path == null) return;
    try {
      final f = File(path);
      if (f.existsSync()) f.deleteSync();
    } catch (_) {}
  }

  /// After a live media message was saved: download its images in the
  /// background. Never awaited by the message queue.
  Future<void> _afterLiveMedia(ChatRecord r) async {
    try {
      if (!autoDownloadImages) return;
      for (final it in mediaOf(r)) {
        if (it.type == 'image') await downloadMedia(it);
      }
    } catch (e) {
      dev.log('after live media failed: $e', name: 'MessageController');
    }
  }

  /// Never older than the newest saved message of this chat, so a phone clock
  /// that runs behind the server cannot put a new message above old ones.
  Future<DateTime> _nextTimestamp(String receiverGuid) async {
    var ts = DateTime.now().toUtc();

    final last = await _db.getConversation(canonical(receiverGuid), limit: 1);
    if (last.isNotEmpty) {
      final lastTs = last.first.packet.metaData.utcTimestamp;
      if (!ts.isAfter(lastTs)) ts = lastTs.add(const Duration(milliseconds: 1));
    }

    // two sends at nearly the same moment
    if (_lastTs != null && !ts.isAfter(_lastTs!)) {
      ts = _lastTs!.add(const Duration(milliseconds: 1));
    }

    _lastTs = ts;
    return ts;
  }

  Future<ChatRecord> sendMessage({
    required String receiverGuid,
    required MessageType type,
    required DataElements data,
    String? tripId,
    String? tripNumber,
    List<LoadElement>? load,
    String? parentMessageId,
    List<MediaItem>? media,
  }) async {
    await _ensureDb();

    final ts = await _nextTimestamp(receiverGuid);

    final meta = MetaDataElements(
      messageId: _uuid.v4(),
      utcTimestamp: ts,
      tripId: tripId,
      tripNumber: tripNumber,
      load: load,
      senderGuid: myGuid,
      receiverGuid: receiverGuid,
      key: '', // filled by seal()
      parentMessageId: parentMessageId,
    );

    final plain = DispatchMessagePacket(
      metaKey: '',
      metaData: meta,
      data: data,
      messageType: type,
      signature: _login.signature as String?,
    );

    final record = ChatRecord(
      packet: plain,
      isOutgoing: true,
      status: MessageStatus.pending,
      conversationKey: canonical(receiverGuid),
    );

    // file list first, so the bubble can draw it the moment it is published
    if (media != null && media.isNotEmpty) {
      await _setMessageMedia(meta.messageId, media);
    }

    // 1. save first -> visible instantly, survives offline / app kill
    await _db.insert(record);
    _publish(record);

    // 2. encrypt + send
    return _deliver(record);
  }

  /// Call after the hub (re)connects.
  Future<void> retryUnsent() async {
    await _ensureDb();
    for (final r in await _db.getUnsent()) {
      await _deliver(r);
    }
  }

  /// Retry button: sends the SAME message again (same message id, same local
  /// files, same caption). Returns null on success, otherwise an error text.
  Future<String?> retryMessage(String messageId) async {
    if (sendingIds.contains(messageId)) return null; // already running
    await _ensureDb();

    final key = messageId.toLowerCase();
    ChatRecord? rec;
    final i = messages.indexWhere((m) => m.messageId.toLowerCase() == key);
    if (i >= 0) rec = messages[i];
    rec ??= (await _db.getUnsent()).firstWhereOrNull(
      (m) => m.messageId.toLowerCase() == key,
    );
    if (rec == null) return 'Message not found';

    final result = await _deliver(rec);
    if (result.status == MessageStatus.sent) return null;
    return sendErrors[messageId] ?? 'Upload failed';
  }

  Future<ChatRecord> _deliver(ChatRecord r) async {
    // already being sent (retry button + auto retry at the same time)
    if (!sendingIds.add(r.messageId)) return r;

    try {
      final wire = MessagePacketService.seal(
        plain: r.packet,
        receiverPublicKey: r.packet.metaData.receiverGuid,
        universalPublicKey: universalPublicKey,
        signature: r.packet.signature,
      );

      // keep the keys that were really sent (metaKey + metaData.key) in the DB
      await _db.updateEnvelope(
        r.messageId,
        metaKey: wire.metaKey,
        metaJson: jsonEncode(wire.metaData.toJson()),
        signature: wire.signature,
      );

      final jsonString = wire.toJsonString();
      final base64String = base64Encode(utf8.encode(jsonString));

      final receiverGuid = r.packet.metaData.receiverGuid;
      final receiverType = _receiverContactType(receiverGuid);
      final items = mediaOf(r);

      var current = r;
      if (items.isNotEmpty) {
        // media: files + packet go through the API
        final body = await _sendMediaViaApi(
          items: items,
          base64Packet: base64String,
          receiverContactType: receiverType,
        );

        final sid = _extractServerId(body);
        if (sid != null) {
          await _db.setServerId(r.messageId, sid);
          current = r.copyWith(serverId: sid.toString());
        }

        // if the server returns the Media list: remember each file's MediaId
        final returned = _extractMedia(body);
        if (returned.length == items.length) {
          await _setMessageMedia(r.messageId, [
            for (var i = 0; i < items.length; i++)
              items[i].copyWith(serverId: returned[i].serverId),
          ]);
        }
      } else {
        // text: hub
        await signalRModel.sendMessage(receiverType, base64String);
      }
      sendErrors.remove(r.messageId);
      return _setStatus(current, MessageStatus.sent);
    } catch (e) {
      dev.log('send failed: $e', name: 'MessageController');
      sendErrors[r.messageId] = _friendlyError(e);
      return _setStatus(r, MessageStatus.failed);
    } finally {
      sendingIds.remove(r.messageId);
      for (final it in mediaOf(r)) {
        mediaProgress.remove(it.id);
      }
    }
  }

  String _friendlyError(Object e) {
    if (e is dio.DioException) {
      final code = e.response?.statusCode;
      if (code != null) return 'Server error ($code)';
      return 'No connection. Check your internet.';
    }
    final s = e.toString().replaceFirst('Exception: ', '');
    return s.isEmpty ? 'Upload failed' : s;
  }

  Future<ChatRecord> _setStatus(ChatRecord r, MessageStatus s) async {
    await _db.updateStatus(r.messageId, s);
    final updated = r.copyWith(status: s);
    _publish(updated);
    return updated;
  }

  // --------------------------------------------------------------- RECEIVE
  // PUBLIC: this is what SignalR calls (keep this name)
  Future<void> onIncoming(List<dynamic>? args) =>
      _serial(() => _onIncoming(args));

  /// One live message: decrypt, attach media info, save, publish.
  /// Returns the saved record, or null (echo / not for me / duplicate).
  Future<ChatRecord?> _storeLive(Map<String, dynamic> json) async {
    final wire = EncryptedDispatchPacket.fromJson(json);
    final meta = wire.metaData;

    if (_same(meta.senderGuid, myGuid)) return null; // echo of my own message
    if (!_same(meta.receiverGuid, myGuid)) return null; // not for me
    if (await _db.exists(meta.messageId)) return null; // duplicate

    var packet = MessagePacketService.open(
      wire: wire,
      myPrivateKey: _myPrivateKey,
    );

    final media = _mediaListOf(json);
    packet = _attachMedia(packet, media);

    final sid = _serverIdOf(json);

    final record = ChatRecord(
      packet: packet,
      isOutgoing: false,
      status: MessageStatus.received,
      conversationKey: canonical(meta.senderGuid),
      senderName: (json['SenderName'] ?? json['senderName'] ?? '').toString(),
      sentByGuid: (json['SentByGuid'] ?? json['sentByGuid'] ?? '').toString(),
      serverId: sid?.toString(),
    );

    final inserted = await _db.insert(record);
    if (!inserted) return null; // duplicate: no publish, no unread +1

    // save the file list BEFORE publishing, so the bubble can draw it
    if (media.isNotEmpty) await _setMessageMedia(record.messageId, media);

    _publish(record);

    // do NOT await: downloads must not block the message queue
    if (media.isNotEmpty) unawaited(_afterLiveMedia(record));
    return record;
  }

  Future<void> _onIncoming(List<dynamic>? args) async {
    if (args == null || args.isEmpty) return;
    var hadLive = false;
    try {
      await _ensureDb();

      final liveMessages =
          <Map<String, dynamic>>[]; // {MetaData, Data, MetaKey...}
      final historyItems = <Map<String, dynamic>>[]; // flat, plain MessageKey

      void parsePayload(dynamic value, [int depth = 0]) {
        if (value is String) {
          parsePayload(jsonDecode(value), depth + 1);
        } else if (value is Map) {
          final map = Map<String, dynamic>.from(value);
          final lower = {
            for (final e in map.entries) e.key.toLowerCase(): e.value,
          };

          if (lower.containsKey('keyelement') &&
              lower.containsKey('data') &&
              !lower.containsKey('messageid')) {
            // 1) Encrypted list envelope
            final plain = MessagePacketService.openEnvelope(
              keyElement: lower['keyelement'] as String,
              data: lower['data'] as String,
              myPrivateKey: _myPrivateKey,
            );
            parsePayload(plain, depth + 1);
          } else if (lower['metadata'] != null) {
            // 2) Live message
            liveMessages.add(map);
          } else if (lower.containsKey('messageid') &&
              lower.containsKey('messagebody')) {
            // 3) Flat history item
            historyItems.add(map);
          } else {
            dev.log(
              'UNKNOWN SHAPE keys: ${map.keys.toList()}',
              name: 'MessageController',
            );
            for (final v in map.values) {
              if (v is Map || v is List) parsePayload(v, depth + 1);
            }
          }
        } else if (value is List) {
          for (final item in value) {
            parsePayload(item, depth + 1);
          }
        }
      }

      for (final arg in args) {
        try {
          parsePayload(arg);
        } catch (e, st) {
          dev.log(
            'Invalid incoming payload: $e',
            name: 'MessageController',
            stackTrace: st,
          );
        }
      }

      hadLive = liveMessages.isNotEmpty; // after parsing

      // ---- Live messages ----
      for (final json in liveMessages) {
        try {
          final record = await _storeLive(json);
          if (record == null) continue;

          final contactController = Get.isRegistered<ContactController>()
              ? Get.find<ContactController>()
              : Get.put(ContactController(), permanent: true);

          final senderKey = record.packet.metaData.senderGuid
              .trim()
              .toLowerCase();
          if (contactController.activeChatGuid != senderKey) {
            contactController.incrementUnread(senderKey);
          }
        } catch (e, st) {
          dev.log(
            'Failed to process incoming message: $e',
            name: 'MessageController',
            stackTrace: st,
          );
        }
      }

      // ---- History (decrypt with MessageKey, save to DB) ----
      if (historyItems.isNotEmpty) {
        final saved = await _saveHistory(historyItems);
        dev.log(
          'History saved: $saved of ${historyItems.length}',
          name: 'MessageController',
        );
      }
    } catch (e, st) {
      dev.log(
        'Incoming handler error: $e',
        name: 'MessageController',
        stackTrace: st,
      );
    } finally {
      // a history page (even an empty one) finished: wake up waiters
      if (!hadLive) _completePage();
    }
  }

  // ------------------------------------------------------ duplicate helpers
  /// What makes two messages "the same": text + media kind + trip id.
  /// (the media id differs between my local copy and the server copy)
  String _fp(DataElements d) {
    final text = (d.Message ?? '').toString().trim();
    final media = (d.mediaId ?? '').isEmpty ? '' : 'media:${d.mediaType ?? ''}';
    if (text.isEmpty && media.isEmpty) return '';
    return '$text|$media|${d.tripId ?? ''}';
  }

  /// Same number of files, and sizes agree where both are known.
  bool _sameSizes(List<MediaItem> a, List<MediaItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i].size, y = b[i].size;
      if (x != null && y != null && x != y) return false;
    }
    return true;
  }

  /// Looks for a LOCAL message that is the same message as this history item
  /// (the server gave it another id / another time). Each local message can be
  /// taken only once, so sending "ok" twice still shows two messages.
  ChatRecord? _takeTwin({
    required List<ChatRecord> local,
    required bool isOutgoing,
    required DataElements data,
    required List<MediaItem> media,
    required DateTime utc,
    required Set<String> consumed,
  }) {
    final fp = _fp(data);
    if (fp.isEmpty) return null;

    ChatRecord? best;
    var bestScore = 1 << 60;
    for (final r in local) {
      if (r.isOutgoing != isOutgoing) continue;
      if (consumed.contains(r.messageId.toLowerCase())) continue;
      if (_fp(r.packet.data) != fp) continue;

      final mine = media.isEmpty ? const <MediaItem>[] : mediaOf(r);
      if (media.isNotEmpty && mine.length != media.length) continue;

      final diff = r.packet.metaData.utcTimestamp.difference(utc).abs();
      if (diff > _twinWindow) continue;

      // same file sizes win; a size difference alone must NOT stop the match
      // (the server may report another size), time is the tie-breaker
      final sizePenalty = (media.isNotEmpty && !_sameSizes(mine, media))
          ? (1 << 40)
          : 0;
      final score = sizePenalty + diff.inMilliseconds;
      if (score < bestScore) {
        best = r;
        bestScore = score;
      }
    }

    if (best == null) {
      // helps to find out WHY a duplicate was created
      final cands = local
          .where((r) => r.isOutgoing == isOutgoing)
          .take(3)
          .map(
            (r) => '${_fp(r.packet.data)} @ ${r.packet.metaData.utcTimestamp}',
          )
          .toList();

      dev.log(
        'TWIN CHECK => '
        'server="${data.Message}" '
        'utc=$utc '
        'outgoing=$isOutgoing '
        'local=${local.map((r) => '"${r.packet.data.Message}" '
            '${r.packet.metaData.utcTimestamp} '
            'out=${r.isOutgoing}').join(' | ')}',
        name: 'Twin',
      );
      // dev.log(
      //   'no twin: out=$isOutgoing fp=$fp utc=$utc | local: $cands',
      //   name: 'Twin',
      // );
      return null;
    }
    consumed.add(best.messageId.toLowerCase());
    return best;
  }

  Future<int> _saveHistory(List<Map<String, dynamic>> items) async {
    var saved = 0;

    // cursor + "no more history" belong to the chat of THIS page
    final pageGuid = _pageGuid(items);
    if (pageGuid != null) {
      _updateCursor(pageGuid, items);
      if (items.length < pageSize) _hubExhausted.add(pageGuid);
    }

    DateTime t(Map m) {
      final s = (m['MessageUtcTime'] ?? '').toString();
      return s.isEmpty
          ? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true)
          : parseUtc(s);
    }

    // Oldest first
    items.sort((a, b) {
      final c = t(a).compareTo(t(b));
      if (c != 0) return c;
      return (_serverIdOf(a) ?? 0).compareTo(_serverIdOf(b) ?? 0);
    });

    // Ids already in the DB. These rows must never be used as the "twin" of
    // another history item. Their media list is refreshed here.
    final consumed = <String>{};
    for (final m in items) {
      final id = (m['MessageId'] ?? '').toString().toLowerCase();
      if (id.isEmpty || !await _db.exists(id)) continue;
      consumed.add(id);

      final media = _mediaListOf(m);
      if (media.isNotEmpty) await _setMessageMedia(id, media);
    }

    // Local rows around this page, used to find the local copy of a message
    // that I sent myself (same message, different id/time).
    final local = pageGuid == null
        ? <ChatRecord>[]
        : await _db.getConversation(
            pageGuid,
            limit: 300,
            before: t(items.last).add(_twinWindow),
          );

    for (final m in items) {
      try {
        // lower case: server GUIDs are often UPPER case, local uuids lower case
        final messageId = (m['MessageId'] ?? '').toString().toLowerCase();
        if (messageId.isEmpty) continue;
        if (consumed.contains(messageId)) continue; // already saved

        final senderGuid = (m['SenderGuid'] ?? '').toString();
        final receiverGuid = (m['RecieverGuid'] ?? m['ReceiverGuid'] ?? '')
            .toString(); // API typo
        final messageKey = (m['MessageKey'] ?? '').toString();
        final body = (m['MessageBody'] ?? '').toString();
        final messageType = (m['MessageType'] ?? '').toString();

        final media = _mediaListOf(m);
        final hasMedia = media.isNotEmpty;

        // a media message may have an empty body
        if (messageKey.isEmpty || (body.isEmpty && !hasMedia)) continue;

        final isOutgoing = _same(senderGuid, myGuid);
        final isIncoming = _same(receiverGuid, myGuid);
        if (!isOutgoing && !isIncoming) continue; // not my message

        final raw = (m['MessageUtcTime'] ?? '').toString();
        final ts = raw.isEmpty
            ? DateTime.now().toUtc().toIso8601String()
            : parseUtc(raw).toIso8601String();

        DispatchMessagePacket packet;
        if (body.isEmpty) {
          // nothing to decrypt: build the packet from the media list only
          packet = DispatchMessagePacket(
            metaKey: messageKey,
            metaData: MetaDataElements(
              messageId: messageId,
              utcTimestamp: DateTime.parse(ts).toUtc(),
              tripId: m['TripId']?.toString(),
              tripNumber: m['TripNumber']?.toString(),
              load: null,
              senderGuid: senderGuid,
              receiverGuid: receiverGuid,
              key: messageKey,
              parentMessageId: null,
            ),
            data: DataElements(Message: '', messageType: messageType),
            messageType: MessageType.fromValue(messageType),
            signature: '',
          );
        } else {
          // Same wire shape as a live message
          final wire = EncryptedDispatchPacket.fromJson({
            'MessageId': messageId,
            'MessageType': messageType,
            'Data': body,
            'MetaKey': messageKey,
            'Signature': '',
            'SenderName': m['SenderName'],
            'SentByGuid': m['SentByGuid'],
            'MetaData': {
              'UTCTimestamp': ts,
              'TripNumber': m['TripNumber'],
              'TripID': m['TripId'],
              'Load': m['LoadNumber'],
              'SenderGuid': senderGuid,
              'ReceiverGuid': receiverGuid,
              'Key': messageKey, // plain AES key
              'ParentMessageId': null,
              'SenderName': m['SenderName'],
            },
          });

          // Decrypt with MessageKey (no RSA)
          packet = MessagePacketService.open(
            wire: wire,
            myPrivateKey: _myPrivateKey,
            plainKey: true,
          );
        }

        packet = _attachMedia(packet, media);

        final otherGuid = isOutgoing ? receiverGuid : senderGuid;
        final serverId = int.tryParse((m['MessageId'] ?? '').toString());

        // Is this the server copy of a message I already have locally?
        final twin = _takeTwin(
          local: local,
          isOutgoing: isOutgoing,
          data: packet.data,
          media: media,
          utc: packet.metaData.utcTimestamp,
          consumed: consumed,
        );

        if (twin != null) {
          if (hasMedia) {
            final mine = mediaOf(twin);

            await _setMessageMedia(
              twin.messageId,
              mine.length == media.length
                  ? [
                      for (var i = 0; i < mine.length; i++)
                        mine[i].copyWith(
                          serverId: media[i].serverId,
                          name: media[i].name,
                          size: media[i].size,
                        ),
                    ]
                  : media,
            );
          }

          // Apply the server ID for both text and media messages.
          if (serverId != null) {
            await _applyServerId(twin.messageId, serverId);
          }

          continue;
        }
        // if (twin != null) {
        //   if (hasMedia) {
        //     // keep MY local ids (local files), add the server MediaIds
        //     final mine = mediaOf(twin);
        //     await _setMessageMedia(
        //       twin.messageId,
        //       mine.length == media.length
        //           ? [
        //               for (var i = 0; i < mine.length; i++)
        //                 mine[i].copyWith(
        //                   serverId: media[i].serverId,
        //                   name: media[i].name,
        //                   size: media[i].size,
        //                 ),
        //             ]
        //           : media,
        //     );
        //     if (serverId != null) {
        //       await _applyServerId(twin.messageId, serverId);
        //     }
        //   }
        //   continue;
        // }

        final record = ChatRecord(
          packet: packet,
          isOutgoing: isOutgoing,
          status: isOutgoing ? MessageStatus.sent : MessageStatus.received,
          conversationKey: canonical(otherGuid),
          senderName: (m['SenderName'] ?? '').toString(),
          sentByGuid: (m['SentByGuid'] ?? '').toString(),
          serverId: serverId?.toString(),
        );

        if (serverId != null && await _db.existsByServerId(serverId)) {
          continue;
        }

        final inserted = await _db.insert(record);
        if (!inserted) continue;

        if (hasMedia) await _setMessageMedia(record.messageId, media);

        consumed.add(
          messageId,
        ); // a later identical item must not match this row
        _publish(record);
        saved++;
      } catch (e, st) {
        dev.log(
          'History item failed: $e',
          name: 'MessageController',
          stackTrace: st,
        );
      }
    }

    return saved;
  }

  // -------------------------------------------------------------------- UI
  void _publish(ChatRecord r) {
    _onSaved(r);
    if (r.conversationGuid != openGuid.value) return;

    final i = messages.indexWhere((m) => m.messageId == r.messageId);
    if (i >= 0) {
      messages[i] = r; // status change
      return;
    }

    final ts = r.packet.metaData.utcTimestamp;
    final pos = messages.indexWhere(
      (m) => m.packet.metaData.utcTimestamp.isBefore(ts),
    );
    if (pos == -1) {
      messages.add(r); // older than everything shown
    } else {
      messages.insert(pos, r); // keeps newest-first order
    }
  }

  void _onSaved(ChatRecord record) {
    if (Get.isRegistered<ContactController>()) {
      Get.find<ContactController>().onMessageSaved(record);
    }
  }

  /// Call on chat logout.
  Future<void> clearSession() async {
    _chatSession++;
    openGuid.value = "";
    messages.clear();
    _contacts.clear();
    _pubCache.clear();
    _privCache.clear();
    _oldestServerId.clear();
    _hubExhausted.clear();
    _lastMsgSynced = false;
    _lastTs = null;

    // media
    _mediaLoaded = false;
    mediaPaths.clear();
    mediaProgress.clear();
    mediaMeta.clear();
    messageMedia.clear();
    _downloading.clear();
    _uploadJobs = 0;
    uploading.value = false;
    try {
      final dir = await _mediaDir();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    } catch (e) {
      dev.log('media cleanup failed: $e', name: 'MessageController');
    }

    await _db.deleteCurrent();
  }
}
