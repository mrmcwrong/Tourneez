import 'package:http/http.dart' as http;
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/data/portal_snapshot.dart';
import 'package:tourneez/data/repository.dart';
import 'package:tourneez/domain/access_codes.dart';
import 'package:tourneez/domain/models.dart';

const portalCodeKey = 'portal_access_code';

class PortalCodeException implements Exception {
  PortalCodeException(this.message, {this.isNetwork = false});

  final String message;
  final bool isNetwork;

  @override
  String toString() => message;
}

class PortalUnlock {
  const PortalUnlock({
    required this.code,
    required this.role,
    this.team,
    this.referee,
  });

  final String code;
  final AppRole role;
  final Team? team;
  final Referee? referee;

  bool get isTeam => team != null;
  bool get isReferee => role == AppRole.referee;
}

Future<String> fetchFamilySnapshot() async {
  final uri = Uri.parse(
    '${AppKind.snapshotUrl}?t=${DateTime.now().millisecondsSinceEpoch}',
  );
  try {
    final response = await http
        .get(uri, headers: const {'cache-control': 'no-cache'})
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      throw PortalCodeException(
        'The family site could not be loaded (${response.statusCode}).',
        isNetwork: true,
      );
    }
    return response.body;
  } on PortalCodeException {
    rethrow;
  } catch (_) {
    throw PortalCodeException(
      'Could not reach the family site. Check your connection and try again.',
      isNetwork: true,
    );
  }
}

/// Downloads the public snapshot, unlocks [code], and replaces the family
/// database with that slice only.
Future<PortalUnlock> unlockPortalCode(
  TourneezRepository repo,
  String rawCode,
) async {
  final code = normalizeAccessCode(rawCode);
  if (!isPortalCode(code)) {
    throw PortalCodeException(
      'Enter an 8-letter parent code, a 9-letter coach code, or a 10-letter referee code.',
    );
  }
  final snapshot = await fetchFamilySnapshot();
  final payload = await decryptPortalPayload(snapshot, code);
  if (payload == null) {
    throw PortalCodeException(
      'That code is not active. Check it with your league, then try again.',
    );
  }
  await repo.restoreBackupJson(payload);
  if (isTeamCode(code)) {
    final team = await repo.teamByAccessCode(code);
    if (team == null) {
      throw PortalCodeException(
        'That code is not active. Check it with your league, then try again.',
      );
    }
    return PortalUnlock(code: code, role: AppRole.parent, team: team);
  }
  if (isCoachCode(code)) {
    final team = await repo.teamByCoachCode(code);
    if (team == null) {
      throw PortalCodeException(
        'That code is not active. Check it with your league, then try again.',
      );
    }
    return PortalUnlock(code: code, role: AppRole.coach, team: team);
  }
  final referee = await repo.refereeByAccessCode(code);
  if (referee == null) {
    throw PortalCodeException(
      'That code is not active. Check it with your league, then try again.',
    );
  }
  return PortalUnlock(code: code, role: AppRole.referee, referee: referee);
}
