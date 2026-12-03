import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:tourneez/data/backup.dart';
import 'package:tourneez/data/database.dart';
import 'package:tourneez/domain/access_codes.dart';

const portalSnapshotFormat = 'tourneez-portal-v1';

class PortalSnapshotException implements Exception {
  PortalSnapshotException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Builds the public family-site file from a full league backup.
///
/// Each team code and each referee code unlocks one encrypted backup. The
/// published file does not contain schedules, names, or codes in plaintext.
Future<String> buildPortalSnapshotJson(String backupJson) async {
  final assets = <String, String>{};
  final tables = await _extractAssets(_tablesFromBackup(backupJson), assets);
  final entries = <Map<String, String>>[];
  final claimed = <String>{};

  for (final team in tables['teams'] ?? const []) {
    final id = _int(team['id']);
    if (id == null) continue;
    final parent = normalizeAccessCode('${team['accessCode'] ?? ''}');
    if (isTeamCode(parent) && claimed.add(parent)) {
      entries.add(
        await _encrypt(parent, _teamSlice(tables, id, parent, forCoach: false)),
      );
    }
    final coach = normalizeAccessCode('${team['coachCode'] ?? ''}');
    if (isCoachCode(coach) && claimed.add(coach)) {
      entries.add(
        await _encrypt(coach, _teamSlice(tables, id, coach, forCoach: true)),
      );
    }
  }
  for (final referee in tables['referees'] ?? const []) {
    final code = normalizeAccessCode('${referee['accessCode'] ?? ''}');
    if (!isRefereeCode(code) || !claimed.add(code)) continue;
    final id = _int(referee['id']);
    if (id == null) continue;
    entries.add(await _encrypt(code, _refereeSlice(tables, id)));
  }

  return jsonEncode({
    'format': portalSnapshotFormat,
    'entries': entries,
    'assets': [
      for (final entry in assets.entries)
        await _encryptAsset(entry.key, entry.value),
    ],
  });
}

const _assetPrefix = 'tourneez-asset:';
final _assetRef = RegExp('"$_assetPrefix([0-9a-f]{64})"');

/// Logos and field maps are large and shared by many codes, so each one is
/// stored once, keyed by its own hash. Only a decrypted slice names that hash.
Future<Map<String, List<Map<String, dynamic>>>> _extractAssets(
  Map<String, List<Map<String, dynamic>>> tables,
  Map<String, String> assets,
) async {
  final out = <String, List<Map<String, dynamic>>>{};
  for (final entry in tables.entries) {
    final rows = <Map<String, dynamic>>[];
    for (final row in entry.value) {
      final next = <String, dynamic>{};
      for (final field in row.entries) {
        final value = field.value;
        if (value is String &&
            value.startsWith('data:') &&
            value.length > 256) {
          final hash = _hex((await Sha256().hash(utf8.encode(value))).bytes);
          assets[hash] = value;
          next[field.key] = '$_assetPrefix$hash';
        } else {
          next[field.key] = value;
        }
      }
      rows.add(next);
    }
    out[entry.key] = rows;
  }
  return out;
}

Future<Map<String, String>> _encryptAsset(String hash, String content) async {
  final box = await _aes.encrypt(
    utf8.encode(content),
    secretKey: SecretKey(_hexBytes(hash)),
  );
  return {
    'id': await _assetId(hash),
    'nonce': base64Encode(box.nonce),
    'mac': base64Encode(box.mac.bytes),
    'box': base64Encode(box.cipherText),
  };
}

Future<String> _assetId(String hash) async {
  final digest = await Sha256().hash(utf8.encode('$_assetPrefix$hash'));
  return _hex(digest.bytes.take(8).toList());
}

Future<String> _restoreAssets(String payload, Object? rawAssets) async {
  final hashes = {
    for (final match in _assetRef.allMatches(payload)) match.group(1)!,
  };
  if (hashes.isEmpty) return payload;
  final byId = <String, Map>{
    if (rawAssets is List)
      for (final entry in rawAssets)
        if (entry is Map) '${entry['id']}': entry,
  };
  final contents = <String, String>{};
  for (final hash in hashes) {
    final entry = byId[await _assetId(hash)];
    if (entry == null) continue;
    try {
      final clear = await _aes.decrypt(
        SecretBox(
          base64Decode('${entry['box']}'),
          nonce: base64Decode('${entry['nonce']}'),
          mac: Mac(base64Decode('${entry['mac']}')),
        ),
        secretKey: SecretKey(_hexBytes(hash)),
      );
      contents[hash] = utf8.decode(clear);
    } catch (_) {}
  }
  return payload.replaceAllMapped(_assetRef, (match) {
    final content = contents[match.group(1)!];
    return content == null ? 'null' : jsonEncode(content);
  });
}

String _hex(List<int> bytes) =>
    bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();

List<int> _hexBytes(String hex) => [
  for (var i = 0; i + 1 < hex.length; i += 2)
    int.parse(hex.substring(i, i + 2), radix: 16),
];

/// Returns the backup JSON for [code], or null when the code is not published.
Future<String?> decryptPortalPayload(String snapshotJson, String code) async {
  final normalized = normalizeAccessCode(code);
  if (!isPortalCode(normalized)) return null;
  late final Object? decoded;
  try {
    decoded = jsonDecode(snapshotJson);
  } catch (_) {
    throw PortalSnapshotException(
      'The family site returned an unreadable file.',
    );
  }
  if (decoded is! Map || decoded['format'] != portalSnapshotFormat) {
    throw PortalSnapshotException('The family site has an unexpected update.');
  }
  final entries = decoded['entries'];
  if (entries is! List) return null;
  final id = await _entryId(normalized);
  for (final entry in entries) {
    if (entry is! Map || entry['id'] != id) continue;
    return _restoreAssets(await _decrypt(normalized, entry), decoded['assets']);
  }
  return null;
}

Future<Map<String, String>> _encrypt(String code, String payload) async {
  final box = await _aes.encrypt(
    utf8.encode(payload),
    secretKey: await _keyFor(code),
  );
  return {
    'id': await _entryId(code),
    'nonce': base64Encode(box.nonce),
    'mac': base64Encode(box.mac.bytes),
    'box': base64Encode(box.cipherText),
  };
}

Future<String> _decrypt(String code, Map entry) async {
  try {
    final clear = await _aes.decrypt(
      SecretBox(
        base64Decode('${entry['box']}'),
        nonce: base64Decode('${entry['nonce']}'),
        mac: Mac(base64Decode('${entry['mac']}')),
      ),
      secretKey: await _keyFor(code),
    );
    return utf8.decode(clear);
  } catch (_) {
    throw PortalSnapshotException('That code could not be opened.');
  }
}

final _aes = AesGcm.with256bits();
final _kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 1200, bits: 256);

Future<SecretKey> _keyFor(String code) {
  return _kdf.deriveKey(
    secretKey: SecretKey(utf8.encode(code)),
    nonce: utf8.encode(portalSnapshotFormat),
  );
}

Future<String> _entryId(String code) async {
  final digest = await Sha256().hash(
    utf8.encode('$portalSnapshotFormat:$code'),
  );
  return digest.bytes
      .take(8)
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
}

Map<String, List<Map<String, dynamic>>> _tablesFromBackup(String backupJson) {
  final decoded = jsonDecode(backupJson);
  if (decoded is! Map) {
    throw PortalSnapshotException('League backup was not readable.');
  }
  final raw = decoded['tables'];
  if (raw is! Map) {
    throw PortalSnapshotException('League backup is missing its tables.');
  }
  return {
    for (final entry in raw.entries)
      entry.key.toString(): [
        if (entry.value is List)
          for (final row in entry.value as List)
            if (row is Map) Map<String, dynamic>.from(row),
      ],
  };
}

String _teamSlice(
  Map<String, List<Map<String, dynamic>>> tables,
  int teamId,
  String code, {
  required bool forCoach,
}) {
  final divisionIds = <int>{
    for (final row in tables['divisionTeams'] ?? const [])
      if (_int(row['teamId']) == teamId) ?_int(row['divisionId']),
  };
  final leagueIds = <int>{
    for (final row in tables['divisions'] ?? const [])
      if (divisionIds.contains(_int(row['id']))) ?_int(row['leagueId']),
  };
  final tournamentIds = <int>{
    for (final row in tables['tournaments'] ?? const [])
      if (leagueIds.contains(_int(row['leagueId']))) ?_int(row['id']),
    for (final row in tables['tournamentTeams'] ?? const [])
      if (_int(row['teamId']) == teamId) ?_int(row['tournamentId']),
  };
  leagueIds.addAll([
    for (final row in tables['tournaments'] ?? const [])
      if (tournamentIds.contains(_int(row['id']))) ?_int(row['leagueId']),
  ]);
  final fullDivisionIds = <int>{
    for (final row in tables['divisions'] ?? const [])
      if (leagueIds.contains(_int(row['leagueId']))) ?_int(row['id']),
  };
  final teamIds = <int>{teamId};
  for (final row in tables['divisionTeams'] ?? const []) {
    if (fullDivisionIds.contains(_int(row['divisionId']))) {
      final id = _int(row['teamId']);
      if (id != null) teamIds.add(id);
    }
  }
  for (final row in tables['tournamentTeams'] ?? const []) {
    if (tournamentIds.contains(_int(row['tournamentId']))) {
      final id = _int(row['teamId']);
      if (id != null) teamIds.add(id);
    }
  }
  tournamentIds.addAll([
    for (final row in tables['tournaments'] ?? const [])
      if (leagueIds.contains(_int(row['leagueId']))) ?_int(row['id']),
  ]);

  final usedCodes = <String>{code};
  final teams = [
    for (final row in tables['teams'] ?? const [])
      if (teamIds.contains(_int(row['id'])))
        _disguiseTeamCode(row, teamId, code, usedCodes, forCoach: forCoach),
  ];
  final leagues = [
    for (final row in tables['leagues'] ?? const <Map<String, dynamic>>[])
      if (leagueIds.contains(_int(row['id']))) row,
  ];
  return _encodeSlice(
    tables,
    teams: teams,
    leagues: leagues,
    divisionIds: fullDivisionIds,
    tournamentIds: tournamentIds,
    teamIds: teamIds,
    refereeIds: const {},
    includeReferees: false,
    onlyTeamNotices: teamId,
  );
}

/// One official's games: the leagues they are linked to, plus any event where
/// they hold an assignment. Other officials are left out.
String _refereeSlice(
  Map<String, List<Map<String, dynamic>>> tables,
  int refereeId,
) {
  final assignedMatchIds = <int>{
    for (final row in tables['matchReferees'] ?? const [])
      if (_int(row['refereeId']) == refereeId) ?_int(row['matchId']),
  };
  final tournamentIds = <int>{
    for (final row in tables['matches'] ?? const [])
      if (assignedMatchIds.contains(_int(row['id'])))
        ?_int(row['tournamentId']),
  };
  final leagueIds = <int>{
    for (final row in tables['refereeLeagueLinks'] ?? const [])
      if (_int(row['refereeId']) == refereeId) ?_int(row['leagueId']),
    for (final row in tables['tournaments'] ?? const [])
      if (tournamentIds.contains(_int(row['id']))) ?_int(row['leagueId']),
  };
  tournamentIds.addAll([
    for (final row in tables['tournaments'] ?? const [])
      if (leagueIds.contains(_int(row['leagueId']))) ?_int(row['id']),
  ]);
  final divisionIds = <int>{
    for (final row in tables['divisions'] ?? const [])
      if (leagueIds.contains(_int(row['leagueId']))) ?_int(row['id']),
  };
  final teamIds = <int>{};
  for (final row in tables['divisionTeams'] ?? const []) {
    if (divisionIds.contains(_int(row['divisionId']))) {
      final id = _int(row['teamId']);
      if (id != null) teamIds.add(id);
    }
  }
  for (final row in tables['tournamentTeams'] ?? const []) {
    if (tournamentIds.contains(_int(row['tournamentId']))) {
      final id = _int(row['teamId']);
      if (id != null) teamIds.add(id);
    }
  }
  final usedCodes = <String>{};
  final teams = [
    for (final row in tables['teams'] ?? const [])
      if (teamIds.contains(_int(row['id'])))
        _with(row, {
          'accessCode': _disguise(
            _int(row['id']) ?? 0,
            teamCodeLength,
            usedCodes,
          ),
          'coachCode': _disguise(
            _int(row['id']) ?? 0,
            coachCodeLength,
            usedCodes,
          ),
        }),
  ];
  final leagues = [
    for (final row in tables['leagues'] ?? const <Map<String, dynamic>>[])
      if (leagueIds.contains(_int(row['id']))) row,
  ];
  return _encodeSlice(
    tables,
    teams: teams,
    leagues: leagues,
    divisionIds: divisionIds,
    tournamentIds: tournamentIds,
    teamIds: teamIds,
    refereeIds: {refereeId},
    includeReferees: true,
    leagueNoticesOnly: true,
  );
}

String _encodeSlice(
  Map<String, List<Map<String, dynamic>>> tables, {
  required List<Map<String, dynamic>> teams,
  required List<Map<String, dynamic>> leagues,
  required Set<int> divisionIds,
  required Set<int> tournamentIds,
  required Set<int> teamIds,
  required Set<int> refereeIds,
  required bool includeReferees,
  int? onlyTeamNotices,
  bool leagueNoticesOnly = false,
}) {
  final matches = <Map<String, dynamic>>[
    for (final row in tables['matches'] ?? const <Map<String, dynamic>>[])
      if (tournamentIds.contains(_int(row['tournamentId']))) row,
  ];
  final venueIds = <int>{
    for (final row in matches) ?_int(row['venueId']),
    for (final row in teams) ?_int(row['homeVenueId']),
  };
  for (final row in tables['venues'] ?? const []) {
    if (venueIds.contains(_int(row['id']))) {
      final parent = _int(row['parentVenueId']);
      if (parent != null) venueIds.add(parent);
    }
  }
  final envelope = buildBackupEnvelope(
    schemaVersion: tourneezSchemaVersion,
    tables: {
      'teams': teams,
      'teamLists': const [],
      'teamListMembers': const [],
      'leagues': leagues,
      'divisions': [
        for (final row in tables['divisions'] ?? const [])
          if (divisionIds.contains(_int(row['id']))) row,
      ],
      'divisionTeams': [
        for (final row in tables['divisionTeams'] ?? const [])
          if (divisionIds.contains(_int(row['divisionId'])) &&
              teamIds.contains(_int(row['teamId'])))
            row,
      ],
      'tournaments': [
        for (final row in tables['tournaments'] ?? const [])
          if (tournamentIds.contains(_int(row['id']))) row,
      ],
      'tournamentTeams': [
        for (final row in tables['tournamentTeams'] ?? const [])
          if (tournamentIds.contains(_int(row['tournamentId'])) &&
              teamIds.contains(_int(row['teamId'])))
            row,
      ],
      'matches': matches,
      'venues': [
        for (final row in tables['venues'] ?? const [])
          if (venueIds.contains(_int(row['id']))) row,
      ],
      'notifications': [
        for (final row in tables['notifications'] ?? const [])
          if (_keepNotice(
            row,
            leagues,
            onlyTeamNotices: onlyTeamNotices,
            leagueNoticesOnly: leagueNoticesOnly,
          ))
            row,
      ],
      'referees': [
        if (includeReferees)
          for (final row in tables['referees'] ?? const [])
            if (refereeIds.contains(_int(row['id'])))
              _with(row, {'phone': null, 'email': null, 'notes': null}),
      ],
      'refereeLeagueLinks': [
        if (includeReferees)
          for (final row in tables['refereeLeagueLinks'] ?? const [])
            if (refereeIds.contains(_int(row['refereeId'])) &&
                leagues.any(
                  (league) => _int(league['id']) == _int(row['leagueId']),
                ))
              row,
      ],
      'refereeAvailability': [
        if (includeReferees)
          for (final row in tables['refereeAvailability'] ?? const [])
            if (refereeIds.contains(_int(row['refereeId']))) row,
      ],
      'matchReferees': [
        if (includeReferees)
          for (final row in tables['matchReferees'] ?? const [])
            if (refereeIds.contains(_int(row['refereeId'])) &&
                matches.any(
                  (match) => _int(match['id']) == _int(row['matchId']),
                ))
              row,
      ],
    },
  );
  return jsonEncode(envelope);
}

Map<String, dynamic> _disguiseTeamCode(
  Map<String, dynamic> row,
  int subjectId,
  String subjectCode,
  Set<String> used, {
  required bool forCoach,
}) {
  final id = _int(row['id']) ?? 0;
  if (id == subjectId) {
    return _with(row, {
      'accessCode': forCoach
          ? _disguise(id, teamCodeLength, used)
          : subjectCode,
      'coachCode': forCoach
          ? subjectCode
          : _disguise(id, coachCodeLength, used),
    });
  }
  return _with(row, {
    'accessCode': _disguise(id, teamCodeLength, used),
    'coachCode': _disguise(id, coachCodeLength, used),
  });
}

String _disguise(int id, int length, Set<String> used) {
  var salt = 1;
  while (true) {
    final code = fallbackAccessCode(id + salt * 7919, length);
    if (used.add(code)) return code;
    salt++;
  }
}

Map<String, dynamic> _with(
  Map<String, dynamic> row,
  Map<String, Object?> changes,
) {
  return {...row, ...changes};
}

bool _keepNotice(
  Map<String, dynamic> row,
  List<Map<String, dynamic>> leagues, {
  int? onlyTeamNotices,
  bool leagueNoticesOnly = false,
}) {
  final leagueId = _int(row['leagueId']);
  final noteTeam = _int(row['teamId']);
  final inLeague = leagues.any((league) => _int(league['id']) == leagueId);
  if (leagueNoticesOnly) return inLeague && noteTeam == null;
  if (onlyTeamNotices != null && noteTeam == onlyTeamNotices) return true;
  return inLeague && noteTeam == null;
}

int? _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.round();
  return null;
}
