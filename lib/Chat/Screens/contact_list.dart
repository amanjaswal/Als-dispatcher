import 'dart:convert';


import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../Controller/contact_controller.dart';
import '../Model/contactList.dart';
import '../theme/theme.dart';
import 'chat_screen.dart';

class ContactListScreen extends StatefulWidget {
  const ContactListScreen({super.key});

  @override
  State<ContactListScreen> createState() => _ContactListScreenState();
}

class _ContactListScreenState extends State<ContactListScreen>
    with WidgetsBindingObserver {
  late final ContactController c;
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    checkLogout();
    c = Get.isRegistered<ContactController>()
        ? Get.find<ContactController>()
        : Get.put(ContactController(), permanent: true);
    // c.openChat(widget.contactGuid);
    _searchCtrl.text = c.searchText.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      c.reloadContacts();
      c.fetchTrips();
    });
  }

  checkLogout() {
    Map<String, String> param = {
      ApiParams.deviceId: deviceId!,
      ApiParams.driverId: driverId!,
    };

    CallApi()
        .globleFunctiontocallAPI(
          ApiEndpoints.getDispatchDashboardDataV1,
          param,
          context,
        )
        .then((value) {
          var response = json.decode(value!.body);
          if (response["Status"] == false || response["Data"] == null) {
            if (response["Message"] == "Device Logout") {
              clearData();
            }
          }
          // }
        });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF7F8FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        titleSpacing: 20,
        title: const Text(
          'Contacts',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xff1F2937),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded, color: ChatUi.ink),
            onPressed: () async {
              c.isLoadingContact.value = true;
              c.isLoadingContact.refresh();
              await signalRModel.sendOnlineOfflineUser();

              showFlushbar(context, "Contact Synced successfully");
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const SizedBox(height: 12),

            // SEARCH
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _searchCtrl,
                onChanged: c.search,
                decoration: InputDecoration(
                  hintText: 'Search contacts',
                  hintStyle: const TextStyle(
                    color: Color(0xff9CA3AF),
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: Color(0xff7B8491),
                  ),
                  // Only the clear button rebuilds with Obx
                  suffixIcon: Obx(
                    () => c.searchText.value.isNotEmpty
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              color: Color(0xff7B8491),
                            ),
                            onPressed: () {
                              _searchCtrl.clear();
                              c.clearSearch();
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(color: Color(0xffD7DCE2)),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // ALL / ONLINE FILTER
            Obx(
              () => SizedBox(
                height: 40,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      _FilterChip(
                        label: 'All',
                        selected: !c.showOnlineOnly.value,
                        icon: Icons.people_alt_outlined,
                        onTap: c.showAll,
                      ),
                      const SizedBox(width: 8),
                      _FilterChip(
                        label: 'Online (${c.onlineCount})',
                        selected: c.showOnlineOnly.value,
                        icon: Icons.circle,
                        onTap: c.showOnline,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            // CONTACT LIST (contactType != 0 only)
            Expanded(
              child: Obx(() {
                final list = c.filteredContacts;

                if (list.isEmpty) {
                  return _EmptyContacts(
                    isSearching: c.searchText.value.isNotEmpty,
                    isOnlineFilter: c.showOnlineOnly.value,
                  );
                }

                return c.isLoadingContact.value == true
                    ? Center(child: CircularProgressIndicator())
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        physics: const BouncingScrollPhysics(),
                        itemCount: list.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        // itemBuilder: (_, i) {
                        // final contact = list[i];
                        itemBuilder: (_, i) {
                          final contact = list[i];

                          // itemBuilder
                          return ContactTile(
                            key: ValueKey(contact.userId),
                            contact: contact,
                            isOnline: c.isOnline(contact.userId),
                            lastMessage:
                                c.lastMessageFor(contact.guid) ??
                                contact.lastMessage,
                            lastSeen: c.lastSeenOf(contact.userId),
                            onTap: () {
                              Get.to(
                                () => ChatScreen(
                                  guid: contact.guid,
                                  name: contact.name,
                                  contactType: contact.contactType.toString(),
                                  isOnline: c.isOnline(contact.userId),
                                ),
                              );
                            },
                          );
                        },
                      );
              }),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// FILTER CHIP
// ============================================================

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData icon;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xff252A34) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? const Color(0xff252A34) : const Color(0xffE5E7EB),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: selected ? Colors.white : const Color(0xff737B87),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : const Color(0xff737B87),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// CONTACT TILE
// ============================================================

class ContactTile extends StatelessWidget {
  final ContactListModelItem contact;
  final bool isOnline;
  final VoidCallback? onTap;
  final String? lastMessage;
  final DateTime? lastSeen;
  final int unreadCount; // new

  const ContactTile({
    super.key,
    required this.contact,
    required this.isOnline,
    this.onTap,
    this.lastMessage,
    this.lastSeen,
    this.unreadCount = 0, // new
  });

  String formatLastSeen(BuildContext context, DateTime local) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    final time = TimeOfDay.fromDateTime(local).format(context);

    if (diff <= 0) return 'Last seen today at $time';
    if (diff == 1) return 'Last seen yesterday at $time';
    if (diff < 7) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      return 'Last seen ${days[local.weekday - 1]} at $time';
    }
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    return 'Last seen $d/$m/${local.year} at $time';
  }

  String getLastMessageText(String? lastMessage) {
    if (lastMessage == null || lastMessage.isEmpty) return '';

    // remove the old "You: " prefix saved earlier
    final cleaned = lastMessage.startsWith('You: ')
        ? lastMessage.substring(5)
        : lastMessage;

    try {
      final decoded = jsonDecode(cleaned);

      if (decoded is Map<String, dynamic>) {
        final tripNumber = decoded['tripNumber'];
        final message = decoded['Message'] ?? decoded['message'];

        if (tripNumber != null && tripNumber.toString().isNotEmpty) {
          return 'Trip Assigned: $tripNumber';
        }
        if (message != null && message.toString().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {
      // Normal text message, not JSON.
    }

    return 'Last Message: $cleaned';
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = isOnline
        ? const Color(0xff22C55E)
        : const Color(0xffA1A8B3);
    final avatarColor = _avatarColor(contact.name);
    final role = _role(contact.contactType.toString());
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: avatarColor.withOpacity(.12),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        _initials(contact.name),
                        style: TextStyle(
                          color: avatarColor,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (contact.contactType != '2')
                    Positioned(
                      right: -1,
                      bottom: 1,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: statusColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 3),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      contact.name.isNotEmpty
                          ? contact.name
                          : 'Unknown Contact',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff252A34),
                      ),
                    ),
                    const SizedBox(height: 5),
                    if (contact.contactType == '2') ...[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified,
                            color: Color(0xff1877F2),
                            size: 17,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'Verified',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xff1877F2),
                            ),
                          ),
                          if (role != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              '•',
                              style: TextStyle(
                                color: Colors.grey.shade400,
                                fontSize: 10,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              role.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: role.color,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ] else
                      Row(
                        children: [
                          Icon(Icons.circle, size: 8, color: statusColor),
                          const SizedBox(width: 5),
                          Text(
                            isOnline ? 'Online' : 'Offline',
                            style: TextStyle(fontSize: 13, color: statusColor),
                          ),
                          if (role != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              '•',
                              style: TextStyle(color: Colors.grey.shade400),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              role.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: role.color,
                              ),
                            ),
                          ],
                        ],
                      ),

                    // SizedBox(
                    //   height: lastMessage == null
                    //       ? 0
                    //       : lastMessage!.isEmpty
                    //       ? 0
                    //       : 5,
                    // ),
                    Obx(() {
                      final c = Get.find<ContactController>();
                      final live = c.lastMessageFor(
                        contact.guid,
                      ); // reads RxMap, so it subscribes
                      final text = getLastMessageText(
                        live ?? lastMessage,
                      ); // fallback to the passed value
                      if (text.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text(
                          text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xff1877F2),
                          ),
                        ),
                      );
                    }),

                    // Text(
                    //   getLastMessageText(lastMessage),
                    //   style: TextStyle(
                    //     fontSize: 13,
                    //     fontWeight: FontWeight.w600,
                    //     color: Color(0xff1877F2),
                    //   ),
                    // ),
                    SizedBox(
                      height:
                          !isOnline &&
                              lastSeen != null &&
                              contact.contactType == '1'
                          ? 5
                          : 0,
                    ),
                    !isOnline && lastSeen != null && contact.contactType == '1'
                        ? Text(
                            (lastSeen != null
                                ? formatLastSeen(context, lastSeen!)
                                : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, color: statusColor),
                          )
                        : SizedBox(),
                  ],
                ),
              ),
              Obx(() {
                final count = Get.find<ContactController>().unreadFor(
                  contact.guid,
                );
                if (count > 0) {
                  return Container(
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 7),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xff22C55E),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  );
                }
                return Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xffF3F4F6),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(
                    Icons.chevron_right_rounded,
                    size: 21,
                    color: Color(0xff737B87),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  String _initials(String name) {
    if (name.trim().isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  Color _avatarColor(String name) {
    const colors = [
      Color(0xff4F46E5),
      Color(0xff0891B2),
      Color(0xff059669),
      Color(0xffD97706),
      Color(0xffDB2777),
      Color(0xff7C3AED),
    ];
    final index =
        name.codeUnits.fold<int>(0, (sum, v) => sum + v) % colors.length;
    return colors[index];
  }

  ({String label, Color color})? _role(String type) {
    switch (type) {
      case '0':
        return (label: 'Dispatcher', color: const Color(0xff4F46E5));
      case '1':
        return (label: 'Driver', color: const Color(0xff059669));
      case '2':
        return (label: 'Company', color: const Color(0xffD97706));
      default:
        return null; // type '2' (Meta) or unknown -> no badge
    }
  }
}

// ============================================================
// EMPTY STATE
// ============================================================

class _RoleBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _RoleBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyContacts extends StatelessWidget {
  final bool isSearching;
  final bool isOnlineFilter;

  const _EmptyContacts({
    required this.isSearching,
    required this.isOnlineFilter,
  });

  @override
  Widget build(BuildContext context) {
    String title;
    String subtitle;
    IconData icon;

    if (isSearching) {
      title = 'No contacts found';
      subtitle = 'Try a different name or user ID';
      icon = Icons.search_off_rounded;
    } else if (isOnlineFilter) {
      title = 'No one is online';
      subtitle = 'There are no online contacts right now';
      icon = Icons.wifi_off_rounded;
    } else {
      title = 'No contacts';
      subtitle = 'Your contacts will appear here';
      icon = Icons.people_outline_rounded;
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: const Color(0xffEEF0F3),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Icon(icon, size: 38, color: const Color(0xff858D99)),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: Color(0xff303640),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: Color(0xff8A919D)),
          ),
        ],
      ),
    );
  }
}
