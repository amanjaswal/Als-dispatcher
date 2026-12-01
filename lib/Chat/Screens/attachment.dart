import 'package:flutter/material.dart';

import '../theme/theme.dart';

// ============================================================
// ATTACHMENT SHEET
// ============================================================
class AttachmentSheet extends StatelessWidget {
  final VoidCallback onGallery;
  final VoidCallback onCamera;
  final VoidCallback onDoc;
  final VoidCallback onClose;

  const AttachmentSheet({
    super.key,
    required this.onGallery,
    required this.onCamera,
    required this.onDoc,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ChatUi.line),
      ),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              onTap: onClose,
              child: const Icon(
                Icons.close_rounded,
                size: 20,
                color: ChatUi.muted,
              ),
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _item(
                Icons.photo_rounded,
                'Gallery',
                const Color(0xFFD6478B),
                onGallery,
              ),
              _item(
                Icons.camera_alt_rounded,
                'Camera',
                const Color(0xFF2F7BD9),
                onCamera,
              ),
              _item(
                Icons.picture_as_pdf_rounded,
                'Document',
                const Color(0xFFE0713A),
                onDoc,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _item(IconData icon, String label, Color c, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: c.withOpacity(.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: c, size: 26),
          ),
          const SizedBox(height: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: ChatUi.ink)),
        ],
      ),
    );
  }
}
