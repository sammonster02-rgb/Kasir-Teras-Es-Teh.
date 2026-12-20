import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';

String createSalt() {
  final random = Random.secure();
  return base64Url.encode(List<int>.generate(16, (_) => random.nextInt(256)));
}

String hashPin(String pin, String salt) =>
    sha256.convert(utf8.encode('$salt:$pin')).toString();

bool verifyPin(String pin, String salt, String hash) =>
    hashPin(pin, salt) == hash;
