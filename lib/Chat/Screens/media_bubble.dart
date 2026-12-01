import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:open_file/open_file.dart';

import '../Controller/message_controller.dart';
import '../Model/chat_record.dart';
import '../Model/media_item.dart';
import '../theme/theme.dart';
import 'load_cardheader.dart';

/// One message with one or many files + optional caption.
///  - images    : grid (1 = wide, 2+ = two columns)
///  - documents : stacked cards (icon, name, size)
///  - my upload : progress on every file, one red "Tap to retry" bar when failed
///  - received  : tap a file = download by its MediaId, then open
class MediaBubble extends StatelessWidget {
  final String messageId;
  final List<MediaItem> items;
  final String? caption;
  final bool isSender;
  final MessageStatus? status;
  final String? loadNo;
  final String? tripNo;
  final String? senderName;
  final VoidCallback? onHeaderTap; // NEW

  const MediaBubble({
    super.key,
    required this.messageId,
    required this.items,
    required this.isSender,
    this.caption,
    this.status,
    this.loadNo,
    this.tripNo,
    this.senderName,
    this.onHeaderTap, // NEW
  });

  static const double _inner = 250; // 270 - padding 12 - border (max 4) - spare

  @override
  Widget build(BuildContext context) {
    final c = Get.find<MessageController>();

    return Obx(() {
      final sending = isSender && c.sendingIds.contains(messageId);
      final needsRetry =
          isSender &&
          !sending &&
          (status == MessageStatus.failed || status == MessageStatus.pending);
      final error = c.sendErrors[messageId];

      final images = items.where((e) => e.type == 'image').toList();
      final docs = items.where((e) => e.type != 'image').toList();

      // old messages: caption was only the file name
      final text = (caption ?? '').trim();
      final showCaption =
          text.isNotEmpty && !(items.length == 1 && text == items.first.name);

      return Container(
        constraints: const BoxConstraints(maxWidth: 270),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isSender ? ChatUi.brand.withOpacity(.1) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: needsRetry
              ? Border.all(color: Colors.red, width: 2)
              : Border.all(color: ChatUi.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // ---------- Header (same as LoadCard) ----------
            if ((tripNo ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onHeaderTap,
                  child: SizedBox(
                    width: _inner,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: LoadCardHeader(
                        loadNo: loadNo ?? '',
                        tripNo: tripNo!,
                      ),
                    ),
                  ),
                ),
              ),
            if (images.isNotEmpty) _imageGrid(c, images, sending, needsRetry),
            if (images.isNotEmpty && docs.isNotEmpty) const SizedBox(height: 6),
            for (final d in docs)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _docRow(c, d, sending, needsRetry),
              ),
            if (needsRetry) _retryBar(c, error),
            if (showCaption)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                child: Text(
                  text,
                  style: const TextStyle(
                    fontSize: 15,
                    color: ChatUi.ink,
                    height: 1.3,
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  // ---------------------------------------------------------------- actions
  Future<void> _retry(MessageController c) async {
    final err = await c.retryMessage(messageId);
    if (err != null) Get.snackbar('Upload failed', err);
  }

  Future<void> _open(MessageController c, MediaItem it, bool needsRetry) async {
    if (needsRetry) return _retry(c);
    if (c.mediaProgress[it.id] != null) return; // already working

    final known = c.mediaPaths[it.id];
    final f = (known != null && File(known).existsSync())
        ? known
        : await c.downloadMedia(it);

    if (f == null) {
      Get.snackbar(
        'Download failed',
        'File is not available yet. Please try again.',
      );
      return;
    }
    await OpenFile.open(f);
  }

  // ------------------------------------------------------------ image grid
  /// WhatsApp style collage:
  ///  1 image  : one big picture
  ///  2 images : side by side
  ///  3 images : one tall on the left, two stacked on the right
  ///  4+ images: 2x2, the 4th tile shows "+N" and opens all photos
  Widget _imageGrid(
    MessageController c,
    List<MediaItem> imgs,
    bool sending,
    bool needsRetry,
  ) {
    const gap = 2.0;
    const half = (_inner - gap) / 2;
    final n = imgs.length;

    Widget cell(int i, double w, double h, {int extra = 0}) => SizedBox(
      width: w,
      height: h,
      child: _imageCell(
        c,
        imgs[i],
        sending,
        needsRetry,
        extra: extra,
        all: imgs,
      ),
    );

    const vgap = SizedBox(height: gap);
    const hgap = SizedBox(width: gap);

    final Widget body;
    if (n == 1) {
      body = cell(0, _inner, 250);
    } else if (n == 2) {
      body = Row(children: [cell(0, half, 220), hgap, cell(1, half, 220)]);
    } else if (n == 3) {
      const h = 260.0;
      const small = (h - gap) / 2;
      body = Row(
        children: [
          cell(0, half, h),
          hgap,
          Column(children: [cell(1, half, small), vgap, cell(2, half, small)]),
        ],
      );
    } else {
      body = Column(
        children: [
          Row(children: [cell(0, half, half), hgap, cell(1, half, half)]),
          vgap,
          Row(
            children: [
              cell(2, half, half),
              hgap,
              cell(3, half, half, extra: n - 4),
            ],
          ),
        ],
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(width: _inner, child: body),
    );
  }

  Widget _imageCell(
    MessageController c,
    MediaItem it,
    bool sending,
    bool needsRetry, {
    int extra = 0, // > 0: this tile shows "+extra" and opens all photos
    List<MediaItem>? all,
  }) {
    final path = c.mediaPaths[it.id];
    final hasFile = path != null && File(path).existsSync();
    final progress = c.mediaProgress[it.id];
    final busy = sending || progress != null;

    return GestureDetector(
      onTap: () {
        if (extra > 0 && all != null) {
          Get.to(() => _AllImagesPage(bubble: this, c: c, imgs: all));
          return;
        }
        _open(c, it, needsRetry);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(child: _imagePreview(it, path, hasFile)),
          if (extra > 0)
            Positioned.fill(
              child: Container(
                color: Colors.black54,
                alignment: Alignment.center,
                child: Text(
                  '+$extra',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 26,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else if (busy)
            Center(
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Colors.black45,
                  shape: BoxShape.circle,
                ),
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 3,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          else if (!hasFile && !needsRetry)
            const Center(child: _DownloadBadge()),
        ],
      ),
    );
  }

  Widget _imagePreview(MediaItem it, String? path, bool hasFile) {
    if (hasFile) {
      return Image.file(
        File(path!),
        fit: BoxFit.cover,
        cacheWidth: 600,
        errorBuilder: (_, __, ___) => _placeholder(),
      );
    }
    final t = it.thumbnail;
    if (t != null && t.isNotEmpty) {
      try {
        return Image.memory(
          base64Decode(t),
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _placeholder(),
        );
      } catch (_) {}
    }
    return _placeholder();
  }

  Widget _placeholder() => Container(
    color: ChatUi.line,
    child: const Center(
      child: Icon(Icons.image_rounded, size: 40, color: ChatUi.muted),
    ),
  );

  // -------------------------------------------------------------- document
  Widget _docRow(
    MessageController c,
    MediaItem it,
    bool sending,
    bool needsRetry,
  ) {
    final path = c.mediaPaths[it.id];
    final hasFile = path != null && File(path).existsSync();
    final progress = c.mediaProgress[it.id];
    final busy = sending || progress != null;
    final name = it.name.isEmpty ? 'Attachment' : it.name;
    final sizeText = _sizeText(it.size, path, hasFile);

    final Widget trailing = busy
        ? CircularProgressIndicator(value: progress, strokeWidth: 2.5)
        : Icon(
            hasFile ? Icons.open_in_new_rounded : Icons.file_download_outlined,
            size: 22,
            color: ChatUi.muted,
          );

    return GestureDetector(
      onTap: () => _open(c, it, needsRetry),
      child: Container(
        width: _inner,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ChatUi.line),
        ),
        child: Row(
          children: [
            Icon(_docIcon(name), size: 28, color: ChatUi.brand),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ChatUi.ink,
                    ),
                  ),
                  if (sending)
                    const Text(
                      'Uploading...',
                      style: TextStyle(fontSize: 12, color: ChatUi.muted),
                    )
                  else if (sizeText.isNotEmpty)
                    Text(
                      sizeText,
                      style: const TextStyle(fontSize: 12, color: ChatUi.muted),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(width: 22, height: 22, child: trailing),
          ],
        ),
      ),
    );
  }

  IconData _docIcon(String name) {
    final n = name.toLowerCase();
    if (n.endsWith('.xls') || n.endsWith('.xlsx')) {
      return Icons.table_chart_rounded;
    }
    if (n.endsWith('.pdf')) return Icons.picture_as_pdf_rounded;
    return Icons.insert_drive_file_rounded;
  }

  /// Server size if known, otherwise the size of the downloaded file.
  String _sizeText(int? serverSize, String? path, bool hasFile) {
    int? bytes = serverSize;
    if (bytes == null && hasFile) {
      try {
        bytes = File(path!).lengthSync();
      } catch (_) {}
    }
    if (bytes == null || bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }

  // ------------------------------------------------------------ retry bar
  Widget _retryBar(MessageController c, String? error) => Padding(
    padding: const EdgeInsets.only(top: 4, bottom: 2),
    child: InkWell(
      onTap: () => _retry(c),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: _inner,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.red.withOpacity(.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.refresh_rounded, size: 18, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${error ?? 'Not uploaded'} · Tap to retry',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _DownloadBadge extends StatelessWidget {
  const _DownloadBadge();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(8),
    decoration: const BoxDecoration(
      color: Colors.black54,
      shape: BoxShape.circle,
    ),
    child: const Icon(Icons.download_rounded, color: Colors.white, size: 22),
  );
}

/// All photos of one message in a grid (opened from the "+N" tile).
class _AllImagesPage extends StatelessWidget {
  final MediaBubble bubble;
  final MessageController c;
  final List<MediaItem> imgs;
  const _AllImagesPage({
    required this.bubble,
    required this.c,
    required this.imgs,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${imgs.length} photos')),
      body: GridView.builder(
        padding: const EdgeInsets.all(4),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
        ),
        itemCount: imgs.length,
        itemBuilder: (_, i) =>
            Obx(() => bubble._imageCell(c, imgs[i], false, false)),
      ),
    );
  }
}
