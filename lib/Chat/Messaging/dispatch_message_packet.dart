import 'dart:convert';

import '../Model/data_elements.dart';
import 'json_utils.dart';
import 'message_type.dart';
import 'meta_data_elements.dart';

/// PLAIN (decrypted) packet - used by the UI and the database.
/// What goes over SignalR is [EncryptedDispatchPacket] (same fields, but `data` is ciphertext).
class DispatchMessagePacket {
  /// AES data key encrypted with the UNIVERSAL public key (static key in MessageController).
  final String metaKey;

  final MetaDataElements metaData;
  final DataElements data;
  final MessageType messageType;

  /// Signature from the login model (ChatLoginModel.signature).
  final String? signature;

  const DispatchMessagePacket({
    required this.metaKey,
    required this.metaData,
    required this.data,
    required this.messageType,
    this.signature,
  });

  factory DispatchMessagePacket.fromJson(Map<String, dynamic> json) =>
      DispatchMessagePacket(
        metaKey: readKey(json, 'metaKey') as String,
        metaData: MetaDataElements.fromJson(asMap(readKey(json, 'metaData'))!),
        data: DataElements.fromJson(asMap(readKey(json, 'data'))!),
        messageType: MessageType.fromValue(readKey(json, 'messageType')),
        signature: readKey(json, 'signature') as String?, // FIX: was 'Signature'
      );

  factory DispatchMessagePacket.fromJsonString(String source) =>
      DispatchMessagePacket.fromJson(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> toJson() => {
        'metaKey': metaKey,
        'metaData': metaData.toJson(),
        'data': data.toJson(),
        'messageType': messageType.toJson(),
        if (signature != null) 'signature': signature,
      };

  String toJsonString() => jsonEncode(toJson());
}
