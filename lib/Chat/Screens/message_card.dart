import 'package:flutter/material.dart';

/// Same blue header as LoadCard (Load no + Trip no),
/// but the body shows the message sent by the user.
import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'load_cardheader.dart';

/// Same blue header as LoadCard (Load no + Trip no),
/// but the body shows the message sent by the user.
class MessageCard extends StatelessWidget {
  final String loadNo;
  final String tripNo;
  final String message;
  final String time;
  final bool isSender;
  final bool isDelivered;
  final bool isEdited;
  final bool highlight;
  final VoidCallback? onTap;

  const MessageCard({
    super.key,
    required this.loadNo,
    required this.tripNo,
    required this.message,
    this.time = '',
    this.isSender = false,
    this.isDelivered = false,
    this.isEdited = false,
    this.highlight = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final maxW = MediaQuery.of(context).size.width * 0.5;
    final minW = MediaQuery.of(context).size.width * 0.5;

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW, minWidth: minW),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(color: ChatUi.line),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------- Header (same as LoadCard) ----------
                LoadCardHeader(loadNo: loadNo, tripNo: tripNo),

                // ---------- Message box ----------
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(0, 12, 12, 0),
                  padding: const EdgeInsets.only(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    // horizontal: 12,
                    // vertical: 10,
                  ),
                  // decoration: BoxDecoration(
                  //   color: highlight
                  //       ? const Color(0xFFFFF3C4)
                  //       : ChatUi.brandSoft,
                  //   borderRadius: BorderRadius.circular(12),
                  // ),
                  child: Text(
                    // 'dsdsgterterfdsfs sf dsf s dsfs df ds f',
                    message.isEmpty ? '-' : message,
                    style: const TextStyle(
                      fontSize: 14.5,
                      height: 1.35,
                      color: ChatUi.ink,
                    ),
                  ),
                ),

                // ---------- Time + status ----------
                // Padding(
                //   padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
                //   child: Row(
                //     mainAxisAlignment: MainAxisAlignment.end,
                //     children: [
                //       if (isEdited)
                //         const Padding(
                //           padding: EdgeInsets.only(right: 6),
                //           child: Text(
                //             'edited',
                //             style: TextStyle(fontSize: 11, color: ChatUi.muted),
                //           ),
                //         ),
                // Text(
                //   time,
                //   style: const TextStyle(fontSize: 11, color: ChatUi.muted),
                // ),
                //       if (isSender) ...[
                //         const SizedBox(width: 4),
                //         Icon(
                //           isDelivered
                //               ? Icons.done_all_rounded
                //               : Icons.check_rounded,
                //           size: 15,
                //           color: isDelivered ? ChatUi.pickup : ChatUi.muted,
                //         ),
                //       ],
                //     ],
                //   ),
                // ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
