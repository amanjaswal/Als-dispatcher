import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../Controller/contact_controller.dart';
import '../Screens/chat_screen.dart';
// + your imports: navigatorKey, ChatScreen, MessageController, ContactController

class ChatNotificationHandler {
  static Map<String, dynamic>? _pending;
  static bool appReady = false; // set true from Home screen (section 5)

  static bool isChat(Map<String, dynamic>? data) =>
      data != null &&
      data['type'] == 'chat' &&
      (data['senderGuid'] ?? '').toString().isNotEmpty;

  static String? openChatGuid; // set by ChatScreen

  static Future<void> open(Map<String, dynamic> data) async {
    if (!isChat(data)) return;

    if (!appReady) {
      _pending = data;
      return;
    }

    final guid = data['senderGuid'].toString();

    // Same chat already open
    if (openChatGuid == guid) return;

    final contact = await _findContact(guid);
    if (contact == null) return;

    if (Get.isBottomSheetOpen == true || Get.isDialogOpen == true) Get.back();

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString("loginmodal") == null) return;

    Widget page() => ChatScreen(
      guid: contact.guid,
      name: contact.name,
      contactType: contact.contactType.toString(),
    );

    if (openChatGuid != null) {
      Get.off(page); // another chat open -> replace it
    } else {
      Get.to(page);
    }
  }

  /// Call once from Home screen after login.
  static void markReady() {
    appReady = true;
    final data = _pending;
    _pending = null;
    if (data != null) {
      Future.delayed(const Duration(milliseconds: 300), () => open(data));
    }
  }

  // ---- lookup in your DB ----
  static Future<dynamic> _findContact(String guid) async {
    final cc = Get.isRegistered<ContactController>()
        ? Get.find<ContactController>()
        : Get.put(ContactController());

    // 1) already loaded list
    var c = cc.contacts.firstWhereOrNull((e) => e.guid == guid);
    if (c != null) return c;

    // 2) not loaded yet (cold start): load, then retry
    await cc.loadFromDb(); // use your real method (API or local DB)
    return cc.contacts.firstWhereOrNull((e) => e.guid == guid);
  }
}
