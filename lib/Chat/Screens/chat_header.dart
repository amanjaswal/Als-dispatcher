import 'package:flutter/material.dart';

import '../theme/theme.dart';

// ============================================================
// HEADER
// ============================================================
class ChatHeader extends StatelessWidget {
  final String name;
  final String contactType;
  final String initials;
  final bool isOnline;
  final VoidCallback onBack;
  final VoidCallback onSearch;
  final VoidCallback? onRefresh; // show only when disconnected
  final VoidCallback? onFilter; // NEW

  const ChatHeader({
    super.key,
    required this.name,
    required this.contactType,
    required this.initials,
    required this.onBack,
    required this.onSearch,
    this.isOnline = false,
    this.onRefresh,
    this.onFilter, // NEW
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: ChatUi.line)),
      ),
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 20,
              color: ChatUi.ink,
            ),
            onPressed: onBack,
          ),
          Stack(
            clipBehavior: Clip.none,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: ChatUi.brandSoft,
                child: Text(
                  initials,
                  style: const TextStyle(
                    color: ChatUi.brand,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              if (contactType != '2')
                Positioned(
                  right: -1,
                  bottom: -1,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: isOnline ? ChatUi.pickup : ChatUi.muted,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: ChatUi.ink,
                  ),
                ),
                if (contactType == '2') ...[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified, color: Color(0xff1877F2), size: 17),
                      SizedBox(width: 4),
                      Text(
                        'Verified',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xff1877F2),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Text(
                    isOnline ? 'Online' : 'Offline',
                    style: TextStyle(
                      fontSize: 12,
                      color: isOnline ? ChatUi.pickup : ChatUi.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (onRefresh != null)
            IconButton(
              icon: const Icon(Icons.refresh_rounded, color: ChatUi.ink),
              onPressed: onRefresh,
            ),
          // IconButton(
          //   icon: const Icon(Icons.search_rounded, color: ChatUi.ink),
          //   onPressed: onSearch,
          // ),
          if (onFilter != null && contactType == '2')
            IconButton(
              tooltip: 'Filter messages',
              icon: const Icon(Icons.filter_list_rounded, color: ChatUi.ink),
              onPressed: onFilter,
            ),
        ],
      ),
    );
  }
}
