import 'dart:convert';
import 'dart:typed_data';

import 'crypto_service.dart';
import '../Model/data_elements.dart';
import 'dispatch_message_packet.dart';
import 'encrypted_dispatch_packet.dart';

class PacketException implements Exception {
  final String message;
  const PacketException(this.message);
  @override
  String toString() => 'PacketException: $message';
}

/// Pure encrypt / decrypt functions (no state, no GetX).
class MessagePacketService {
  MessagePacketService._();

  static EncryptedDispatchPacket seal({
    required DispatchMessagePacket plain,
    required String receiverPublicKey,
    required String universalPublicKey,
    String? signature,
  }) {
    final keyString = CryptoService.randomKeyString(
      16,
    ); // e.g. "aK3fP9xQ2mZ7bT1c"

    String encryptedKeyElement = CryptoService.rsaEncrypt(
      keyString,
      universalPublicKey,
    );
    // String encryptedmetaelement = CryptoService.rsaEncrypt(
    //   keyString,
    //   receiverPublicKey,
    // );

    return EncryptedDispatchPacket(
      metaKey: encryptedKeyElement,
      metaData: plain.metaData.copyWith(key: keyString),
      data: CryptoService.aesEncrypt(
        jsonEncode(plain.data.toJson()),
        keyString,
      ),
      messageType: plain.messageType,
      signature: signature,
    );
  }

  static Uint8List _keyBytes(String keyString) {
    final k = Uint8List(16);
    final u = utf8.encode(keyString);
    for (var i = 0; i < u.length && i < 16; i++) {
      k[i] = u[i];
    }
    return k;
  }

  /// Live message: MetaData.Key is RSA encrypted (plainKey = false).
  /// History item: MessageKey is already the AES key (plainKey = true).
  static DispatchMessagePacket open({
    required EncryptedDispatchPacket wire,
    required String myPrivateKey,
    bool plainKey = false,
  }) {
    try {
      final keyString = plainKey ? wire.metaData.key : wire.metaData.key;
      // CryptoService.rsaDecrypt(wire.metaData.key, myPrivateKey);
      if (keyString.isEmpty) {
        throw Exception('Key is empty (wrong key, padding, or swapped args)');
      }

      final dataKey = _keyBytes(keyString);
      // final cipherBytes = base64.decode(wire.data);
      final cipherBytes = _b64(wire.data);

      // AES-CBC, PKCS7, key = IV
      final decryptedBytes = CryptoService.aesCbcDecrypt(
        cipherBytes,
        dataKey,
        dataKey,
      );
      if (decryptedBytes.isEmpty) throw Exception('AES decryption failed');

      final json =
          jsonDecode(utf8.decode(decryptedBytes)) as Map<String, dynamic>;

      // message type is outside the encrypted data, so add it here
      json['messageType'] = wire.messageType.value.toString();
      // json['senderName'] = wire.senderName!;

      return DispatchMessagePacket(
        metaKey: wire.metaKey,
        metaData: wire.metaData,
        data: DataElements.fromJson(json),
        messageType: wire.messageType,
        signature: wire.signature,
      );
    } catch (e) {
      throw PacketException('Cannot decrypt message: $e');
    }
  }

  static Uint8List _b64(String s) {
    var c = s.replaceAll(RegExp(r'\s'), ''); // remove \n, \r, spaces, tabs
    c = c.replaceAll('-', '+').replaceAll('_', '/'); // in case it is url-safe
    final pad = c.length % 4;
    if (pad != 0) c = c.padRight(c.length + (4 - pad), '=');
    return base64.decode(c);
  }

  /// Decrypts the {keyelement, data} envelope that wraps the message list.
  /// Returns the plain JSON text.
  static String openEnvelope({
    required String keyElement,
    required String data,
    required String myPrivateKey,
  }) {
    try {
      final keyString = keyElement;
      // CryptoService.rsaDecrypt(keyElement, myPrivateKey);
      if (keyString.isEmpty) {
        throw Exception('RSA decryption failed (wrong key or padding)');
      }
      final key = _keyBytes(keyString);
      final bytes = CryptoService.aesCbcDecrypt(base64.decode(data), key, key);
      if (bytes.isEmpty) throw Exception('AES decryption failed');
      return utf8.decode(bytes);
    } catch (e) {
      throw PacketException('Cannot decrypt envelope: $e');
    }
  }
}
