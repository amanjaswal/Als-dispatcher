import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../DbHelper/contact_list.dart';
import '../DbHelper/message_db_helper.dart';
import '../Model/chat_record.dart';
import '../Model/contactList.dart';
import '../Model/contact_list_model.dart';
import '../Model/recent_trip.dart';
import 'message_controller.dart';

class ContactController extends GetxController {
  final _db = ContactDbHelper.instance;
  final messageHelper = MessageDbHelper.instance;
  // RxList<RecentTripModel> recentTrips = [].obs;

  /// Full contact list saved in DB.
  final contacts = <ContactListModelItem>[].obs;
  RxBool isLoadingContact = false.obs;

  /// User id for whom the contacts are currently loaded.
  String _loadedForUser = '';

  /// Live status: lowercase userId -> isOnline.
  final onlineStatus = <String, bool>{}.obs;

  /// Search text.
  final searchText = ''.obs;

  /// true = Online only, false = All
  final showOnlineOnly = false.obs;

  final Map<String, DateTime> _lastTime = {};

  /// Logged-in username (lowercase). This user is never shown in the list.
  final currentUserId = ''.obs;

  static String _key(String userId) => userId.trim().toLowerCase();

  /// lowercase guid -> last message preview
  final lastMessages = <String, String>{}.obs;

  String? lastMessageFor(String guid) => lastMessages[guid.toLowerCase()];

  final lastSeen = <String, DateTime>{}.obs;

  String _preview(ChatRecord r) {
    final d = r.packet.data;
    final text = (d.Message ?? '').toString().trim();
    final body = text.isNotEmpty
        ? text
        : ((d.mediaId ?? '').toString().isNotEmpty ? '📎 Attachment' : '');
    return r.isOutgoing && body.isNotEmpty ? 'You: $body' : body;
  }

  /// lowercase guid -> unread count
  final unreadCounts = <String, int>{}.obs;

  final unreadCountsTotal = <String, int>{}.obs;

  /// guid of the one-to-one chat that is open right now (null = none)
  String? activeChatGuid;

  String _g(String guid) => guid.trim().toLowerCase();

  // needs: import 'package:flutter/widgets.dart';

  int unreadFor(String guid) => unreadCounts[_g(guid)] ?? 0;

  void incrementUnread(String guid) {
    final k = _g(guid);
    unreadCounts[k] = (unreadCounts[k] ?? 0) + 1;
  }

  void clearUnread(String guid) {
    unreadCounts.remove(_g(guid));
  }

  int get totalUnreadCount {
    return unreadCounts.values.fold(0, (total, count) => total + count);
  }

  /// Call when a chat screen opens
  void openChat(String guid) {
    activeChatGuid = _g(guid); // plain field, safe during build
    WidgetsBinding.instance.addPostFrameCallback((_) => clearUnread(guid));
  }

  /// Call when the chat screen closes
  void closeChat() => activeChatGuid = null;

  Future<void> addNewContactsFromServer(List<Map> userMaps) async {
    final existingIds = contacts.map((c) => _key(c.userId)).toSet();
    final newContacts = <ContactListModelItem>[];

    for (final m in userMaps) {
      final userId = (m['UserId'] ?? m['userId'] ?? '').toString().trim();
      if (userId.isEmpty) continue;

      final key = _key(userId);
      if (key == currentUserId.value) continue; // never add myself
      if (existingIds.contains(key)) continue; // already known
      existingIds.add(key); // dedupe inside payload

      final guid = (m['GUID'] ?? m['Guid'] ?? m['guid'] ?? '')
          .toString()
          .trim();

      newContacts.add(
        ContactListModelItem(
          userId: userId, // <- check: required by your model?
          guid: guid,
          name:
              (m['UserName'] ??
                      m['userName'] ??
                      m['Name'] ??
                      m['name'] ??
                      userId)
                  .toString(),
          contactType: m['ContactType'] ?? m['contactType'], // <- check type
        ),
      );
    }

    if (newContacts.isEmpty) return;

    contacts.addAll(newContacts);
    contacts.refresh();

    // keep chat side in sync
    final messageController = Get.isRegistered<MessageController>()
        ? Get.find<MessageController>()
        : Get.put(MessageController(), permanent: true);
    messageController.setContacts(contacts.toList());

    // persist without wiping existing rows
    await _db.insertContacts(newContacts); // <- you need to add this
  }

  Future<void> syncLastMessages() async {
    try {
      final mc = Get.isRegistered<MessageController>()
          ? Get.find<MessageController>()
          : Get.put(MessageController(), permanent: true);

      // login data not ready yet: nothing to sync
      if (mc.myGuid.isEmpty) return;

      await mc.openDbOnly(); // no-op if already open for this user

      final last = await MessageDbHelper.instance.getLastMessages();
      final texts = <String, String>{};

      for (final e in last.entries) {
        final t = e.value.packet.metaData.utcTimestamp.toUtc();
        final known = _lastTime[e.key];
        // if (known != null && !t.isAfter(known)) continue; // not newer
        texts[e.key] = _preview(e.value);
        _lastTime[e.key] = t;
      }

      if (texts.isEmpty) return;
      await _db.updateLastMessages(texts);
      lastMessages.addAll(texts);
      lastMessages.refresh();
    } catch (e) {
      print('LASTMSG sync failed: $e');
    }
  }

  /// Call after a message is saved (incoming, outgoing or history).
  Future<void> onMessageSaved(ChatRecord r) async {
    final guid = r.conversationGuid; // already lowercase
    final t = r.packet.metaData.utcTimestamp.toUtc();

    // final known = _lastTime[guid];
    // if (known != null && t.isBefore(known)) return; // older than what is shown

    final preview = _preview(r);
    if (preview.isEmpty) return;

    _lastTime[guid] = t;
    lastMessages[guid] = preview; // updates the tile now
    await _db.updateLastMessages({guid: preview}); // saves to contacts table
  }

  Future<void> _loadSavedLastMessages() async {
    lastMessages.assignAll(
      await _db.getLastMessageMap(),
    ); // _db = ContactDbHelper
  }

  /// Hidden if contactType == 0 OR it is the logged-in user.
  bool _isHidden(ContactListModelItem c) {
    if (c.contactType.toString().trim() == '0') return true;

    final me = currentUserId.value;
    if (me.isNotEmpty && _key(c.userId) == me) return true;

    return false;
  }

  @override
  void onInit() {
    super.onInit();
    _init();
  }

  Future<void> _init() async {
    // Load saved username first, so my own contact is never shown
    final prefs = await SharedPreferences.getInstance();
    final savedUser = prefs.getString("username") ?? '';
    if (savedUser.trim().isNotEmpty) {
      currentUserId.value = _key(savedUser);
    }

    await loadFromDb();
  }

  /// Call this right after login (and on app start if already logged in).
  void setCurrentUser(String userId) {
    currentUserId.value = _key(userId);
    // The user may already be in the status map, so remove it.
    onlineStatus.remove(currentUserId.value);
    onlineStatus.refresh();
  }

  /// Show saved contacts immediately.
  Future<void> loadFromDb() async {
    final saved = await _db.getContacts();
    // await _loadSavedLastMessages();
    if (contacts.isEmpty) {
      contacts.assignAll(saved);
      final messageController = Get.isRegistered<MessageController>()
          ? Get.find<MessageController>()
          : Get.put(MessageController(), permanent: true);
      messageController.setContacts(saved);
    }
  }

  /// Full list from SecureLoginResponse -> controller + DB.
  Future<void> setContactsFromLogin(
    List<ContactListModelItem> list, {
    String? loginUserId,
  }) async {
    if (loginUserId != null && loginUserId.trim().isNotEmpty) {
      currentUserId.value = _key(loginUserId);
    }
    contacts.assignAll(list);
    final messageController = Get.isRegistered<MessageController>()
        ? Get.find<MessageController>()
        : Get.put(MessageController(), permanent: true);
    messageController.setContacts(list);
    await _db.replaceAll(list);
    // await _loadSavedLastMessages(); // new
    await syncLastMessages();
  }

  /// List from GetOnlineOfflineUsers -> status map (old model based).
  void updateOnlineOffline(List<ContactListModelOnlineOffline> list) {
    updateOnlineOfflineMap({for (final u in list) _key(u.userId): u.isOnline});
  }

  /// statuses: lowercase userId -> isOnline
  void updateOnlineOfflineMap(Map<String, bool> statuses) {
    // Allowed = not contactType 0 and not me
    final allowed = contacts
        .where((c) => !_isHidden(c))
        .map((c) => _key(c.userId))
        .toSet();

    statuses.forEach((key, isOnline) {
      if (key == currentUserId.value) return; // never track myself

      // If the contacts list is not loaded yet, accept everything
      if (allowed.isEmpty || allowed.contains(key)) {
        onlineStatus[key] = isOnline;
      }
    });

    onlineStatus.refresh();
  }

  /// lowercase guid -> time of the message currently shown (stops old data overwriting new)

  DateTime? _parseUtc(dynamic v) {
    final s = (v ?? '').toString().trim();
    if (s.isEmpty) return null;
    return DateTime.tryParse(s.endsWith('Z') || s.contains('+') ? s : '${s}Z');
  }

  /// My own GUID, taken from my contact row (matched by username).
  String get _myGuid {
    final me = currentUserId.value;
    for (final c in contacts) {
      if (_key(c.userId) == me) return (c.guid ?? '').toString().toLowerCase();
    }
    return '';
  }

  /// '{"Message":"sdf","Load":null}' -> 'sdf'
  String _previewFromJson(String raw, {required bool mine}) {
    var text = raw;
    try {
      final j = jsonDecode(raw);
      if (j is Map) text = (j['Message'] ?? j['message'] ?? '').toString();
    } catch (_) {
      // not JSON: use the raw text
    }
    text = text.trim();
    if (text.isEmpty) return '';
    return mine ? 'You: $text' : text;
  }

  /// Saves the LastMessage fields of the GetOnlineOfflineUsers list.
  Future<void> applyServerLastMessages(List<Map> users) async {
    final me = _myGuid;
    final texts = <String, String>{};

    for (final u in users) {
      final guid = (u['GUID'] ?? u['Guid'] ?? u['guid'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final raw = u['LastMessage'];
      if (guid.isEmpty || raw == null || raw.toString().trim().isEmpty)
        continue;

      final time = _parseUtc(u['LastMessageUtcTime']);
      final known = _lastTime[guid];
      if (time != null && known != null && !time.isAfter(known))
        continue; // not newer

      final sender = (u['LastMessageSenderGuid'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final preview = _previewFromJson(
        raw.toString(),
        mine: sender.isNotEmpty && sender == me,
      );
      if (preview.isEmpty) continue;

      texts[guid] = preview;
      if (time != null) _lastTime[guid] = time;
    }

    if (texts.isEmpty) return;
    await _db.updateLastMessages(
      texts,
    ); // writes the contacts.lastMessage column
    lastMessages.addAll(texts); // updates the screen
    lastMessages.refresh();
  }

  /// Single user status change.
  void updateStatus(String userId, bool isOnline) {
    final key = _key(userId);
    if (key == currentUserId.value) return;
    onlineStatus[key] = isOnline;
  }

  bool isOnline(String userId) => onlineStatus[_key(userId)] ?? false;

  int get onlineCount {
    currentUserId.value; // subscribe
    return contacts.where((c) => !_isHidden(c) && isOnline(c.userId)).length;
  }

  /// Reads LastSeenUtc from the GetOnlineOfflineUsers list.
  void applyLastSeen(List<Map> users) {
    var changed = false;
    for (final u in users) {
      final id = (u['UserId'] ?? u['userId'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      if (id.isEmpty || id == currentUserId.value) continue;

      final t = _parseUtc(u['LastMessageUtcTime'] ?? u['LastMessageUtcTime']);
      if (t == null) continue; // keep the old value if the server sends null

      final local = t.toLocal();
      final old = lastSeen[id];
      if (old == null || local.isAfter(old)) {
        lastSeen[id] = local;
        changed = true;
      }
    }
    if (changed) lastSeen.refresh();
  }

  DateTime? lastSeenOf(String userId) => lastSeen[_key(userId)];

  void search(String value) => searchText.value = value;
  void clearSearch() => searchText.value = '';
  void showAll() => showOnlineOnly.value = false;
  void showOnline() => showOnlineOnly.value = true;

  /// Filter + sort: hide contactType 0 and me, online filter, search,
  /// then online first and A-Z.
  List<ContactListModelItem> get filteredContacts {
    final query = searchText.value.trim().toLowerCase();
    final onlyOnline = showOnlineOnly.value;

    // touch observables so Obx always subscribes
    onlineStatus.length;
    currentUserId.value;
    unreadCounts.length; // add this

    final list = contacts.where((c) {
      if (_isHidden(c)) return false;
      if (onlyOnline && !isOnline(c.userId)) return false;

      if (query.isNotEmpty) {
        final name = c.name.toLowerCase();
        final userId = c.userId.toLowerCase();
        if (!name.contains(query) && !userId.contains(query)) return false;
      }
      return true;
    }).toList();

    // list.sort((a, b) {
    //   final ao = isOnline(a.userId);
    //   final bo = isOnline(b.userId);
    //   if (ao != bo) return ao ? -1 : 1;
    //   return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    // });

    // REPLACE the old list.sort(...) with this one
    list.sort((a, b) {
      final au = unreadFor(a.guid), bu = unreadFor(b.guid);
      if ((au > 0) != (bu > 0)) return au > 0 ? -1 : 1; // unread first
      final ao = isOnline(a.userId), bo = isOnline(b.userId);
      if (ao != bo) return ao ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });

    return list;
  }

  /// Call on logout.
  Future<void> clearAll() async {
    contacts.clear();
    onlineStatus.clear();
    searchText.value = '';
    showOnlineOnly.value = false;
    currentUserId.value = '';
    await _db.clearContacts();
  }

  void setContacts(List<ContactListModelItem> list) {
    contacts.assignAll(list);
  }

  /// Reload contacts from DB every time the screen opens.
  Future<void> reloadContacts({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final savedUser = prefs.getString("username") ?? '';
    if (savedUser.trim().isNotEmpty) {
      currentUserId.value = _key(savedUser);
    }
    final me = currentUserId.value;

    // Same user and list already loaded -> do nothing
    if (!force &&
        me.isNotEmpty &&
        me == _loadedForUser &&
        contacts.isNotEmpty) {
      return;
    }

    final saved = await _db.getContacts();
    contacts.assignAll(saved);

    final messageController = Get.isRegistered<MessageController>()
        ? Get.find<MessageController>()
        : Get.put(MessageController(), permanent: true);
    messageController.setContacts(saved);

    await _loadSavedLastMessages();
    await syncLastMessages();

    _loadedForUser = me; // remember who this list belongs to
  }

  void fetchTrips() {
    Map<String, String> param = {
      ApiParams.companyId: companyId!,
      ApiParams.driverId: driverId!,
      ApiParams.deviceId: deviceId!,
    };
    CallApi()
        .globleFunctiontocallAPI(
          ApiEndpoints.getDriverRecentLoadsAndTrips,
          param,
          navigatorKey.currentContext!,
        )
        .then((value) async {
          var response = json.decode(value!.body);
          if (response["Status"] == false) {
          } else {
            if (value.statusCode == 200) {
              final messageController = Get.find<MessageController>();
              messageController.recentTrips.value =
                  (response["lstData"] as List)
                      .map((e) => RecentTripModel.fromJson(e))
                      .toList();
              print("object");
            }
          }
        });
  }
}
