import 'dart:convert';

import 'package:crypto/crypto.dart'; // add `crypto` to pubspec.yaml

import 'json_utils.dart';
import 'load_element.dart';

/// Same sender + receiver + timestamp (ms) + trip always gives the same ID,
/// so duplicate checks still work when the backend does not carry messageId.
String deriveMessageId(
  String sender,
  String receiver,
  DateTime ts,
  String? tripId,
) {
  final raw =
      '${sender.toLowerCase()}|${receiver.toLowerCase()}|'
      '${ts.toUtc().millisecondsSinceEpoch}|${tripId ?? ''}';
  return sha1.convert(utf8.encode(raw)).toString();
}

class MetaDataElements {
  /// Client generated UUID. If the wire has none, a derived ID is used.
  final String messageId;

  final DateTime utcTimestamp;
  final String? tripNumber;
  final String? tripId;
  final List<LoadElement>? load;
  final String senderGuid;
  final String receiverGuid;

  /// AES data key, encrypted with the RECEIVER's Currentpublickey.
  final String key;
  final String? parentMessageId;
  final String? senderName;

  const MetaDataElements({
    required this.messageId,
    required this.utcTimestamp,
    this.tripNumber,
    this.tripId,
    this.load,
    required this.senderGuid,
    required this.receiverGuid,
    required this.key,
    this.parentMessageId,
    this.senderName,
  });

  MetaDataElements copyWith({String? key}) => MetaDataElements(
    messageId: messageId,
    utcTimestamp: utcTimestamp,
    tripNumber: tripNumber,
    tripId: tripId,
    load: load,
    senderGuid: senderGuid,
    receiverGuid: receiverGuid,
    key: key ?? this.key,
    parentMessageId: parentMessageId,
    senderName: senderName,
  );

  factory MetaDataElements.fromJson(Map<String, dynamic> json) {
    final loads = readKey(json, 'load') as List?;
    final senderGuid = readKey(json, 'senderGuid') as String;
    final receiverGuid = readKey(json, 'receiverGuid') as String;
    final ts =
        parseUtc(readKey(json, 'utcTimestamp')) ?? DateTime.now().toUtc();
    final tripId = readKey(json, 'tripId') as String?;

    // messageId may be missing (old client / backend drops it) -> derive it
    final rawId = readKey(json, 'messageId');
    final senderName = readKey(json, 'senderName');
    final messageId = (rawId is String && rawId.isNotEmpty)
        ? rawId
        : deriveMessageId(senderGuid, receiverGuid, ts, tripId);

    return MetaDataElements(
      messageId: messageId,
      utcTimestamp: ts,
      tripNumber: readKey(json, 'tripNumber') as String?,
      tripId: tripId,
      load: loads
          ?.map(
            (e) => LoadElement.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
      senderGuid: senderGuid,
      receiverGuid: receiverGuid,
      key: (readKey(json, 'key') ?? '') as String,
      parentMessageId: readKey(json, 'parentMessageId') as String?,
      senderName: senderName as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'messageId': messageId,
    'utcTimestamp': utcTimestamp.toUtc().toIso8601String(),
    if (tripNumber != null) 'tripNumber': tripNumber,
    if (tripId != null) 'tripID': tripId,
    if (load != null) 'load': load!.map((e) => e.toJson()).toList(),
    'senderGuid': senderGuid,
    'receiverGuid': receiverGuid,
    'senderName': senderName,
    'key': key,
    if (parentMessageId != null) 'parentMessageId': parentMessageId,
  };
}
