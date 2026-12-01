import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'load_cardheader.dart';

// ============================================================
// MESSAGE BUBBLE (text)
// ============================================================
class ChatBubble extends StatelessWidget {
  final String text;
  final String time;
  final bool isSender;
  final bool isDelivered;
  final bool isEdited;
  final bool highlight;
  final String senderName;
  final String contactType;

  const ChatBubble({
    super.key,
    required this.text,
    required this.time,
    required this.isSender,
    this.isDelivered = false,
    this.isEdited = false,
    this.highlight = false,
    required this.senderName,
    required this.contactType,
  });

  @override
  Widget build(BuildContext context) {
    final bg = highlight
        ? const Color(0xFFFFF3C4)
        : isSender
        ? ChatUi.brand
        : ChatUi.received;
    final fg = isSender && !highlight ? Colors.white : ChatUi.ink;
    final showHeader = contactType == "1"
        ? false
        : !isSender && senderName.isNotEmpty;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.78,
      ),
      child: IntrinsicWidth(
        child: Container(
          clipBehavior: Clip.antiAlias, // clips header to rounded corners
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isSender ? 16 : 4),
              bottomRight: Radius.circular(isSender ? 4 : 16),
            ),
            border: isSender ? null : Border.all(color: ChatUi.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (showHeader)
                LoadCardHeader(title: senderName, icon: Icons.person_rounded),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 13,
                  vertical: 9,
                ),
                child: Text(
                  text,
                  style: TextStyle(fontSize: 14.5, color: fg, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      ),

      // const SizedBox(height: 3),
      // Row(
      //   mainAxisSize: MainAxisSize.min,
      //   children: [
      //     if (isEdited)
      //       const Padding(
      //         padding: EdgeInsets.only(right: 4),
      //         child: Text(
      //           'edited',
      //           style: TextStyle(fontSize: 11, color: ChatUi.muted),
      //         ),
      //       ),

      //     if (isSender) ...[
      //       const SizedBox(width: 4),
      //       Icon(
      //         isDelivered ? Icons.done_all_rounded : Icons.check_rounded,
      //         size: 15,
      //         color: isDelivered ? ChatUi.pickup : ChatUi.muted,
      //       ),
      //     ],
      //   ],
      // ),
      // ],
    );
  }
}

/// Small box showing the sender's name: 👤 Rahul Sharma
class SenderNameTag extends StatelessWidget {
  final String name;

  const SenderNameTag({super.key, required this.name});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.of(context).size.width * 0.6,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: ChatUi.brand.withOpacity(.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: ChatUi.brand.withOpacity(.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.person_rounded, size: 12, color: ChatUi.brand),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: ChatUi.brand,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
