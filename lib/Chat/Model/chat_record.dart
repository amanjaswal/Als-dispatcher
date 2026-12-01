import '../Messaging/dispatch_message_packet.dart';

enum MessageStatus {
  pending(0), // saved locally, not yet sent
  sent(1), // handed to the server
  failed(2), // send failed, retried on reconnect
  received(3); // incoming message

  final int value;
  const MessageStatus(this.value);

  static MessageStatus fromValue(int v) => MessageStatus.values.firstWhere(
    (e) => e.value == v,
    orElse: () => MessageStatus.pending,
  );
}

/// Decrypted message + local info. This is what the UI shows.
class ChatRecord {
  final DispatchMessagePacket packet;
  final bool isOutgoing;
  final MessageStatus status;

  /// Canonical conversation id. If null, derived from the packet.
  final String? conversationKey;
  final String senderName;
  final String sentByGuid;

  /// Numeric server id (GET /Message/Media/{id}). Null until the server told us.
  final String? serverId;

  const ChatRecord({
    required this.packet,
    required this.isOutgoing,
    required this.status,
    this.conversationKey,
    this.senderName = '',
    this.sentByGuid = '',
    this.serverId,
  });

  String get messageId => packet.metaData.messageId;

  /// serverId as a number, or null when unknown / empty / "null".
  int? get serverIdInt => int.tryParse(serverId ?? '');

  String get conversationGuid =>
      (conversationKey ??
              (isOutgoing
                  ? packet.metaData.receiverGuid
                  : packet.metaData.senderGuid))
          .toLowerCase();

  ChatRecord copyWith({
    MessageStatus? status,
    String? senderName,
    String? sentByGuid,
    String? serverId,
  }) => ChatRecord(
    packet: packet,
    isOutgoing: isOutgoing,
    status: status ?? this.status,
    conversationKey: conversationKey,
    senderName: senderName ?? this.senderName,
    sentByGuid: sentByGuid ?? this.sentByGuid,
    serverId: serverId ?? this.serverId,
  );
}
