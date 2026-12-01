import 'dart:convert';

import 'json_utils.dart';
import 'message_type.dart';
import 'meta_data_elements.dart';

/// WIRE packet - exactly what is sent through SignalR.
///
///  metaKey   = RSA( universalPublicKey , aesDataKey )        (server / admin copy of the key)
///  metaData  = readable JSON; metaData.key = RSA( receiver Currentpublickey , aesDataKey )
///  data      = AES-GCM( aesDataKey , DataElements JSON )     (base64)
///
/// On the C# side `Data` must be a `string` for the wire packet.

class EncryptedDispatchPacket {
  final String metaKey;
  final MetaDataElements metaData;
  final String data;
  final MessageType messageType;
  final String? signature;

  const EncryptedDispatchPacket({
    required this.metaKey,
    required this.metaData,
    required this.data,
    required this.messageType,
    this.signature,
  });

  factory EncryptedDispatchPacket.fromJson(Map<String, dynamic> json) {
    // Read a required, non-empty string.
    String requiredString(Map<String, dynamic> source, String key) {
      final value = readKey(source, key);

      if (value is! String || value.trim().isEmpty) {
        throw FormatException(
          'EncryptedDispatchPacket: "$key" is missing, null, '
          'or not a valid String. Received: ${value.runtimeType}',
        );
      }

      return value;
    }

    // Read metaData, which may be a Map or a JSON string.
    final rawMeta = readKey(json, 'metaData');

    if (rawMeta == null) {
      throw const FormatException(
        'EncryptedDispatchPacket: "metaData" is missing or null.',
      );
    }

    dynamic decodedMeta;

    try {
      decodedMeta = rawMeta is String ? jsonDecode(rawMeta) : rawMeta;
    } catch (e) {
      throw FormatException(
        'EncryptedDispatchPacket: invalid metaData JSON: $e',
      );
    }

    final metaMap = asMap(decodedMeta);

    if (metaMap == null) {
      throw FormatException(
        'EncryptedDispatchPacket: "metaData" must be a JSON object. '
        'Received: ${decodedMeta.runtimeType}',
      );
    }

    // Read messageType.
    final rawMessageType = readKey(json, 'messageType');

    if (rawMessageType == null) {
      throw const FormatException(
        'EncryptedDispatchPacket: "messageType" is missing or null.',
      );
    }

    // Signature is optional, but if present it must be a String.
    final rawSignature = readKey(json, 'signature');

    if (rawSignature != null && rawSignature is! String) {
      throw const FormatException(
        'EncryptedDispatchPacket: "signature" must be a String or null.',
      );
    }

    return EncryptedDispatchPacket(
      metaKey: requiredString(json, 'metaKey'),
      metaData: MetaDataElements.fromJson(metaMap),
      data: requiredString(json, 'data'),
      messageType: MessageType.fromValue(rawMessageType),
      signature: rawSignature as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'metaKey': metaKey,
      'metaData': metaData.toJson(),
      'data': data,
      'messageType': messageType.toJson(),
      if (signature != null) 'signature': signature,
    };
  }

  String toJsonString() => jsonEncode(toJson());
}
