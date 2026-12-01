import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:basic_utils/basic_utils.dart';
import 'package:pointycastle/export.dart';

/// RSA padding - MUST match the server. Change [CryptoService.padding] if needed.
enum RsaPadding { oaepSha256, oaepSha1, pkcs1 }

class CryptoService {
  CryptoService._();

  /// Default = RSA-OAEP / SHA-256  (C#: RSAEncryptionPadding.OaepSHA256)
  static RsaPadding padding = RsaPadding.oaepSha256;

  static final _rng = Random.secure();
  static const _ivLength = 12;
  static const _tagBits = 128;

  static Uint8List randomBytes(int length) =>
      Uint8List.fromList(List<int>.generate(length, (_) => _rng.nextInt(256)));

  // ---------------------------------------------------------------- AES-GCM
  /// AES-256-GCM. Output = base64( iv(12) || ciphertext || tag(16) )
  static String aesEncrypt(Uint8List key, String plainText) {
    final iv = randomBytes(_ivLength);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(
        true,
        AEADParameters(KeyParameter(key), _tagBits, iv, Uint8List(0)),
      );
    final enc = cipher.process(Uint8List.fromList(utf8.encode(plainText)));
    return base64.encode(Uint8List.fromList([...iv, ...enc]));
  }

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

  static String rsaEncrypt(RSAPublicKey key, Uint8List data) {
    final c = _rsa()..init(true, PublicKeyParameter<RSAPublicKey>(key));
    return base64.encode(c.process(data));
  }

  static Uint8List rsaDecrypt(RSAPrivateKey key, String payload) {
    final c = _rsa()..init(false, PrivateKeyParameter<RSAPrivateKey>(key));
    return c.process(base64.decode(payload));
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
