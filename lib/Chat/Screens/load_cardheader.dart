import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Blue header shared by LoadCard and MessageCard.
class LoadCardHeader extends StatelessWidget {
  final String loadNo;
  final String tripNo;
  final String? title; // custom text, e.g. sender name
  final IconData icon;
  final bool compact;

  const LoadCardHeader({
    super.key,
    this.loadNo = '',
    this.tripNo = '',
    this.title,
    this.icon = Icons.local_shipping_rounded,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: ChatUi.brand,
      padding: EdgeInsets.fromLTRB(14, compact ? 7 : 12, 14, compact ? 7 : 12),
      child: Row(
        children: [
          Icon(icon, color: Colors.white, size: compact ? 16 : 20),
          SizedBox(width: compact ? 8 : 10),
          Expanded(
            child: Text(
              title ?? 'Trip $tripNo',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 13 : 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
