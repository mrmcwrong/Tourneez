import 'dart:math';

const teamCodeLength = 8;
const coachCodeLength = 9;
const refereeCodeLength = 10;

const _alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';

final _lettersOnly = RegExp(r'^[A-Z]+$');

class AccessCodeException implements Exception {
  AccessCodeException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Keeps letters only, in uppercase, so "ab cd-ef" can be typed or pasted.
String normalizeAccessCode(String raw) {
  return raw.toUpperCase().replaceAll(RegExp(r'[^A-Z]'), '');
}

bool isTeamCode(String code) =>
    code.length == teamCodeLength && _lettersOnly.hasMatch(code);

bool isCoachCode(String code) =>
    code.length == coachCodeLength && _lettersOnly.hasMatch(code);

bool isRefereeCode(String code) =>
    code.length == refereeCodeLength && _lettersOnly.hasMatch(code);

bool isPortalCode(String code) =>
    isTeamCode(code) || isCoachCode(code) || isRefereeCode(code);

String generateAccessCode(int length, Random random, Set<String> used) {
  for (var attempt = 0; attempt < 200; attempt++) {
    final buffer = StringBuffer();
    for (var i = 0; i < length; i++) {
      buffer.write(_alphabet[random.nextInt(_alphabet.length)]);
    }
    final code = buffer.toString();
    if (used.add(code)) return code;
  }
  throw StateError('Could not generate a unique code.');
}

/// Stable letter code for older rows that were saved before codes existed.
String fallbackAccessCode(int id, int length) {
  final chars = List<String>.filled(length, 'A');
  var n = id.abs();
  for (var i = length - 1; i >= 0; i--) {
    chars[i] = _alphabet[n % _alphabet.length];
    n ~/= _alphabet.length;
  }
  return chars.join();
}
