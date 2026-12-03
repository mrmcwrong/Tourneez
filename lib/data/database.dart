import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tourneez/domain/access_codes.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/domain/series_score.dart';

part 'database.g.dart';

/// Keep in sync with [AppDatabase.schemaVersion] and docs/SCHEMA_PLAN.md.
const tourneezSchemaVersion = 17;

class TeamsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  TextColumn get logoPath => text().nullable()();
  IntColumn get colorArgb =>
      integer().withDefault(const Constant(0xFF0B6E4F))();
  IntColumn get powerRating => integer().withDefault(const Constant(50))();

  /// Denormalized display label synced from [homeVenueId] when set.
  TextColumn get homeLocation => text().nullable()();

  /// Soft FK to [VenuesTable] — optional home ground / field.
  IntColumn get homeVenueId => integer().nullable()();

  /// White disc behind the logo on the parent page. Off when it clashes.
  BoolColumn get showLogoCircle =>
      boolean().withDefault(const Constant(true))();

  /// Kit worn when this team is home. Falls back to [colorArgb] in the UI.
  IntColumn get homeJerseyArgb => integer().nullable()();

  /// Kit worn when this team is away. Falls back to white in the UI.
  IntColumn get awayJerseyArgb => integer().nullable()();

  /// Optional third kit. Null until the manager adds one.
  IntColumn get thirdJerseyArgb => integer().nullable()();

  /// Optional fourth kit. Null until the manager adds one.
  IntColumn get fourthJerseyArgb => integer().nullable()();
  IntColumn get titlesWon => integer().withDefault(const Constant(0))();

  /// JSON array of title names, e.g. `["Premier League S1","Cup Final"]`.
  TextColumn get titlesJson => text().withDefault(const Constant('[]'))();
  IntColumn get promotionsWon => integer().withDefault(const Constant(0))();
  IntColumn get relegations => integer().withDefault(const Constant(0))();
  IntColumn get careerPlayed => integer().withDefault(const Constant(0))();
  IntColumn get careerWon => integer().withDefault(const Constant(0))();
  IntColumn get careerDrawn => integer().withDefault(const Constant(0))();
  IntColumn get careerLost => integer().withDefault(const Constant(0))();
  IntColumn get careerGoalsFor => integer().withDefault(const Constant(0))();
  IntColumn get careerGoalsAgainst =>
      integer().withDefault(const Constant(0))();

  /// 8-letter parent code.
  TextColumn get accessCode => text().withDefault(const Constant(''))();

  /// 9-letter coach code.
  TextColumn get coachCode => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class TeamListsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class TeamListMembersTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get listId =>
      integer().references(TeamListsTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get teamId =>
      integer().references(TeamsTable, #id, onDelete: KeyAction.cascade)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {listId, teamId},
  ];
}

class LeaguesTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get status => text()(); // LeagueStatus.name
  TextColumn get format => text().withDefault(const Constant('roundRobin'))();
  TextColumn get configJson => text().withDefault(const Constant('{}'))();
  IntColumn get promoteCount => integer().withDefault(const Constant(2))();
  IntColumn get relegateCount => integer().withDefault(const Constant(2))();
  BoolColumn get promoRelegEnabled =>
      boolean().withDefault(const Constant(true))();
  IntColumn get pointsForWin => integer().withDefault(const Constant(3))();
  IntColumn get pointsForDraw => integer().withDefault(const Constant(1))();
  IntColumn get meetingsPerPair => integer().withDefault(const Constant(2))();
  IntColumn get seasonNumber => integer().withDefault(const Constant(1))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().nullable()();
}

class DivisionsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get leagueId =>
      integer().references(LeaguesTable, #id, onDelete: KeyAction.cascade)();
  TextColumn get name => text().withLength(min: 1, max: 80)();
  IntColumn get tierIndex => integer()();
  IntColumn get currentTournamentId => integer().nullable()();
}

class DivisionTeamsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get divisionId =>
      integer().references(DivisionsTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get teamId =>
      integer().references(TeamsTable, #id, onDelete: KeyAction.cascade)();

  @override
  List<Set<Column>> get uniqueKeys => [
    {divisionId, teamId},
  ];
}

class TournamentsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get format => text()(); // TournamentFormat.name
  TextColumn get status => text()(); // TournamentStatus.name
  TextColumn get configJson => text()();
  IntColumn get leagueId => integer().nullable()();
  IntColumn get divisionId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().nullable()();
}

class TournamentTeamsTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get tournamentId => integer().references(
    TournamentsTable,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get teamId =>
      integer().references(TeamsTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get seed => integer().nullable()();
  TextColumn get groupLabel => text().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {tournamentId, teamId},
  ];
}

class MatchesTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get tournamentId => integer().references(
    TournamentsTable,
    #id,
    onDelete: KeyAction.cascade,
  )();
  IntColumn get round => integer()();
  TextColumn get stage => text()();
  TextColumn get groupLabel => text().nullable()();
  IntColumn get bracketSlot => integer().nullable()();
  IntColumn get homeTeamId => integer().nullable()();
  IntColumn get awayTeamId => integer().nullable()();
  IntColumn get homeScore => integer().nullable()();
  IntColumn get awayScore => integer().nullable()();
  TextColumn get status => text()();
  IntColumn get winnerAdvancesTo => integer().nullable()();
  IntColumn get loserAdvancesTo => integer().nullable()();
  TextColumn get location => text().nullable()();

  /// Kickoff datetime (local wall clock stored as UTC millis via Drift).
  DateTimeColumn get scheduledAt => dateTime().nullable()();

  /// Planned match length; UI defaults to 90 when null.
  IntColumn get durationMinutes => integer().nullable()();

  /// Soft FK to [VenuesTable] — preferred over free-text [location].
  IntColumn get venueId => integer().nullable()();
  TextColumn get seriesJson => text().nullable()();

  /// Jersey actually worn by the home side for this fixture.
  IntColumn get homeJerseyArgb => integer().nullable()();

  /// Jersey actually worn by the away side for this fixture.
  IntColumn get awayJerseyArgb => integer().nullable()();

  /// Manager dismissed a "confusing colors" warning for this fixture.
  BoolColumn get jerseyConflictDismissed =>
      boolean().withDefault(const Constant(false))();
}

class NotificationsTable extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `league` or `team`.
  TextColumn get scope => text()();
  IntColumn get leagueId => integer().nullable()();
  IntColumn get teamId => integer().nullable()();
  TextColumn get title => text().withLength(min: 1, max: 120)();
  TextColumn get body => text()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  TextColumn get createdByRole => text()();
}

class RefereesTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get displayName => text().withLength(min: 1, max: 80)();
  TextColumn get phone => text().nullable()();
  TextColumn get email => text().nullable()();
  TextColumn get notes => text().nullable()();
  BoolColumn get active => boolean().withDefault(const Constant(true))();

  /// 10-letter code this official enters in the family app.
  TextColumn get accessCode => text().withDefault(const Constant(''))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class RefereeLeagueLinksTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get refereeId =>
      integer().references(RefereesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get leagueId =>
      integer().references(LeaguesTable, #id, onDelete: KeyAction.cascade)();
  BoolColumn get allDivisions => boolean().withDefault(const Constant(true))();

  /// JSON array of division ids when [allDivisions] is false.
  TextColumn get divisionIdsJson => text().withDefault(const Constant('[]'))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {refereeId, leagueId},
  ];
}

class RefereeAvailabilityTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get refereeId =>
      integer().references(RefereesTable, #id, onDelete: KeyAction.cascade)();

  /// 0 = Monday … 6 = Sunday. Null when [specificDate] is a one-off window.
  IntColumn get weekday => integer().nullable()();
  DateTimeColumn get specificDate => dateTime().nullable()();
  IntColumn get startMinutes => integer()();
  IntColumn get endMinutes => integer()();
}

class MatchRefereesTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get matchId =>
      integer().references(MatchesTable, #id, onDelete: KeyAction.cascade)();
  IntColumn get refereeId =>
      integer().references(RefereesTable, #id, onDelete: KeyAction.cascade)();

  /// `center` or `assistant`.
  TextColumn get role => text()();

  /// `assigned`, `confirmed`, or `declined`.
  TextColumn get status => text().withDefault(const Constant('assigned'))();

  @override
  List<Set<Column>> get uniqueKeys => [
    {matchId, refereeId},
  ];
}

/// Sites and fields. Top-level rows are standalone venues or complexes;
/// children (`parentVenueId` set) are named fields at that complex.
class VenuesTable extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 120)();
  TextColumn get address => text().nullable()();
  TextColumn get mapUrl => text().nullable()();
  TextColumn get notes => text().nullable()();

  /// Optional PNG/JPEG site map (data URL) — useful for multi-field complexes.
  TextColumn get layoutImagePath => text().nullable()();
  IntColumn get parentVenueId => integer().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

@DriftDatabase(
  tables: [
    TeamsTable,
    TeamListsTable,
    TeamListMembersTable,
    LeaguesTable,
    DivisionsTable,
    DivisionTeamsTable,
    TournamentsTable,
    TournamentTeamsTable,
    MatchesTable,
    VenuesTable,
    NotificationsTable,
    RefereesTable,
    RefereeLeagueLinksTable,
    RefereeAvailabilityTable,
    MatchRefereesTable,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  /// Separate file from the league app so a family install cannot open it.
  AppDatabase.portal() : super(_openConnection('tourneez_portal'));

  @override
  int get schemaVersion => tourneezSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.addColumn(matchesTable, matchesTable.loserAdvancesTo);
      }
      if (from < 3) {
        await m.addColumn(teamsTable, teamsTable.colorArgb);
        await m.addColumn(teamsTable, teamsTable.powerRating);
      }
      if (from < 4) {
        await m.addColumn(teamsTable, teamsTable.homeLocation);
        await m.addColumn(matchesTable, matchesTable.location);
      }
      if (from < 5) {
        await m.createTable(teamListsTable);
        await m.createTable(teamListMembersTable);
        await m.createTable(leaguesTable);
        await m.createTable(divisionsTable);
        await m.createTable(divisionTeamsTable);
        await m.addColumn(tournamentsTable, tournamentsTable.leagueId);
        await m.addColumn(tournamentsTable, tournamentsTable.divisionId);
      }
      if (from < 6) {
        await m.addColumn(teamsTable, teamsTable.titlesWon);
        await m.addColumn(teamsTable, teamsTable.promotionsWon);
        await m.addColumn(teamsTable, teamsTable.relegations);
        await m.addColumn(teamsTable, teamsTable.careerPlayed);
        await m.addColumn(teamsTable, teamsTable.careerWon);
        await m.addColumn(teamsTable, teamsTable.careerDrawn);
        await m.addColumn(teamsTable, teamsTable.careerLost);
        await m.addColumn(teamsTable, teamsTable.careerGoalsFor);
        await m.addColumn(teamsTable, teamsTable.careerGoalsAgainst);
        await m.addColumn(leaguesTable, leaguesTable.format);
        await m.addColumn(leaguesTable, leaguesTable.configJson);
        await m.addColumn(leaguesTable, leaguesTable.promoRelegEnabled);
      }
      if (from < 7) {
        await m.addColumn(teamsTable, teamsTable.titlesJson);
        // Backfill placeholder title names from legacy count.
        final rows = await select(teamsTable).get();
        for (final row in rows) {
          if (row.titlesWon <= 0) continue;
          final titles = [for (var i = 1; i <= row.titlesWon; i++) 'Title $i'];
          await (update(teamsTable)..where((t) => t.id.equals(row.id))).write(
            TeamsTableCompanion(titlesJson: Value(jsonEncode(titles))),
          );
        }
      }
      if (from < 8) {
        await m.addColumn(matchesTable, matchesTable.seriesJson);
      }
      if (from < 9) {
        await m.addColumn(matchesTable, matchesTable.scheduledAt);
        await m.addColumn(matchesTable, matchesTable.durationMinutes);
      }
      if (from < 10) {
        await m.createTable(venuesTable);
        await m.addColumn(matchesTable, matchesTable.venueId);
      }
      if (from < 11) {
        await m.addColumn(teamsTable, teamsTable.homeVenueId);
      }
      if (from < 12) {
        await m.addColumn(teamsTable, teamsTable.showLogoCircle);
      }
      if (from < 13) {
        await m.addColumn(teamsTable, teamsTable.homeJerseyArgb);
        await m.addColumn(teamsTable, teamsTable.awayJerseyArgb);
        await m.addColumn(matchesTable, matchesTable.homeJerseyArgb);
        await m.addColumn(matchesTable, matchesTable.awayJerseyArgb);
        await m.addColumn(matchesTable, matchesTable.jerseyConflictDismissed);
        await m.createTable(notificationsTable);
        await m.createTable(refereesTable);
        await m.createTable(refereeLeagueLinksTable);
        await m.createTable(refereeAvailabilityTable);
        await m.createTable(matchRefereesTable);
      }
      if (from < 14) {
        await m.addColumn(teamsTable, teamsTable.thirdJerseyArgb);
        await m.addColumn(teamsTable, teamsTable.fourthJerseyArgb);
      }
      if (from < 15) {
        await m.addColumn(teamsTable, teamsTable.accessCode);
      }
      if (from < 16) {
        await m.addColumn(teamsTable, teamsTable.coachCode);
      }
      if (from < 17) {
        await m.addColumn(refereesTable, refereesTable.accessCode);
        await customStatement('DROP INDEX IF EXISTS idx_leagues_referee_code');
      }
    },
    beforeOpen: (details) async {
      // SQLite keeps FKs off unless enabled per connection.
      await customStatement('PRAGMA foreign_keys = ON');
      await purgeOrphanRows();
      await _backfillAccessCodes();
    },
  );

  /// Removes leftover child rows after deletes when FKs were not enforced.
  Future<void> purgeOrphanRows() async {
    await customStatement(
      'DELETE FROM matches_table WHERE tournament_id NOT IN '
      '(SELECT id FROM tournaments_table)',
    );
    await customStatement(
      'DELETE FROM tournament_teams_table WHERE tournament_id NOT IN '
      '(SELECT id FROM tournaments_table)',
    );
    await customStatement(
      'DELETE FROM tournament_teams_table WHERE team_id NOT IN '
      '(SELECT id FROM teams_table)',
    );
    await customStatement(
      'DELETE FROM divisions_table WHERE league_id NOT IN '
      '(SELECT id FROM leagues_table)',
    );
    await customStatement(
      'DELETE FROM division_teams_table WHERE division_id NOT IN '
      '(SELECT id FROM divisions_table)',
    );
    await customStatement(
      'DELETE FROM division_teams_table WHERE team_id NOT IN '
      '(SELECT id FROM teams_table)',
    );
    await customStatement(
      'DELETE FROM team_list_members_table WHERE list_id NOT IN '
      '(SELECT id FROM team_lists_table)',
    );
    await customStatement(
      'DELETE FROM team_list_members_table WHERE team_id NOT IN '
      '(SELECT id FROM teams_table)',
    );
    await customStatement(
      'UPDATE divisions_table SET current_tournament_id = NULL '
      'WHERE current_tournament_id IS NOT NULL '
      'AND current_tournament_id NOT IN (SELECT id FROM tournaments_table)',
    );
    await customStatement(
      'UPDATE tournaments_table SET league_id = NULL '
      'WHERE league_id IS NOT NULL '
      'AND league_id NOT IN (SELECT id FROM leagues_table)',
    );
    await customStatement(
      'UPDATE tournaments_table SET division_id = NULL '
      'WHERE division_id IS NOT NULL '
      'AND division_id NOT IN (SELECT id FROM divisions_table)',
    );
    await customStatement(
      'UPDATE matches_table SET venue_id = NULL '
      'WHERE venue_id IS NOT NULL '
      'AND venue_id NOT IN (SELECT id FROM venues_table)',
    );
    await customStatement(
      'DELETE FROM notifications_table WHERE league_id IS NOT NULL '
      'AND league_id NOT IN (SELECT id FROM leagues_table)',
    );
    await customStatement(
      'DELETE FROM notifications_table WHERE team_id IS NOT NULL '
      'AND team_id NOT IN (SELECT id FROM teams_table)',
    );
    await customStatement(
      'DELETE FROM referee_league_links_table WHERE referee_id NOT IN '
      '(SELECT id FROM referees_table)',
    );
    await customStatement(
      'DELETE FROM referee_league_links_table WHERE league_id NOT IN '
      '(SELECT id FROM leagues_table)',
    );
    await customStatement(
      'DELETE FROM referee_availability_table WHERE referee_id NOT IN '
      '(SELECT id FROM referees_table)',
    );
    await customStatement(
      'DELETE FROM match_referees_table WHERE match_id NOT IN '
      '(SELECT id FROM matches_table)',
    );
    await customStatement(
      'DELETE FROM match_referees_table WHERE referee_id NOT IN '
      '(SELECT id FROM referees_table)',
    );
  }

  Future<void> _backfillAccessCodes() async {
    final random = Random.secure();
    final teams = await select(teamsTable).get();
    final teamCodes = <String>{};
    final teamsToKeep = <int>{};
    for (final row in teams) {
      if (isTeamCode(row.accessCode) && teamCodes.add(row.accessCode)) {
        teamsToKeep.add(row.id);
      }
    }
    for (final row in teams) {
      if (teamsToKeep.contains(row.id)) continue;
      final code = generateAccessCode(teamCodeLength, random, teamCodes);
      await (update(teamsTable)..where((t) => t.id.equals(row.id))).write(
        TeamsTableCompanion(accessCode: Value(code)),
      );
    }
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_teams_access_code '
      'ON teams_table (access_code)',
    );

    final coachCodes = <String>{};
    final coachTeamsToKeep = <int>{};
    for (final row in teams) {
      if (isCoachCode(row.coachCode) && coachCodes.add(row.coachCode)) {
        coachTeamsToKeep.add(row.id);
      }
    }
    for (final row in teams) {
      if (coachTeamsToKeep.contains(row.id)) continue;
      final code = generateAccessCode(coachCodeLength, random, coachCodes);
      await (update(teamsTable)..where((t) => t.id.equals(row.id))).write(
        TeamsTableCompanion(coachCode: Value(code)),
      );
    }
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_teams_coach_code '
      'ON teams_table (coach_code)',
    );

    final referees = await select(refereesTable).get();
    final refereeCodes = <String>{};
    final refereesToKeep = <int>{};
    for (final row in referees) {
      if (isRefereeCode(row.accessCode) && refereeCodes.add(row.accessCode)) {
        refereesToKeep.add(row.id);
      }
    }
    for (final row in referees) {
      if (refereesToKeep.contains(row.id)) continue;
      final code = generateAccessCode(refereeCodeLength, random, refereeCodes);
      await (update(refereesTable)..where((t) => t.id.equals(row.id))).write(
        RefereesTableCompanion(accessCode: Value(code)),
      );
    }
    await customStatement(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_referees_access_code '
      'ON referees_table (access_code)',
    );
  }

  static QueryExecutor _openConnection([String name = 'tourneez']) {
    return driftDatabase(
      name: name,
      native: DriftNativeOptions(
        databaseDirectory: getApplicationDocumentsDirectory,
        setup: (db) => db.execute('PRAGMA foreign_keys = ON'),
      ),
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.js'),
      ),
    );
  }
}

// --- Mappers ---

TournamentFormat parseFormat(String value) => parseFormatName(value);

TournamentStatus parseStatus(String value) {
  for (final e in TournamentStatus.values) {
    if (e.name == value) return e;
  }
  throw FormatException('Unknown tournament status: $value');
}

MatchStatus parseMatchStatus(String value) {
  for (final e in MatchStatus.values) {
    if (e.name == value) return e;
  }
  throw FormatException('Unknown match status: $value');
}

MatchStage parseMatchStage(String value) {
  for (final e in MatchStage.values) {
    if (e.name == value) return e;
  }
  throw FormatException('Unknown match stage: $value');
}

LeagueStatus parseLeagueStatus(String value) {
  for (final e in LeagueStatus.values) {
    if (e.name == value) return e;
  }
  throw FormatException('Unknown league status: $value');
}

Tournament tournamentFromRow(TournamentsTableData row) {
  final map = jsonDecode(row.configJson) as Map<String, dynamic>;
  var config = TournamentConfig.fromJson(map);
  if (row.format == 'consolation') {
    config = config.copyWith(includeThirdPlace: true);
  }
  if (row.format == 'worldCup') {
    config = config.copyWith(
      leagueFormat: TournamentFormat.groupsOnly,
      bracketFormat: TournamentFormat.singleElimination,
    );
  }
  return Tournament(
    id: row.id,
    name: row.name,
    format: parseFormat(row.format),
    status: parseStatus(row.status),
    config: config,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
    leagueId: row.leagueId,
    divisionId: row.divisionId,
  );
}

List<String> parseTitlesJson(String raw, {int legacyCount = 0}) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .map((e) => e.toString())
          .where((s) => s.isNotEmpty)
          .toList();
    }
  } catch (_) {}
  if (legacyCount > 0) {
    return [for (var i = 1; i <= legacyCount; i++) 'Title $i'];
  }
  return const [];
}

Team teamFromRow(TeamsTableData row) => Team(
  id: row.id,
  name: row.name,
  logoPath: row.logoPath,
  colorArgb: row.colorArgb,
  powerRating: row.powerRating,
  homeLocation: row.homeLocation,
  homeVenueId: row.homeVenueId,
  showLogoCircle: row.showLogoCircle,
  homeJerseyArgb: row.homeJerseyArgb,
  awayJerseyArgb: row.awayJerseyArgb,
  thirdJerseyArgb: row.thirdJerseyArgb,
  fourthJerseyArgb: row.fourthJerseyArgb,
  titles: parseTitlesJson(row.titlesJson, legacyCount: row.titlesWon),
  promotionsWon: row.promotionsWon,
  relegations: row.relegations,
  careerPlayed: row.careerPlayed,
  careerWon: row.careerWon,
  careerDrawn: row.careerDrawn,
  careerLost: row.careerLost,
  careerGoalsFor: row.careerGoalsFor,
  careerGoalsAgainst: row.careerGoalsAgainst,
  accessCode: row.accessCode,
  coachCode: row.coachCode,
  createdAt: row.createdAt,
);

TeamList teamListFromRow(
  TeamListsTableData row, {
  List<int> teamIds = const [],
}) => TeamList(
  id: row.id,
  name: row.name,
  createdAt: row.createdAt,
  teamIds: teamIds,
);

League leagueFromRow(LeaguesTableData row) {
  Map<String, dynamic> map = {};
  try {
    final decoded = jsonDecode(row.configJson);
    if (decoded is Map<String, dynamic>) map = decoded;
  } catch (_) {}
  // Merge legacy flat columns into config if missing
  map.putIfAbsent('pointsForWin', () => row.pointsForWin);
  map.putIfAbsent('pointsForDraw', () => row.pointsForDraw);
  map.putIfAbsent('meetingsPerPair', () => row.meetingsPerPair);
  return League(
    id: row.id,
    name: row.name,
    status: parseLeagueStatus(row.status),
    format: parseFormat(row.format),
    config: TournamentConfig.fromJson(map),
    promoteCount: row.promoteCount,
    relegateCount: row.relegateCount,
    promoRelegEnabled: row.promoRelegEnabled,
    seasonNumber: row.seasonNumber,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );
}

Division divisionFromRow(DivisionsTableData row) => Division(
  id: row.id,
  leagueId: row.leagueId,
  name: row.name,
  tierIndex: row.tierIndex,
  currentTournamentId: row.currentTournamentId,
);

TournamentTeam tournamentTeamFromRow(
  TournamentTeamsTableData row, {
  Team? team,
}) => TournamentTeam(
  id: row.id,
  tournamentId: row.tournamentId,
  teamId: row.teamId,
  seed: row.seed,
  groupLabel: row.groupLabel,
  team: team,
);

Match matchFromRow(MatchesTableData row) {
  final series = SeriesScore.tryParse(row.seriesJson);
  return Match(
    id: row.id,
    tournamentId: row.tournamentId,
    round: row.round,
    stage: parseMatchStage(row.stage),
    groupLabel: row.groupLabel,
    bracketSlot: row.bracketSlot,
    homeTeamId: row.homeTeamId,
    awayTeamId: row.awayTeamId,
    homeScore: row.homeScore,
    awayScore: row.awayScore,
    status: parseMatchStatus(row.status),
    winnerAdvancesTo: row.winnerAdvancesTo,
    loserAdvancesTo: row.loserAdvancesTo,
    location: row.location,
    scheduledAt: row.scheduledAt,
    durationMinutes: row.durationMinutes,
    venueId: row.venueId,
    seriesJson: row.seriesJson,
    series: series,
    homeJerseyArgb: row.homeJerseyArgb,
    awayJerseyArgb: row.awayJerseyArgb,
    jerseyConflictDismissed: row.jerseyConflictDismissed,
  );
}

NotificationScope parseNotificationScope(String value) {
  for (final e in NotificationScope.values) {
    if (e.name == value) return e;
  }
  return NotificationScope.league;
}

RefereeAssignmentRole parseRefereeRole(String value) {
  for (final e in RefereeAssignmentRole.values) {
    if (e.name == value) return e;
  }
  return RefereeAssignmentRole.center;
}

RefereeAssignmentStatus parseRefereeStatus(String value) {
  for (final e in RefereeAssignmentStatus.values) {
    if (e.name == value) return e;
  }
  return RefereeAssignmentStatus.assigned;
}

List<int> parseIdListJson(String raw) {
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return [
        for (final item in decoded)
          if (item is int) item else if (item is num) item.round(),
      ];
    }
  } catch (_) {}
  return const [];
}

AppNotification notificationFromRow(NotificationsTableData row) =>
    AppNotification(
      id: row.id,
      scope: parseNotificationScope(row.scope),
      leagueId: row.leagueId,
      teamId: row.teamId,
      title: row.title,
      body: row.body,
      createdAt: row.createdAt,
      createdByRole: row.createdByRole,
    );

Referee refereeFromRow(RefereesTableData row) => Referee(
  id: row.id,
  displayName: row.displayName,
  phone: row.phone,
  email: row.email,
  notes: row.notes,
  active: row.active,
  accessCode: row.accessCode,
  createdAt: row.createdAt,
);

RefereeLeagueLink refereeLeagueLinkFromRow(RefereeLeagueLinksTableData row) =>
    RefereeLeagueLink(
      id: row.id,
      refereeId: row.refereeId,
      leagueId: row.leagueId,
      allDivisions: row.allDivisions,
      divisionIds: parseIdListJson(row.divisionIdsJson),
    );

RefereeAvailability refereeAvailabilityFromRow(
  RefereeAvailabilityTableData row,
) => RefereeAvailability(
  id: row.id,
  refereeId: row.refereeId,
  weekday: row.weekday,
  specificDate: row.specificDate,
  startMinutes: row.startMinutes,
  endMinutes: row.endMinutes,
);

MatchReferee matchRefereeFromRow(MatchRefereesTableData row) => MatchReferee(
  id: row.id,
  matchId: row.matchId,
  refereeId: row.refereeId,
  role: parseRefereeRole(row.role),
  status: parseRefereeStatus(row.status),
);

Venue venueFromRow(VenuesTableData row) => Venue(
  id: row.id,
  name: row.name,
  address: row.address,
  mapUrl: row.mapUrl,
  notes: row.notes,
  layoutImagePath: row.layoutImagePath,
  parentVenueId: row.parentVenueId,
  createdAt: row.createdAt,
);
