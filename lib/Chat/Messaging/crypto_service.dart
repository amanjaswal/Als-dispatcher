import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:asn1lib/asn1lib.dart';
import 'package:pointycastle/export.dart';
import 'package:encrypt/encrypt.dart';
import 'package:encrypt/encrypt.dart' as encrypt;

/// RSA padding - MUST match the server. Change [CryptoService.padding] if needed.
enum RsaPadding { oaepSha256, oaepSha1, pkcs1 }

class CryptoService {
  CryptoService._();

  /// Default = RSA-OAEP / SHA-256  (C#: RSAEncryptionPadding.OaepSHA256)
  static RsaPadding padding = RsaPadding.oaepSha256;

  static final _rng = Random.secure();
  static const _ivLength = 12;
  static const _tagBits = 128;

  static const _keyChars =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';

  static String randomKeyString([int length = 16]) => String.fromCharCodes(
    List.generate(
      length,
      (_) => _keyChars.codeUnitAt(_rng.nextInt(_keyChars.length)),
    ),
  );

  static Uint8List randomBytes(int length) =>
      Uint8List.fromList(List<int>.generate(length, (_) => _rng.nextInt(256)));

  // ---------------------------------------------------------------- AES-GCM
  /// AES-256-GCM. Output = base64( iv(12) || ciphertext || tag(16) )
  // static String aesEncrypt(Uint8List key, String plainText) {
  //   final iv = randomBytes(_ivLength);
  //   final cipher = GCMBlockCipher(AESEngine())
  //     ..init(
  //       true,
  //       AEADParameters(KeyParameter(key), _tagBits, iv, Uint8List(0)),
  //     );
  //   final enc = cipher.process(Uint8List.fromList(utf8.encode(plainText)));
  //   return base64.encode(Uint8List.fromList([...iv, ...enc]));
  // }

  static String aesEncrypt(String plainText, String key) {
    // Ensure the key is exactly 16 bytes (like Java getKeyBytes)
    final keyBytes = Uint8List(16);
    final keyUtf8 = utf8.encode(key);
    for (int i = 0; i < keyUtf8.length && i < 16; i++) {
      keyBytes[i] = keyUtf8[i];
    }

    final iv = encrypt.IV(keyBytes); // IV = key (same as your Java)
    final aesKey = encrypt.Key(keyBytes);

    final encrypter = encrypt.Encrypter(
      encrypt.AES(
        aesKey,
        mode: encrypt.AESMode.cbc,
        padding: 'PKCS7', // equivalent to Java's PKCS5Padding
      ),
    );

    final encrypted = encrypter.encrypt(plainText, iv: iv);

    // Base64 output without line breaks
    return base64.encode(encrypted.bytes);
  }

  // static Uint8List aesDecrypt(
  //   Uint8List cipherBytes,
  //   Uint8List key,
  //   Uint8List iv,
  // ) {
  //   try {
  //     if (cipherBytes.isEmpty) {
  //       print('⚠️ Cipher bytes are empty');
  //       return Uint8List(0);
  //     }
  //     if (key.length != 16 || iv.length != 16) {
  //       print('⚠️ Key or IV length invalid. Must be 16 bytes');
  //       return Uint8List(0);
  //     }

  //     final cbc = CBCBlockCipher(AESEngine())
  //       ..init(false, ParametersWithIV(KeyParameter(key), iv));

  //     final paddedBlockCipher = PaddedBlockCipherImpl(PKCS7Padding(), cbc);

  //     try {
  //       return paddedBlockCipher.process(cipherBytes);
  //     } catch (e) {
  //       print('⚠️ AES process failed: $e');
  //       return Uint8List(0);
  //     }
  //   } catch (e) {
  //     print('⚠️ AES decryption initialization failed: $e');
  //     return Uint8List(0);
  //   }
  // }

  static String aesDecrypt(Uint8List key, String payload) {
    final bytes = base64.decode(payload);
    if (bytes.length < _ivLength + 16) {
      throw const FormatException('Cipher payload too short');
    }
    final iv = Uint8List.sublistView(bytes, 0, _ivLength);
    final body = Uint8List.sublistView(bytes, _ivLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        false,
        AEADParameters(KeyParameter(key), _tagBits, iv, Uint8List(0)),
      );
    return utf8.decode(
      cipher.process(body),
    ); // throws if the tag does not match
  }

  static Uint8List aesCbcDecrypt(
    Uint8List cipherBytes,
    Uint8List key,
    Uint8List iv,
  ) {
    final cipher =
        PaddedBlockCipherImpl(PKCS7Padding(), CBCBlockCipher(AESEngine()))
          ..init(
            false, // false = decrypt
            PaddedBlockCipherParameters<CipherParameters, CipherParameters>(
              ParametersWithIV<KeyParameter>(KeyParameter(key), iv),
              null,
            ),
          );
    return cipher.process(cipherBytes);
  }

  // static Uint8List aesCbcDecrypt(
  //   Uint8List cipherBytes,
  //   Uint8List key,
  //   Uint8List iv,
  // ) {
  //   final cbc = CBCBlockCipher(AESEngine())
  //     ..init(false, ParametersWithIV(KeyParameter(key), iv));
  //   return PaddedBlockCipherImpl(PKCS7Padding(), cbc).process(cipherBytes);
  // }

  // -------------------------------------------------------------------- RSA
  static AsymmetricBlockCipher _rsa() {
    switch (padding) {
      case RsaPadding.oaepSha256:
        return OAEPEncoding.withSHA256(RSAEngine());
      case RsaPadding.oaepSha1:
        return OAEPEncoding.withSHA1(RSAEngine());
      case RsaPadding.pkcs1:
        return PKCS1Encoding(RSAEngine());
    }
  }

  static String formatPublicKey(String publicKeyString) {
    final key = publicKeyString.trim();

    final hasBegin = key.contains('-----BEGIN PUBLIC KEY-----');
    final hasEnd = key.contains('-----END PUBLIC KEY-----');

    if (hasBegin && hasEnd) {
      return key;
    }

    return '''
-----BEGIN PUBLIC KEY-----
$key
-----END PUBLIC KEY-----
''';
  }

  static String rsaEncrypt(String plaintext, String publicKeyString) {
    try {
      // Ensure proper PEM format
      final pemFormattedKey = formatPublicKey(publicKeyString);
      //           """
      // -----BEGIN PUBLIC KEY-----
      // $publicKeyString
      // -----END PUBLIC KEY-----
      // """;

      final parser = RSAKeyParser();
      final publicKey = parser.parse(pemFormattedKey) as RSAPublicKey;

      final encrypter = Encrypter(
        RSA(publicKey: publicKey, encoding: RSAEncoding.PKCS1),
      );

      final encrypted = encrypter.encrypt(plaintext);
      final base64Str = encrypted.base64;
      final withWraps = base64Str.replaceAllMapped(
        RegExp(r'.{1,76}'),
        (match) => '${match.group(0)}\n',
      );

      return withWraps;
    } catch (e) {
      print("RSA encryption error: $e");
      return '';
    }
  }

  // static String rsaDecrypt(String encryptedText, String privateKeyPem) {
  //   try {
  //     if (encryptedText.isEmpty || privateKeyPem.isEmpty) return '';

  //     // auto-detect swapped arguments
  //     if (!privateKeyPem.contains('MII') && encryptedText.contains('MII')) {
  //       final t = encryptedText;
  //       encryptedText = privateKeyPem;
  //       privateKeyPem = t;
  //     }
  //     // 1. Remove PEM headers
  //     privateKeyPem = privateKeyPem
  //         .replaceAll('-----BEGIN RSA PRIVATE KEY-----', '')
  //         .replaceAll('-----END RSA PRIVATE KEY-----', '')
  //         .replaceAll('\n', '')
  //         .replaceAll('\r', '')
  //         .trim();

  //     if (privateKeyPem.isEmpty) {
  //       print('⚠️ Private key is empty after cleaning');
  //       return '';
  //     }

  //     // 2. Decode Base64 key
  //     final keyBytes = base64Decode(privateKeyPem);
  //     if (keyBytes.isEmpty) {
  //       print('⚠️ Private key bytes are empty');
  //       return '';
  //     }

  //     // 3. Parse ASN1 PKCS#1 sequence
  //     final asn1Parser = ASN1Parser(keyBytes);
  //     final topLevelSeq = asn1Parser.nextObject() as ASN1Sequence;

  //     final modulus =
  //         (topLevelSeq.elements[1] as ASN1Integer).valueAsBigInteger;
  //     final privateExponent =
  //         (topLevelSeq.elements[3] as ASN1Integer).valueAsBigInteger;
  //     final p = (topLevelSeq.elements[4] as ASN1Integer).valueAsBigInteger;
  //     final q = (topLevelSeq.elements[5] as ASN1Integer).valueAsBigInteger;

  //     final privateKey = RSAPrivateKey(modulus, privateExponent, p, q);

  //     // 4. Prepare cipher
  //     final cipher = PKCS1Encoding(RSAEngine())
  //       ..init(false, PrivateKeyParameter<RSAPrivateKey>(privateKey));

  //     // 5. Decode encrypted text (URL + Base64)
  //     final encryptedBytes = base64Decode(Uri.decodeFull(encryptedText));
  //     if (encryptedBytes.isEmpty) {
  //       print('⚠️ Encrypted text is empty');
  //       return '';
  //     }

  //     // 6. Decrypt in blocks
  //     final decryptedBytes = _processInBlocks(cipher, encryptedBytes);

  //     // 7. Return UTF-8 string
  //     return utf8.decode(decryptedBytes);
  //   } catch (e, st) {
  //     print('Error in rsaDecryptKeyPKCS1: $e');
  //     print(st);
  //     return '';
  //   }
  // }

  static Uint8List _b64(String s) {
    var c = s.replaceAll(RegExp(r'\s'), '');
    c = c.replaceAll('-', '+').replaceAll('_', '/');
    final pad = c.length % 4;
    if (pad != 0) c = c.padRight(c.length + (4 - pad), '=');
    return base64.decode(c);
  }

  static String rsaDecrypt(String encryptedText, String privateKeyPem) {
    try {
      if (encryptedText.isEmpty || privateKeyPem.isEmpty) return '';

      // auto-detect swapped arguments
      if (!privateKeyPem.contains('MII') && encryptedText.contains('MII')) {
        final t = encryptedText;
        encryptedText = privateKeyPem;
        privateKeyPem = t;
      }

      // 1. Clean PEM
      privateKeyPem = privateKeyPem
          .replaceAll(RegExp(r'-----(BEGIN|END)[A-Z ]+-----'), '')
          .replaceAll(RegExp(r'\s'), '');

      // 2. Parse key (PKCS#1, or PKCS#8 wrapping PKCS#1)
      final keyBytes = _b64(privateKeyPem);
      var seq = ASN1Parser(keyBytes).nextObject() as ASN1Sequence;
      if (seq.elements.length >= 3 &&
          seq.elements[1] is ASN1Sequence &&
          seq.elements[2] is ASN1OctetString) {
        final inner = (seq.elements[2] as ASN1OctetString).valueBytes();
        seq = ASN1Parser(inner).nextObject() as ASN1Sequence;
      }

      final modulus = (seq.elements[1] as ASN1Integer).valueAsBigInteger;
      final privateExponent =
          (seq.elements[3] as ASN1Integer).valueAsBigInteger;
      final p = (seq.elements[4] as ASN1Integer).valueAsBigInteger;
      final q = (seq.elements[5] as ASN1Integer).valueAsBigInteger;
      final privateKey = RSAPrivateKey(modulus, privateExponent, p, q);

      final modulusBytes = (modulus.bitLength + 7) ~/ 8;
      print('🔑 RSA key bits: ${modulus.bitLength}');

      // 3. Decode ciphertext
      final urlDecoded = encryptedText.contains('%')
          ? Uri.decodeFull(encryptedText)
          : encryptedText;
      final encryptedBytes = _b64(urlDecoded);
      print(
        '🔐 cipher bytes: ${encryptedBytes.length}, expected: $modulusBytes',
      );

      if (encryptedBytes.length != modulusBytes) {
        print(
          '⚠️ Ciphertext length != modulus size. Sender used a different '
          'key size, or the data is not a raw RSA block.',
        );
      }

      // 4. Try PKCS#1 v1.5, then OAEP (SHA-1), then OAEP (SHA-256)
      final attempts = <String, AsymmetricBlockCipher Function()>{
        'PKCS1': () => PKCS1Encoding(RSAEngine()),
        'OAEP-SHA1': () => OAEPEncoding(RSAEngine()),
        'OAEP-SHA256': () => OAEPEncoding.withSHA256(RSAEngine()),
      };

      for (final entry in attempts.entries) {
        try {
          final cipher = entry.value()
            ..init(false, PrivateKeyParameter<RSAPrivateKey>(privateKey));
          final out = _processInBlocks(cipher, encryptedBytes);
          final text = utf8.decode(out);
          print('✅ RSA decrypted with ${entry.key}');
          return text;
        } catch (e) {
          print('❌ RSA ${entry.key} failed: $e');
        }
      }
      return '';
    } catch (e, st) {
      print('Error in rsaDecrypt: $e');
      print(st);
      return '';
    }
  }

  /// Helper: decrypt RSA in blocks
  static Uint8List _processInBlocks(
    AsymmetricBlockCipher engine,
    Uint8List input,
  ) {
    final output = <int>[];
    final blockSize = engine.inputBlockSize;
    for (var offset = 0; offset < input.length; offset += blockSize) {
      final end = (offset + blockSize < input.length)
          ? offset + blockSize
          : input.length;
      final chunk = input.sublist(offset, end);
      output.addAll(engine.process(chunk));
    }
    return Uint8List.fromList(output);
  }
}

/// Reads the key strings that come from the API. Accepts:
///  - PEM  (-----BEGIN PUBLIC KEY----- / RSA PUBLIC KEY / PRIVATE KEY / RSA PRIVATE KEY)
///  - bare base64 DER (no header lines)
///  - C# XML  (<RSAKeyValue>...</RSAKeyValue>, from RSA.ToXmlString)
class KeyParser {
  KeyParser._();

  static RSAPublicKey publicKey(String source) {
    final s = source.trim();
    if (s.contains('<RSAKeyValue')) {
      return RSAPublicKey(_xmlInt(s, 'Modulus'), _xmlInt(s, 'Exponent'));
    }
    if (s.contains('-----BEGIN')) return CryptoUtils.rsaPublicKeyFromPem(s);
    return CryptoUtils.rsaPublicKeyFromPem(_pem('PUBLIC KEY', s));
  }

  static RSAPrivateKey privateKey(String source) {
    final s = source.trim();
    if (s.contains('<RSAKeyValue')) {
      return RSAPrivateKey(
        _xmlInt(s, 'Modulus'),
        _xmlInt(s, 'D'),
        _xmlInt(s, 'P'),
        _xmlInt(s, 'Q'),
      );
    }
    if (s.contains('-----BEGIN')) return CryptoUtils.rsaPrivateKeyFromPem(s);
    return CryptoUtils.rsaPrivateKeyFromPem(_pem('PRIVATE KEY', s));
  }

  static String _pem(String label, String b64) {
    final clean = b64.replaceAll(RegExp(r'\s'), '');
    final lines = RegExp('.{1,64}').allMatches(clean).map((m) => m.group(0)!);
    return '-----BEGIN $label-----\n${lines.join('\n')}\n-----END $label-----';
  }

  static BigInt _xmlInt(String xml, String tag) {
    final m = RegExp('<$tag>(.*?)</$tag>', dotAll: true).firstMatch(xml);
    if (m == null) throw FormatException('Missing <$tag> in XML key');
    var r = BigInt.zero;
    for (final b in base64.decode(m.group(1)!.trim())) {
      r = (r << 8) | BigInt.from(b);
    }
    return r;
  }
}
