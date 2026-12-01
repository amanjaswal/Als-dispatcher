/// One file inside a media message.
///
/// Put this file in: lib/Chat/Model/media_item.dart
class MediaItem {
  /// Key for the local file / progress / cache.
  /// Received: the server MediaId. Sent by me: a local uuid.
  final String id;

  /// Server MediaId, used for download: /Message/Media/{serverId}.
  /// Null for my own files until the server copy is known.
  final String? serverId;
  final String name;
  final String type; // 'image' | 'document'
  final String contentType;
  final int? size;
  final String? thumbnail; // base64

  const MediaItem({
    required this.id,
    this.serverId,
    this.name = '',
    this.type = 'document',
    this.contentType = '',
    this.size,
    this.thumbnail,
  });

  /// From one item of the server `Media` list:
  /// { MediaId, MediaName, MediaType, ContentType, MediaSize, MediaUrl,
  ///   Thumbnail, ThumbnailContentType }
  factory MediaItem.fromServer(Map m) {
    var id = (m['MediaId'] ?? '').toString();
    if (id.isEmpty) {
      id =
          RegExp(
            r'/Message/Media/(\d+)',
          ).firstMatch((m['MediaUrl'] ?? '').toString())?.group(1) ??
          '';
    }
    final ct = (m['ContentType'] ?? '').toString();
    var type = (m['MediaType'] ?? '').toString();
    if (type.isEmpty) type = ct.startsWith('image/') ? 'image' : 'document';
    final thumb = (m['Thumbnail'] ?? '').toString();

    return MediaItem(
      id: id,
      serverId: id,
      name: (m['MediaName'] ?? '').toString(),
      type: type,
      contentType: ct,
      size: int.tryParse('${m['MediaSize'] ?? ''}'),
      thumbnail: thumb.isEmpty ? null : thumb,
    );
  }

  MediaItem copyWith({
    String? serverId,
    String? name,
    int? size,
    String? thumbnail,
  }) => MediaItem(
    id: id,
    serverId: serverId ?? this.serverId,
    name: (name != null && name.isNotEmpty) ? name : this.name,
    type: type,
    contentType: contentType,
    size: size ?? this.size,
    thumbnail: thumbnail ?? this.thumbnail,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'serverId': serverId,
    'name': name,
    'type': type,
    'contentType': contentType,
    'size': size,
    'thumbnail': thumbnail,
  };

  factory MediaItem.fromJson(Map<String, dynamic> j) => MediaItem(
    id: (j['id'] ?? '').toString(),
    serverId: j['serverId']?.toString(),
    name: (j['name'] ?? '').toString(),
    type: (j['type'] ?? 'document').toString(),
    contentType: (j['contentType'] ?? '').toString(),
    size: j['size'] as int?,
    thumbnail: j['thumbnail']?.toString(),
  );
}
