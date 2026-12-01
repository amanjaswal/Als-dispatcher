import 'dart:async';
import 'dart:convert';

import 'package:get/get.dart';
import 'package:signalr_netcore/http_connection_options.dart';
import 'package:signalr_netcore/hub_connection.dart';
import 'package:signalr_netcore/hub_connection_builder.dart';

import '../Controller/contact_controller.dart';
import '../Controller/message_controller.dart';
import '../DbHelper/contact_list.dart';
import '../Model/secureLoginResponse.dart';
import 'constant.dart';

class SignalRModel extends GetxController {
  Rxn<HubConnection> hubConnection = Rxn<HubConnection>();
  String? hubConnectionId;
  RxString finalhubUrl = "".obs;
  Timer? hubRetryTimer;
  bool _isConnecting = false;

  int _connectSeq = 0;
  DateTime? _connectStartedAt;
  HubConnection? _active; // the only connection whose close events matter

  final isConnected = false.obs;

  void _setConnected(bool v) {
    if (isConnected.value != v) isConnected.value = v;
  }

  Future<void> startHubConnection(String hubUrl, {bool force = false}) async {
    final current = hubConnection.value;

    // Already healthy, nothing to do (unless forced)
    if (!force && current?.state == HubConnectionState.Connected) return;

    // An attempt in progress always wins, even when force is true,
    // unless it looks stuck.
    if (_isConnecting) {
      final age = DateTime.now().difference(
        _connectStartedAt ?? DateTime.now(),
      );
      if (age < const Duration(seconds: 20)) {
        print("⏳ Hub connection already in progress");
        return;
      }
      print("⚠️ Previous attempt looks stuck, restarting");
    }

    final seq = ++_connectSeq;
    _isConnecting = true;
    _connectStartedAt = DateTime.now();
    finalhubUrl.value = hubUrl;
    _setConnected(false);

    try {
      // Close events of the old connection are ignored from here on
      _active = null;
      if (current != null &&
          current.state != HubConnectionState.Disconnected &&
          current.state != HubConnectionState.Disconnecting) {
        try {
          await current.stop().timeout(const Duration(seconds: 5));
        } catch (_) {}
        print("🛑 OLD CONNECTION STOPPED");
      }

      final newConnection = HubConnectionBuilder()
          .withUrl(
            hubUrl,
            options: HttpConnectionOptions(
              accessTokenFactory: () async => loginProvider.token.value,
              skipNegotiation: false,
            ),
          )
          .build();

      _active = newConnection;
      hubConnection.value = newConnection;

      newConnection.onclose(({error}) {
        if (!identical(_active, newConnection)) return; // old connection
        handleHubDisconnect(error: error);
      });

      print("🚀 Starting hub...");
      await newConnection.start()!.timeout(const Duration(seconds: 15));

      // A newer attempt started while this one was connecting: drop this one
      if (seq != _connectSeq) {
        if (identical(_active, newConnection)) _active = null;
        await newConnection.stop();
        return;
      }

      if (newConnection.state == HubConnectionState.Connected) {
        hubConnectionId = newConnection.connectionId;
        _setConnected(true);
        hubRetryTimer?.cancel();
        registerEventHandlers(); // also asks for the online/offline list

        if (Get.isRegistered<MessageController>()) {
          final mc = Get.find<MessageController>();
          if (mc.isOnetoOneChatOpen.value && mc.openGuid.value.isNotEmpty) {
            await mc.fetchHistory(mc.openGuid.value, "1");
          }
        }
        print("✅ Hub connected: $hubConnectionId");
      }
    } on TimeoutException catch (_) {
      print("⏱ Hub start timeout");
      _setConnected(false);
      if (seq == _connectSeq) scheduleRetry(15);
    } catch (e, st) {
      _setConnected(false);
      print("❌ Hub connection error: $e\n$st");
      if (seq == _connectSeq) scheduleRetry(15);
    } finally {
      if (seq == _connectSeq) _isConnecting = false;
    }
  }

  void handleHubDisconnect({Exception? error}) {
    print("🔴 HUB CLOSED  error: $error");
    hubConnection.refresh();
    _setConnected(false);
    scheduleRetry(15);
  }

  void scheduleRetry(int seconds) {
    hubRetryTimer?.cancel();

    hubRetryTimer = Timer(Duration(seconds: seconds), () async {
      if (_isConnecting) return;
      if (hubConnection.value?.state == HubConnectionState.Connected) return;

      String? loginData = await getLocalData("ChatLoginResponse");
      if (loginData?.isNotEmpty == true) {
        print("🔄 Retrying hub connection...");
        refreshHub();
      }
    });
  }

  dynamic _decode(dynamic v) => v is String ? jsonDecode(v) : v;

  Future<void> registerEventHandlers() async {
    final hub = hubConnection.value;
    if (hub == null) return;

    final contactController = Get.isRegistered<ContactController>()
        ? Get.find<ContactController>()
        : Get.put(ContactController(), permanent: true);

    // NEW
    final messageController = Get.isRegistered<MessageController>()
        ? Get.find<MessageController>()
        : Get.put(MessageController(), permanent: true);

    // ---------- 1. Full contact list ----------
    hub.on(Constant().SecureLoginResponse, (args) async {
      print('SecureLoginResponse received: $args');
      if (args == null || args.isEmpty) return;

      try {
        final data = _decode(args.first);
        final jsonMap = Map<String, dynamic>.from(data as Map);

        final response = SecureLoginResponse.fromJson(jsonMap);
        final contacts = response.contactList; // List<ContactListModelItem>

        // Save in DB (your existing helper)
        await ContactDbHelper.instance.clearContacts();
        await ContactDbHelper.instance.insertContacts(contacts);

        // Update controller -> UI refreshes
        contactController.setContacts(contacts);
        messageController.setContacts(contacts);
        messageController.retryUnsent(); // NEW: keys are available now

        // Keys: store in flutter_secure_storage, NOT in sqflite
        // final storage = FlutterSecureStorage();
        // await storage.write(key: 'privateKey', value: response.privateKey);
        // await storage.write(key: 'publicKey', value: response.publicKey);

        // fetchingBackupMessages(companyId);
      } catch (err) {
        print('❌ Error handling SecureLoginResponse: $err');
      }
    });

    hub.on(Constant().GetOnlineOfflineUsers, (args) async {
      if (args == null || args.isEmpty) return;

      try {
        final root = _decode(args.first);

        dynamic usersRaw;
        if (root is Map) {
          usersRaw = root['Item1'] ?? root['item1'];
        } else {
          usersRaw = root;
        }
        if (usersRaw is! List) return;

        final statuses = <String, bool>{};
        final userMaps = <Map>[];

        for (final e in usersRaw) {
          final m = _decode(e);
          if (m is! Map) continue;

          final userId = (m['UserId'] ?? m['userId'] ?? '').toString().trim();
          if (userId.isEmpty) continue;

          userMaps.add(m);

          final onlineRaw = m['IsOnline'] ?? m['isOnline'];
          final isOnline = onlineRaw is bool
              ? onlineRaw
              : onlineRaw.toString().trim().toLowerCase() == 'true';

          statuses[userId.toLowerCase()] = isOnline;
        }

        final contactController = Get.isRegistered<ContactController>()
            ? Get.find<ContactController>()
            : Get.put(ContactController(), permanent: true);

        // 1) add any users that are not in the list yet
        contactController.addNewContactsFromServer(userMaps);

        // 2) then update status / last seen / last messages
        contactController.updateOnlineOfflineMap(statuses);
        contactController.applyLastSeen(userMaps);
        await contactController.applyServerLastMessages(userMaps);

        contactController.isLoadingContact.value = false;
        contactController.isLoadingContact.refresh();
      } catch (err) {
        print('❌ Error handling GetOnlineOfflineUsers: $err');
      }
    });

    hub.on(Constant().ReceiveMessage, (args) {
      messageController.onIncoming(args);
      print('ReceiveMessage: $args');
    });

    hub.on(Constant().ReceiveMessageList, (args) {
      print('ReceiveMessageList: $args');
      Get.find<MessageController>().onIncoming([args]);
    });

    // ---------- 3. Ask server AFTER handlers are registered ----------
    await sendOnlineOfflineUser();
  }

  Future<bool> sendOnlineOfflineUser() async {
    final hub = hubConnection.value;
    if (hub == null || hub.state != HubConnectionState.Connected) return false;

    try {
      await hub.invoke(
        Constant().GetOnlineOfflineUsers,
        args: [
          loginProvider.chatLoginModal!.value.companyId.toString(),
          loginProvider.chatLoginModal!.value.userName.toString(),
          "1",
        ],
      );
      return true;
    } catch (e) {
      print('❌ sendOnlineOfflineUser error: $e');
      return false;
    }
  }

  Future<void> sendMessage(String receiverContactType, String data) async {
    hubConnection.value!.send(
      Constant().SaveDispatchMessage,
      args: ["1", receiverContactType, data],
    );
  }

  Future<void> syncChatOnResume() async {
    if (_isConnecting) return; // an attempt is already running

    final hub = hubConnection.value;

    if (hub != null && hub.state == HubConnectionState.Connected) {
      final alive = await sendOnlineOfflineUser();
      if (!alive) {
        _setConnected(false);
        refreshHub();
        return;
      }

      if (Get.isRegistered<MessageController>()) {
        final mc = Get.find<MessageController>();
        if (mc.isOnetoOneChatOpen.value && mc.openGuid.value.isNotEmpty) {
          await mc.fetchHistory(mc.openGuid.value, "1");
        }
      }
    } else {
      await Future.delayed(const Duration(seconds: 1));
      if (_isConnecting) return; // re-check after the delay
      hubConnectionGetX.getAuthKey(force: true);
    }
  }

  void refreshHub() {
    startHubConnection(finalhubUrl.value);
  }

  /// Returns true when the hub is connected (reconnects if needed).
  Future<bool> ensureConnected({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    bool ok() => hubConnection.value?.state == HubConnectionState.Connected;
    if (ok()) return true;

    if (!_isConnecting && finalhubUrl.value.isNotEmpty) refreshHub();

    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await Future.delayed(const Duration(milliseconds: 300));
      if (ok()) return true;
    }
    return false;
  }

  Future<void> getChatHistory(
    String otherGuid, {
    int? beforeMessageId, // null / 0 = newest page
    int pageSize = 20,
  }) async {
    final connected = await ensureConnected();
    if (!connected) {
      print('⚠️ Hub not connected, cannot fetch history');
      return;
    }

    try {
      print(
        '📤 GetConversationMessages guid=$otherGuid '
        'before=${beforeMessageId ?? 0} size=$pageSize',
      );
      await hubConnection.value!.invoke(
        'GetConversationMessages',
        args: [otherGuid, beforeMessageId ?? 0, pageSize],
      );
    } catch (e, st) {
      print('❌ getChatHistory error: $e');
      print('🔍 $st');
    }
  }
}
