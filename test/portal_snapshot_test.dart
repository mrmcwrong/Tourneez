import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tourneez/data/database.dart';
import 'package:tourneez/data/portal_snapshot.dart';
import 'package:tourneez/data/repository.dart';
import 'package:tourneez/domain/access_codes.dart';
import 'package:tourneez/domain/models.dart';

void main() {
  test('codes are letters of the right length', () {
    expect(isTeamCode('ABCD1234'), isFalse);
    expect(isTeamCode(normalizeAccessCode('abcd efgh')), isTrue);
    expect(isCoachCode(normalizeAccessCode('abcdefghi')), isTrue);
    expect(isCoachCode('ABCDEFGH'), isFalse);
    expect(normalizeAccessCode('ab-cd efgh'), 'ABCDEFGH');
    expect(isRefereeCode('ABCDEFGHIJ'), isTrue);
    expect(isRefereeCode('ABCDEFGH'), isFalse);
  });

  test('team and referee codes round-trip through a locked snapshot', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = TourneezRepository(db);

    final alphaId = await repo.createTeam(name: 'Alpha FC');
    final betaId = await repo.createTeam(name: 'Beta United');
    final alpha = (await repo.getTeam(alphaId))!;
    final beta = (await repo.getTeam(betaId))!;
    expect(alpha.accessCode, hasLength(teamCodeLength));
    expect(alpha.coachCode, hasLength(coachCodeLength));
    expect(beta.accessCode, hasLength(teamCodeLength));
    expect(beta.coachCode, hasLength(coachCodeLength));
    expect(alpha.accessCode, isNot(beta.accessCode));
    expect(alpha.coachCode, isNot(beta.coachCode));

    final leagueId = await repo.createLeague(
      name: 'City League',
      divisionNames: const ['First'],
      format: TournamentFormat.roundRobin,
      config: const TournamentConfig(meetingsPerPair: 1),
    );
    final rileyId = await repo.createReferee(displayName: 'Riley Ref');
    final samId = await repo.createReferee(displayName: 'Sam Whistle');
    await repo.setLeagueReferee(
      leagueId: leagueId,
      refereeId: rileyId,
      linked: true,
    );
    await repo.setLeagueReferee(
      leagueId: leagueId,
      refereeId: samId,
      linked: true,
    );
    final riley = (await repo.getReferee(rileyId))!;
    final sam = (await repo.getReferee(samId))!;
    expect(riley.accessCode, hasLength(refereeCodeLength));
    expect(sam.accessCode, hasLength(refereeCodeLength));
    expect(riley.accessCode, isNot(sam.accessCode));
    await repo.setRefereeAccessCode(id: rileyId, code: 'rileycodex');
    expect(
      () => repo.setRefereeAccessCode(id: samId, code: 'rileycodex'),
      throwsA(isA<AccessCodeException>()),
    );
    final rileyCode = (await repo.getReferee(rileyId))!.accessCode;
    expect(rileyCode, 'RILEYCODEX');

    await repo.setTeamAccessCode(id: alphaId, code: 'parentxx');
    await repo.setTeamCoachCode(id: alphaId, code: 'coachcode');
    expect(
      () => repo.setTeamAccessCode(id: betaId, code: 'parentxx'),
      throwsA(isA<AccessCodeException>()),
    );
    expect(
      () => repo.setTeamCoachCode(id: betaId, code: 'coachcode'),
      throwsA(isA<AccessCodeException>()),
    );
    final renamed = (await repo.getTeam(alphaId))!;
    expect(renamed.accessCode, 'PARENTXX');
    expect(renamed.coachCode, 'COACHCODE');

    final snapshot = await buildPortalSnapshotJson(
      await repo.exportBackupJson(),
    );
    expect(snapshot.contains('Alpha FC'), isFalse);
    expect(snapshot.contains(renamed.accessCode), isFalse);
    expect(snapshot.contains(renamed.coachCode), isFalse);
    expect(snapshot.contains(rileyCode), isFalse);
    expect(snapshot.contains('Riley Ref'), isFalse);

    final teamPayload = await decryptPortalPayload(
      snapshot,
      renamed.accessCode,
    );
    expect(teamPayload, isNotNull);
    expect(teamPayload, contains('Alpha FC'));
    expect(teamPayload, contains(renamed.accessCode));
    expect(teamPayload, isNot(contains(renamed.coachCode)));
    expect(teamPayload, isNot(contains(beta.accessCode)));
    expect(teamPayload, isNot(contains(rileyCode)));
    expect(teamPayload, isNot(contains('Riley Ref')));

    final coachPayload = await decryptPortalPayload(
      snapshot,
      renamed.coachCode,
    );
    expect(coachPayload, isNotNull);
    expect(coachPayload, contains('Alpha FC'));
    expect(coachPayload, contains(renamed.coachCode));
    expect(coachPayload, isNot(contains(renamed.accessCode)));
    expect(coachPayload, isNot(contains(beta.coachCode)));

    final refereePayload = await decryptPortalPayload(snapshot, rileyCode);
    expect(refereePayload, isNotNull);
    expect(refereePayload, contains('City League'));
    expect(refereePayload, contains('Riley Ref'));
    expect(refereePayload, contains(rileyCode));
    expect(refereePayload, isNot(contains('Sam Whistle')));
    expect(refereePayload, isNot(contains(sam.accessCode)));
    expect(refereePayload, isNot(contains(renamed.accessCode)));
    expect(refereePayload, isNot(contains(renamed.coachCode)));

    final samPayload = await decryptPortalPayload(snapshot, sam.accessCode);
    expect(samPayload, contains('Sam Whistle'));
    expect(samPayload, isNot(contains('Riley Ref')));

    expect(await decryptPortalPayload(snapshot, 'ZZZZZZZZ'), isNull);
  });
}
