import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/data/database.dart';
import 'package:tourneez/data/repository.dart';
import 'package:tourneez/domain/jersey_colors.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/domain/schedule_format.dart';
import 'package:tourneez/formats/format_registry.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final repositoryProvider = Provider<TourneezRepository>((ref) {
  return TourneezRepository(ref.watch(databaseProvider));
});

final teamsProvider = StreamProvider<List<Team>>((ref) {
  return ref.watch(repositoryProvider).watchTeams();
});

final venuesProvider = StreamProvider<List<Venue>>((ref) {
  return ref.watch(repositoryProvider).watchVenues();
});

final venueProvider = FutureProvider.family<Venue?, int>((ref, id) async {
  return ref.watch(repositoryProvider).getVenue(id);
});

final tournamentsProvider = StreamProvider<List<Tournament>>((ref) {
  return ref.watch(repositoryProvider).watchTournaments();
});

final tournamentProvider = StreamProvider.family<Tournament?, int>((ref, id) {
  return ref.watch(repositoryProvider).watchTournament(id);
});

final tournamentTeamsProvider =
    StreamProvider.family<List<TournamentTeam>, int>((ref, id) {
      return ref.watch(repositoryProvider).watchTournamentTeams(id);
    });

final matchesProvider = StreamProvider.family<List<Match>, int>((ref, id) {
  return ref.watch(repositoryProvider).watchMatches(id);
});

final standingsProvider = Provider.family<AsyncValue<List<StandingRow>>, int>((
  ref,
  tournamentId,
) {
  final tournamentAsync = ref.watch(tournamentProvider(tournamentId));
  final teamsAsync = ref.watch(tournamentTeamsProvider(tournamentId));
  final matchesAsync = ref.watch(matchesProvider(tournamentId));

  if (tournamentAsync.isLoading ||
      teamsAsync.isLoading ||
      matchesAsync.isLoading) {
    return const AsyncValue.loading();
  }

  final tournament = tournamentAsync.value;
  final teams = teamsAsync.value;
  final matches = matchesAsync.value;

  if (tournament == null || teams == null || matches == null) {
    return AsyncValue.error('Missing data', StackTrace.current);
  }

  final engine = engineFor(tournament.format);
  return AsyncValue.data(engine.computeStandings(tournament, teams, matches));
});

final teamListsProvider = StreamProvider<List<TeamList>>((ref) {
  return ref.watch(repositoryProvider).watchTeamLists();
});

final leaguesProvider = StreamProvider<List<League>>((ref) {
  return ref.watch(repositoryProvider).watchLeagues();
});

final leagueProvider = StreamProvider.family<League?, int>((ref, id) {
  return ref.watch(repositoryProvider).watchLeague(id);
});

final divisionsProvider = StreamProvider.family<List<Division>, int>((
  ref,
  leagueId,
) {
  return ref.watch(repositoryProvider).watchDivisions(leagueId);
});

final divisionTeamsProvider = StreamProvider.family<List<DivisionTeam>, int>((
  ref,
  divisionId,
) {
  return ref.watch(repositoryProvider).watchDivisionTeams(divisionId);
});

/// True when every division season tournament is completed (promo/releg ready).
final leaguePromoReadyProvider = FutureProvider.autoDispose.family<bool, int>((
  ref,
  leagueId,
) async {
  final divisions = await ref.watch(divisionsProvider(leagueId).future);
  if (divisions.isEmpty) return false;
  for (final d in divisions) {
    final tid = d.currentTournamentId;
    if (tid == null) return false;
    final tournament = await ref.watch(tournamentProvider(tid).future);
    if (tournament == null || tournament.status != TournamentStatus.completed) {
      return false;
    }
  }
  return true;
});

/// True when the season can advance without promo/releg (tournaments done).
final leagueNextSeasonReadyProvider = FutureProvider.autoDispose
    .family<bool, int>((ref, leagueId) async {
      final league = await ref.watch(leagueProvider(leagueId).future);
      if (league == null || league.canUsePromoReleg) return false;
      final divisions = await ref.watch(divisionsProvider(leagueId).future);
      if (divisions.isEmpty) return false;
      var anyCurrent = false;
      for (final d in divisions) {
        final tid = d.currentTournamentId;
        if (tid == null) continue;
        anyCurrent = true;
        final tournament = await ref.watch(tournamentProvider(tid).future);
        if (tournament == null ||
            tournament.status != TournamentStatus.completed) {
          return false;
        }
      }
      return anyCurrent;
    });

final leagueArchiveProvider = StreamProvider.family<List<Tournament>, int>((
  ref,
  leagueId,
) {
  return ref.watch(repositoryProvider).watchLeagueArchive(leagueId);
});

final canReorderSeedsProvider = Provider.family<bool, int>((ref, tournamentId) {
  final tournament = ref.watch(tournamentProvider(tournamentId)).asData?.value;
  if (tournament == null || tournament.status == TournamentStatus.completed) {
    return false;
  }
  if (tournament.status == TournamentStatus.draft) return true;
  final matches = ref.watch(matchesProvider(tournamentId)).asData?.value;
  if (matches == null) return false;
  return !matches.any((m) => m.status == MatchStatus.completed);
});

final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  return ref.watch(repositoryProvider).watchNotifications();
});

final refereesProvider = StreamProvider<List<Referee>>((ref) {
  return ref.watch(repositoryProvider).watchReferees();
});

final refereeAvailabilityProvider =
    StreamProvider.family<List<RefereeAvailability>, int>((ref, refereeId) {
      return ref.watch(repositoryProvider).watchRefereeAvailability(refereeId);
    });

final leagueRefereeLinksProvider =
    StreamProvider.family<List<RefereeLeagueLink>, int>((ref, leagueId) {
      return ref.watch(repositoryProvider).watchLeagueRefereeLinks(leagueId);
    });

final refereeLinksProvider =
    StreamProvider.family<List<RefereeLeagueLink>, int>((ref, refereeId) {
      return ref.watch(repositoryProvider).watchRefereeLinks(refereeId);
    });

final matchRefereesProvider = StreamProvider.family<List<MatchReferee>, int>((
  ref,
  matchId,
) {
  return ref.watch(repositoryProvider).watchMatchReferees(matchId);
});

final allMatchRefereesProvider = StreamProvider<List<MatchReferee>>((ref) {
  return ref.watch(repositoryProvider).watchAllMatchReferees();
});

final allMatchesProvider = StreamProvider<List<Match>>((ref) {
  return ref.watch(repositoryProvider).watchAllMatches();
});

class ManagerAlert {
  const ManagerAlert({
    required this.title,
    required this.detail,
    required this.tournamentId,
  });

  final String title;
  final String detail;
  final int tournamentId;
}

final managerAlertsProvider = Provider<List<ManagerAlert>>((ref) {
  final matches =
      ref.watch(allMatchesProvider).asData?.value ?? const <Match>[];
  final assignments =
      ref.watch(allMatchRefereesProvider).asData?.value ??
      const <MatchReferee>[];
  final tournaments =
      ref.watch(tournamentsProvider).asData?.value ?? const <Tournament>[];
  final teams = ref.watch(teamsProvider).asData?.value ?? const <Team>[];
  final byTournament = {for (final t in tournaments) t.id: t};
  final byTeam = {for (final t in teams) t.id: t.name};
  final activeAssignments = assignments
      .where((a) => a.status != RefereeAssignmentStatus.declined)
      .toList();
  final byMatch = <int, List<MatchReferee>>{};
  for (final assignment in activeAssignments) {
    byMatch.putIfAbsent(assignment.matchId, () => []).add(assignment);
  }

  String names(Match match) {
    final home = byTeam[match.homeTeamId] ?? 'TBD';
    final away = byTeam[match.awayTeamId] ?? 'TBD';
    return '$home vs $away';
  }

  final alerts = <ManagerAlert>[];
  final playable = matches.where((m) => !m.isBye && !m.isCompleted);
  for (final match in playable) {
    final tournament = byTournament[match.tournamentId];
    if (tournament == null || tournament.status == TournamentStatus.draft) {
      continue;
    }
    final homeKit = match.homeJerseyArgb;
    final awayKit = match.awayJerseyArgb;
    if (homeKit != null &&
        awayKit != null &&
        !match.jerseyConflictDismissed &&
        jerseysAreConfusing(homeKit, awayKit)) {
      alerts.add(
        ManagerAlert(
          title: 'Confusing kit colors',
          detail: names(match),
          tournamentId: match.tournamentId,
        ),
      );
    }
    if (match.scheduledAt != null &&
        match.homeTeamId != null &&
        match.awayTeamId != null &&
        (byMatch[match.id]?.isEmpty ?? true)) {
      alerts.add(
        ManagerAlert(
          title: 'No referee assigned',
          detail: '${names(match)} · ${formatMatchKickoff(match.scheduledAt!)}',
          tournamentId: match.tournamentId,
        ),
      );
    }
  }

  final byReferee = <int, List<Match>>{};
  final matchById = {for (final match in matches) match.id: match};
  for (final assignment in activeAssignments) {
    final match = matchById[assignment.matchId];
    if (match?.scheduledAt == null) continue;
    byReferee.putIfAbsent(assignment.refereeId, () => []).add(match!);
  }
  for (final entry in byReferee.entries) {
    final games = entry.value
      ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));
    for (var i = 0; i < games.length; i++) {
      final a = games[i];
      final aEnd = matchEndTime(a);
      for (var j = i + 1; j < games.length; j++) {
        final b = games[j];
        if (!b.scheduledAt!.isBefore(aEnd)) break;
        alerts.add(
          ManagerAlert(
            title: 'Referee double-booked',
            detail: '${names(a)} overlaps ${names(b)}',
            tournamentId: a.tournamentId,
          ),
        );
      }
    }
  }
  return alerts;
});

final refereeDutiesProvider =
    StreamProvider.family<
      List<({MatchReferee assignment, Match match, Tournament? tournament})>,
      int
    >((ref, refereeId) {
      return ref.watch(repositoryProvider).watchRefereeDuties(refereeId);
    });
