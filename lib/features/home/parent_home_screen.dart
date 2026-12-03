import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/data/logo_storage.dart';
import 'package:tourneez/domain/jersey_colors.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/domain/schedule_format.dart';
import 'package:tourneez/domain/venue_maps.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/calendar_share.dart';
import 'package:tourneez/ui/match_result_card.dart';
import 'package:tourneez/ui/notice_stack.dart';
import 'package:tourneez/ui/notification_sheet.dart';
import 'package:tourneez/ui/theme.dart';
import 'package:tourneez/ui/viewer_controls.dart';
import 'package:tourneez/ui/widgets.dart';

/// The competition a parent is looking at: the team's current event, if any.
final parentEventProvider =
    FutureProvider<({Tournament tournament, League? league})?>((ref) async {
      final viewer = ref.watch(viewerProvider);
      final teamId = viewer.familyTeamId;
      if (!viewer.isFamily || teamId == null) return null;

      final repo = ref.watch(repositoryProvider);
      final enrolled = await repo.getTournamentsForTeam(teamId);
      if (enrolled.isEmpty) return null;

      final currentSeasonIds = <int>{};
      final leagues = <int, League>{};
      final seenLeagues = <int>{};
      for (final tournament in enrolled) {
        final leagueId = tournament.leagueId;
        if (leagueId == null || !seenLeagues.add(leagueId)) continue;
        final league = await repo.getLeague(leagueId);
        if (league != null) leagues[leagueId] = league;
        final divisions = await repo.getDivisions(leagueId);
        for (final division in divisions) {
          final current = division.currentTournamentId;
          if (current != null) currentSeasonIds.add(current);
        }
      }

      int rank(Tournament tournament) {
        if (currentSeasonIds.contains(tournament.id) &&
            tournament.status == TournamentStatus.active) {
          return 0;
        }
        if (tournament.status == TournamentStatus.active) return 1;
        if (currentSeasonIds.contains(tournament.id)) return 2;
        if (tournament.status == TournamentStatus.completed) return 3;
        return 4;
      }

      final ranked = [...enrolled]
        ..sort((a, b) {
          final byRank = rank(a).compareTo(rank(b));
          if (byRank != 0) return byRank;
          return b.createdAt.compareTo(a.createdAt);
        });
      final tournament = ranked.first;
      return (
        tournament: tournament,
        league: tournament.leagueId == null
            ? null
            : leagues[tournament.leagueId],
      );
    });

class ParentHomeScreen extends ConsumerWidget {
  const ParentHomeScreen({super.key, this.allowCompose = false});

  final bool allowCompose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamId = ref.watch(viewerProvider).familyTeamId;
    final teamsAsync = ref.watch(teamsProvider);

    return teamsAsync.when(
      loading: () =>
          const Scaffold(body: AppLoader(label: 'Loading your team')),
      error: (e, _) => Scaffold(
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load teams',
          message: friendlyErrorMessage(e),
        ),
      ),
      data: (teams) {
        final team = teams.where((t) => t.id == teamId).firstOrNull;
        if (team == null) {
          return _TeamPicker(teams: teams);
        }
        return _ParentKit(team: team, allowCompose: allowCompose);
      },
    );
  }
}

class _ParentKit extends ConsumerWidget {
  const _ParentKit({required this.team, required this.allowCompose});

  final Team team;
  final bool allowCompose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventAsync = ref.watch(parentEventProvider);
    final kit = Color(team.colorArgb);
    final ink = _inkOn(kit);

    return Scaffold(
      backgroundColor: kit,
      body: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_shift(kit, 0.10), kit, _shift(kit, -0.16)],
            stops: const [0, 0.45, 1],
          ),
        ),
        // Soft glow behind the crest so the team mark reads as the focal point.
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -0.62),
              radius: 0.95,
              colors: [
                ink.withValues(alpha: ink == Colors.white ? 0.10 : 0.07),
                Colors.transparent,
              ],
            ),
          ),
          child: SafeArea(
            child: eventAsync.when(
              loading: () => const AppLoader(),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    friendlyErrorMessage(e),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: ink, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              data: (event) => _KitBody(
                team: team,
                event: event,
                ink: ink,
                kit: kit,
                allowCompose: allowCompose,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KitBody extends ConsumerWidget {
  const _KitBody({
    required this.team,
    required this.event,
    required this.ink,
    required this.kit,
    required this.allowCompose,
  });

  final Team team;
  final ({Tournament tournament, League? league})? event;
  final Color ink;
  final Color kit;
  final bool allowCompose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tournament = event?.tournament;
    final matches = tournament == null
        ? const <Match>[]
        : ref.watch(matchesProvider(tournament.id)).asData?.value ?? const [];
    final roster = tournament == null
        ? const <TournamentTeam>[]
        : ref.watch(tournamentTeamsProvider(tournament.id)).asData?.value ??
              const [];
    final standings = tournament == null
        ? const <StandingRow>[]
        : ref.watch(standingsProvider(tournament.id)).asData?.value ?? const [];

    final byId = {for (final t in roster) t.teamId: t};
    final venues = ref.watch(venuesProvider).asData?.value ?? const <Venue>[];
    final mine = matches
        .where(
          (m) =>
              !m.isBye && (m.homeTeamId == team.id || m.awayTeamId == team.id),
        )
        .toList();
    final next = _nextMatch(mine);
    final place = _placeFor(standings, team.id);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
            children: [
              const SizedBox(height: 8),
              Center(
                child: team.showLogoCircle
                    ? Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 24,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: TeamLogo(
                          path: team.logoPath,
                          name: team.name,
                          colorArgb: team.colorArgb,
                          size: 120,
                        ),
                      )
                    : TeamLogo(
                        path: team.logoPath,
                        name: team.name,
                        colorArgb: team.colorArgb,
                        size: 156,
                      ),
              ),
              const SizedBox(height: 20),
              Text(
                team.name,
                textAlign: TextAlign.center,
                style: TourneezText.display.copyWith(color: ink, fontSize: 36),
              ),
              if (event != null) ...[
                const SizedBox(height: 10),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(
                        TourneezTokens.radiusPill,
                      ),
                      border: Border.all(color: ink.withValues(alpha: 0.18)),
                    ),
                    child: Text(
                      event!.league == null
                          ? event!.tournament.name
                          : '${event!.league!.name} · Season ${event!.league!.seasonNumber}',
                      textAlign: TextAlign.center,
                      style: TourneezText.eyebrow.copyWith(
                        color: ink.withValues(alpha: 0.9),
                        fontSize: 10.5,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                runSpacing: 0,
                children: [
                  TextButton.icon(
                    onPressed: () async {
                      final events = <CalendarEventDraft>[];
                      for (final match in mine) {
                        final home = match.homeTeamId == null
                            ? 'TBD'
                            : (byId[match.homeTeamId!]?.displayName ?? 'Team');
                        final away = match.awayTeamId == null
                            ? 'TBD'
                            : (byId[match.awayTeamId!]?.displayName ?? 'Team');
                        final draft = calendarEventForMatch(
                          match: match,
                          summary: '$home vs $away',
                          calendarName: team.name,
                        );
                        if (draft != null) events.add(draft);
                      }
                      if (!context.mounted) return;
                      if (events.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No scheduled games to export.'),
                          ),
                        );
                        return;
                      }
                      final stamp = DateTime.now()
                          .toUtc()
                          .toIso8601String()
                          .replaceAll(':', '-')
                          .split('.')
                          .first;
                      await shareIcsFile(
                        context,
                        ics: buildEventsIcs(
                          calendarName: team.name,
                          events: events,
                        ),
                        fileName: 'tourneez-${team.id}-$stamp.ics',
                        subject: '${team.name} schedule',
                      );
                    },
                    icon: Icon(Icons.calendar_month_outlined, color: ink),
                    label: Text(
                      'Export calendar',
                      style: TextStyle(color: ink),
                    ),
                  ),
                  if (allowCompose)
                    TextButton.icon(
                      onPressed: () => showComposeNotificationSheet(
                        context,
                        ref,
                        scope: NotificationScope.team,
                        teamId: team.id,
                        leagueId: event?.tournament.leagueId,
                        audienceLabel: team.name,
                        createdByRole: AppRole.coach.name,
                      ),
                      icon: Icon(Icons.campaign_outlined, color: ink),
                      label: Text('Notify team', style: TextStyle(color: ink)),
                    ),
                ],
              ),
              _NoticeList(team: team, event: event),
              const SizedBox(height: 16),
              _GlassCard(
                ink: ink,
                onTap: next == null || event == null
                    ? null
                    : () => _openGame(
                        context,
                        match: next,
                        roster: byId,
                        title: event!.tournament.name,
                      ),
                child: next == null
                    ? Text(
                        mine.isEmpty
                            ? 'No games on the calendar yet.'
                            : 'Season complete. Every game is played.',
                        style: TextStyle(
                          color: ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    : _NextGame(
                        match: next,
                        teamId: team.id,
                        roster: byId,
                        ink: ink,
                        venue: resolveMatchVenue(
                          venueId: next.venueId,
                          homeVenueId: next.homeTeamId == null
                              ? null
                              : byId[next.homeTeamId]?.homeVenueId,
                          venues: venues,
                        ),
                      ),
              ),
              const SizedBox(height: 14),
              _GlassCard(
                ink: ink,
                onTap: event == null
                    ? null
                    : () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ParentStandingsScreen(
                              tournamentId: event!.tournament.id,
                              highlightTeamId: team.id,
                              title: event!.tournament.name,
                            ),
                          ),
                        );
                      },
                child: place == null
                    ? Text(
                        _recordLine(mine, team.id),
                        style: TextStyle(
                          color: ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      )
                    : _StandingStrip(place: place, ink: ink),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: ink,
                  foregroundColor: kit,
                  elevation: 4,
                  shadowColor: Colors.black.withValues(alpha: 0.3),
                  padding: const EdgeInsets.symmetric(vertical: 17),
                  textStyle: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.2,
                  ),
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ParentGamesScreen(
                        team: team,
                        tournamentId: event?.tournament.id,
                        title: event?.tournament.name ?? team.name,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('My games'),
              ),
              const SizedBox(height: 28),
              Center(
                child: TextButton(
                  onPressed: () {
                    showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      isScrollControlled: true,
                      builder: (ctx) => const SafeArea(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: ViewerSwitcherCard(),
                        ),
                      ),
                    );
                  },
                  child: Text(
                    AppKind.portal ? 'Account' : 'Switch view',
                    style: TextStyle(color: ink.withValues(alpha: 0.7)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NextGame extends StatelessWidget {
  const _NextGame({
    required this.match,
    required this.teamId,
    required this.roster,
    required this.ink,
    this.venue,
  });

  final Match match;
  final int teamId;
  final Map<int, TournamentTeam> roster;
  final Color ink;
  final ResolvedMatchVenue? venue;

  @override
  Widget build(BuildContext context) {
    final home = match.homeTeamId == teamId;
    final opponentId = home ? match.awayTeamId : match.homeTeamId;
    final opponent = opponentId == null ? null : roster[opponentId];
    final when = match.scheduledAt == null
        ? 'Kickoff not set'
        : formatMatchKickoff(match.scheduledAt!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'NEXT GAME',
              style: TourneezText.eyebrow.copyWith(
                color: ink.withValues(alpha: 0.62),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(TourneezTokens.radiusPill),
              ),
              child: Text(
                home ? 'HOME' : 'AWAY',
                style: TourneezText.eyebrow.copyWith(
                  color: ink.withValues(alpha: 0.8),
                  fontSize: 9.5,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          'vs ${opponent?.displayName ?? 'TBD'}',
          style: TourneezText.heading.copyWith(color: ink, fontSize: 27),
        ),
        const SizedBox(height: 8),
        _KitMetaRow(icon: Icons.schedule_rounded, text: when, ink: ink),
        if (venue != null ||
            (match.location != null && match.location!.trim().isNotEmpty)) ...[
          const SizedBox(height: 4),
          _KitMetaRow(
            icon: Icons.place_outlined,
            text: venue?.label ?? match.location!.trim(),
            ink: ink,
          ),
        ],
      ],
    );
  }
}

class _KitMetaRow extends StatelessWidget {
  const _KitMetaRow({
    required this.icon,
    required this.text,
    required this.ink,
  });

  final IconData icon;
  final String text;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 15, color: ink.withValues(alpha: 0.62)),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: ink.withValues(alpha: 0.82),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _StandingStrip extends StatelessWidget {
  const _StandingStrip({required this.place, required this.ink});

  final ({int rank, StandingRow row, int of}) place;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    final row = place.row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'LEAGUE POSITION',
          style: TourneezText.eyebrow.copyWith(
            color: ink.withValues(alpha: 0.62),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              _ordinal(place.rank),
              style: TourneezText.display.copyWith(color: ink, fontSize: 42),
            ),
            const SizedBox(width: 8),
            Text(
              'of ${place.of}',
              style: TextStyle(
                color: ink.withValues(alpha: 0.62),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _KitStat(label: 'Points', value: '${row.points}', ink: ink),
            _KitStatDivider(ink: ink),
            _KitStat(
              label: 'Record',
              value: '${row.won}–${row.drawn}–${row.lost}',
              ink: ink,
            ),
            _KitStatDivider(ink: ink),
            _KitStat(label: 'Played', value: '${row.played}', ink: ink),
          ],
        ),
      ],
    );
  }
}

class _KitStat extends StatelessWidget {
  const _KitStat({required this.label, required this.value, required this.ink});

  final String label;
  final String value;
  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TourneezText.eyebrow.copyWith(
              fontSize: 9,
              letterSpacing: 0.4,
              color: ink.withValues(alpha: 0.58),
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: TourneezText.stat.copyWith(
                color: ink,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KitStatDivider extends StatelessWidget {
  const _KitStatDivider({required this.ink});

  final Color ink;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 26,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      color: ink.withValues(alpha: 0.16),
    );
  }
}

class ParentGamesScreen extends ConsumerStatefulWidget {
  const ParentGamesScreen({
    super.key,
    required this.team,
    required this.tournamentId,
    required this.title,
  });

  final Team team;
  final int? tournamentId;
  final String title;

  @override
  ConsumerState<ParentGamesScreen> createState() => _ParentGamesScreenState();
}

class _ParentGamesScreenState extends ConsumerState<ParentGamesScreen> {
  bool _simple = true;

  @override
  Widget build(BuildContext context) {
    final kit = Color(widget.team.colorArgb);
    final ink = _inkOn(kit);
    final tournamentId = widget.tournamentId;
    final matches = tournamentId == null
        ? const <Match>[]
        : ref.watch(matchesProvider(tournamentId)).asData?.value ?? const [];
    final roster = tournamentId == null
        ? const <TournamentTeam>[]
        : ref.watch(tournamentTeamsProvider(tournamentId)).asData?.value ??
              const [];
    final byId = {for (final t in roster) t.teamId: t};
    final venues = ref.watch(venuesProvider).asData?.value ?? const <Venue>[];
    final ordered =
        matches
            .where(
              (m) =>
                  !m.isBye &&
                  (m.homeTeamId == widget.team.id ||
                      m.awayTeamId == widget.team.id),
            )
            .toList()
          ..sort(_byKickoff);

    return Scaffold(
      backgroundColor: _shift(kit, -0.08),
      appBar: AppBar(
        backgroundColor: kit,
        foregroundColor: ink,
        title: const Text('My games'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('Simple'),
              selected: _simple,
              onSelected: (v) => setState(() => _simple = v),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      body: ordered.isEmpty
          ? Center(
              child: Text(
                'No games yet.',
                style: TextStyle(color: ink, fontWeight: FontWeight.w700),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                for (final match in ordered)
                  MatchResultCard(
                    match: match,
                    home: match.homeTeamId == null
                        ? null
                        : byId[match.homeTeamId!],
                    away: match.awayTeamId == null
                        ? null
                        : byId[match.awayTeamId!],
                    simplified: _simple,
                    venueLabel: resolveMatchVenue(
                      venueId: match.venueId,
                      homeVenueId: match.homeTeamId == null
                          ? null
                          : byId[match.homeTeamId]?.homeVenueId,
                      venues: venues,
                    )?.label,
                    onTap: () => _openGame(
                      context,
                      match: match,
                      roster: byId,
                      title: widget.title,
                    ),
                  ),
              ],
            ),
    );
  }
}

class ParentStandingsScreen extends ConsumerStatefulWidget {
  const ParentStandingsScreen({
    super.key,
    required this.tournamentId,
    required this.highlightTeamId,
    required this.title,
  });

  final int tournamentId;
  final int highlightTeamId;
  final String title;

  @override
  ConsumerState<ParentStandingsScreen> createState() =>
      _ParentStandingsScreenState();
}

class _ParentStandingsScreenState extends ConsumerState<ParentStandingsScreen> {
  bool _simple = true;

  @override
  Widget build(BuildContext context) {
    final standings =
        ref.watch(standingsProvider(widget.tournamentId)).asData?.value ??
        const <StandingRow>[];
    final groups = <String, List<StandingRow>>{};
    for (final row in standings) {
      groups.putIfAbsent(row.groupLabel ?? '', () => []).add(row);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('Simple'),
              selected: _simple,
              onSelected: (v) => setState(() => _simple = v),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      body: standings.isEmpty
          ? const Center(
              child: Text('Standings appear after games are played.'),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
              children: [
                for (final entry in groups.entries) ...[
                  if (entry.key.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                      child: Text(entry.key, style: TourneezText.section),
                    ),
                  _simple
                      ? _SimpleTable(
                          rows: entry.value,
                          highlightTeamId: widget.highlightTeamId,
                        )
                      : _FullTable(
                          rows: entry.value,
                          highlightTeamId: widget.highlightTeamId,
                        ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _SimpleTable extends StatelessWidget {
  const _SimpleTable({required this.rows, required this.highlightTeamId});

  final List<StandingRow> rows;
  final int highlightTeamId;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final logoSize = (width * 0.16).clamp(52.0, 76.0);
    final rowH = logoSize + 18;
    final statW = width < 360 ? 44.0 : 52.0;

    Widget header(String text, {double? width, bool expand = false}) {
      final cell = SizedBox(
        width: width,
        height: 32,
        child: Center(
          child: Text(
            text,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
          ),
        ),
      );
      return expand ? Expanded(child: cell) : cell;
    }

    return Card(
      clipBehavior: Clip.hardEdge,
      child: Column(
        children: [
          Row(
            children: [
              header('#', width: 32),
              header('', expand: true),
              header('GD', width: statW),
              header('Pts', width: statW),
            ],
          ),
          for (var i = 0; i < rows.length; i++)
            Container(
              height: rowH,
              decoration: BoxDecoration(
                color: teamRowTint(rows[i].team?.colorArgb ?? 0xFF0B6E4F),
                border: rows[i].teamId == highlightTeamId
                    ? Border(left: BorderSide(color: scheme.primary, width: 4))
                    : null,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 32,
                    child: Center(
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: TeamLogo(
                        path: rows[i].team?.logoPath,
                        name: rows[i].displayName,
                        colorArgb: rows[i].team?.colorArgb,
                        size: logoSize,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: statW,
                    child: Center(
                      child: Text(
                        rows[i].goalDifference > 0
                            ? '+${rows[i].goalDifference}'
                            : '${rows[i].goalDifference}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: statW,
                    child: Center(
                      child: Text(
                        '${rows[i].points}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FullTable extends StatelessWidget {
  const _FullTable({required this.rows, required this.highlightTeamId});

  final List<StandingRow> rows;
  final int highlightTeamId;

  @override
  Widget build(BuildContext context) {
    const labels = ['P', 'W', 'D', 'L', 'GF', 'GA', 'GD', 'Pts'];
    return Card(
      clipBehavior: Clip.hardEdge,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SizedBox(width: 44, height: 36),
                SizedBox(
                  width: 36,
                  height: 36,
                  child: Center(
                    child: Text(
                      '#',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                SizedBox(
                  width: 140,
                  height: 36,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Team',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                for (final label in labels)
                  SizedBox(
                    width: 44,
                    height: 36,
                    child: Center(
                      child: Text(
                        label,
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
              ],
            ),
            for (var i = 0; i < rows.length; i++)
              _FullRow(
                rank: i + 1,
                row: rows[i],
                highlight: rows[i].teamId == highlightTeamId,
              ),
          ],
        ),
      ),
    );
  }
}

class _FullRow extends StatelessWidget {
  const _FullRow({
    required this.rank,
    required this.row,
    required this.highlight,
  });

  final int rank;
  final StandingRow row;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final gd = row.goalDifference;
    final values = [
      '${row.played}',
      '${row.won}',
      '${row.drawn}',
      '${row.lost}',
      '${row.goalsFor}',
      '${row.goalsAgainst}',
      gd > 0 ? '+$gd' : '$gd',
      '${row.points}',
    ];
    return Container(
      color: teamRowTint(row.team?.colorArgb ?? 0xFF0B6E4F),
      foregroundDecoration: highlight
          ? BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 4,
                ),
              ),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 44,
            height: 48,
            child: Center(
              child: TeamLogo(
                path: row.team?.logoPath,
                name: row.displayName,
                colorArgb: row.team?.colorArgb,
                size: 28,
              ),
            ),
          ),
          SizedBox(width: 36, height: 48, child: Center(child: Text('$rank'))),
          SizedBox(
            width: 140,
            height: 48,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                row.displayName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: highlight ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
            ),
          ),
          for (var i = 0; i < values.length; i++)
            SizedBox(
              width: 44,
              height: 48,
              child: Center(
                child: Text(
                  values[i],
                  style: TextStyle(
                    fontWeight: i == values.length - 1
                        ? FontWeight.w800
                        : FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ParentGameDetailScreen extends ConsumerStatefulWidget {
  const ParentGameDetailScreen({
    super.key,
    required this.match,
    required this.home,
    required this.away,
    required this.title,
  });

  final Match match;
  final TournamentTeam? home;
  final TournamentTeam? away;
  final String title;

  @override
  ConsumerState<ParentGameDetailScreen> createState() =>
      _ParentGameDetailScreenState();
}

class _ParentGameDetailScreenState
    extends ConsumerState<ParentGameDetailScreen> {
  bool _simple = true;

  @override
  Widget build(BuildContext context) {
    final venues = ref.watch(venuesProvider).asData?.value ?? const <Venue>[];
    final resolved = resolveMatchVenue(
      venueId: widget.match.venueId,
      homeVenueId: widget.home?.homeVenueId,
      venues: venues,
    );
    final venue = resolved?.venue;
    final parent = resolved?.parent;
    final address = resolved?.address;
    final layout = resolved?.layoutPath;
    final kickoff = widget.match.scheduledAt == null
        ? 'Kickoff not set'
        : formatMatchKickoff(widget.match.scheduledAt!);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilterChip(
              label: const Text('Simple'),
              selected: _simple,
              onSelected: (v) => setState(() => _simple = v),
              visualDensity: VisualDensity.compact,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          MatchResultCard(
            match: widget.match,
            home: widget.home,
            away: widget.away,
            simplified: _simple,
          ),
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.schedule),
            title: const Text('Kickoff'),
            subtitle: Text(kickoff),
          ),
          if (widget.home != null || widget.away != null)
            ListTile(
              leading: const Icon(Icons.checkroom_outlined),
              title: const Text('Kits'),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 6,
                  children: [
                    _KitChip(
                      name: widget.home?.displayName ?? 'Home',
                      argb: widget.home == null
                          ? widget.match.homeJerseyArgb
                          : widget.match.homeJerseyArgb ??
                                resolveHomeKit(
                                  colorArgb: widget.home!.colorArgb,
                                  homeJerseyArgb:
                                      widget.home!.team?.homeJerseyArgb,
                                ),
                    ),
                    _KitChip(
                      name: widget.away?.displayName ?? 'Away',
                      argb: widget.away == null
                          ? widget.match.awayJerseyArgb
                          : widget.match.awayJerseyArgb ??
                                resolveAwayKit(
                                  colorArgb: widget.away!.colorArgb,
                                  awayJerseyArgb:
                                      widget.away!.team?.awayJerseyArgb,
                                ),
                    ),
                  ],
                ),
              ),
            ),
          if (venue != null) ...[
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: Text(venueDisplayLabel(venue, parent: parent)),
              subtitle: Text(
                [
                  if (resolved!.fromHomeTeam) 'Home venue',
                  address ?? 'No address saved for this venue.',
                ].join('\n'),
              ),
              isThreeLine: resolved.fromHomeTeam,
            ),
            if (venueMapsUri(venue, parent: parent) != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: FilledButton.icon(
                  onPressed: () => openVenueInMaps(venue, parent: parent),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('Open in Maps'),
                ),
              ),
            if (layout != null) _VenueLayout(path: layout),
          ] else if (widget.match.location != null &&
              widget.match.location!.trim().isNotEmpty)
            ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('Venue'),
              subtitle: Text(widget.match.location!.trim()),
            ),
        ],
      ),
    );
  }
}

class _KitChip extends StatelessWidget {
  const _KitChip({required this.name, required this.argb});

  final String name;
  final int? argb;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: argb == null ? Colors.transparent : Color(argb!),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.black26),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
      ],
    );
  }
}

class _VenueLayout extends StatelessWidget {
  const _VenueLayout({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final bytes = decodeDataUrl(path);
    if (bytes == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Field map', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
        ],
      ),
    );
  }
}

int _byKickoff(Match a, Match b) {
  final as = a.scheduledAt;
  final bs = b.scheduledAt;
  if (as != null && bs != null) {
    final byTime = as.compareTo(bs);
    if (byTime != 0) return byTime;
  } else if (as != null) {
    return -1;
  } else if (bs != null) {
    return 1;
  }
  final byRound = a.round.compareTo(b.round);
  if (byRound != 0) return byRound;
  return a.id.compareTo(b.id);
}

class _TeamPicker extends ConsumerWidget {
  const _TeamPicker({required this.teams});

  final List<Team> teams;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            Text('Your team', style: TourneezText.brand),
            const SizedBox(height: 8),
            Text(
              'Pick the team you follow. This page will use their colors.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            for (final team in teams)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Color(team.colorArgb),
                  borderRadius: BorderRadius.circular(16),
                  child: ListTile(
                    leading: TeamLogo(
                      path: team.logoPath,
                      name: team.name,
                      colorArgb: team.colorArgb,
                      size: 44,
                    ),
                    title: Text(
                      team.name,
                      style: TextStyle(
                        color: _inkOn(Color(team.colorArgb)),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onTap: () => ref
                        .read(viewerProvider.notifier)
                        .setFamilyTeam(team.id),
                  ),
                ),
              ),
            TextButton(
              onPressed: () {
                showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  isScrollControlled: true,
                  builder: (ctx) => const SafeArea(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: ViewerSwitcherCard(),
                    ),
                  ),
                );
              },
              child: Text(AppKind.portal ? 'Account' : 'Switch view'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Translucent panel that sits on the team's kit colour. Picks its tint from
/// the ink colour so it works on both pale and dark kits.
class _GlassCard extends StatelessWidget {
  const _GlassCard({required this.ink, required this.child, this.onTap});

  final Color ink;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final paleInk = ink.computeLuminance() > 0.5;
    final box = Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 18, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: paleInk
              ? [
                  Colors.white.withValues(alpha: 0.20),
                  Colors.white.withValues(alpha: 0.11),
                ]
              : [
                  Colors.white.withValues(alpha: 0.30),
                  Colors.white.withValues(alpha: 0.16),
                ],
        ),
        borderRadius: BorderRadius.circular(TourneezTokens.radiusXl),
        border: Border.all(color: ink.withValues(alpha: paleInk ? 0.14 : 0.22)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: onTap == null
          ? child
          : Row(
              children: [
                Expanded(child: child),
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: ink.withValues(alpha: 0.5),
                ),
              ],
            ),
    );
    if (onTap == null) return box;
    return Pressable(
      onTap: onTap,
      borderRadius: BorderRadius.circular(TourneezTokens.radiusXl),
      child: box,
    );
  }
}

void _openGame(
  BuildContext context, {
  required Match match,
  required Map<int, TournamentTeam> roster,
  required String title,
}) {
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ParentGameDetailScreen(
        match: match,
        home: match.homeTeamId == null ? null : roster[match.homeTeamId!],
        away: match.awayTeamId == null ? null : roster[match.awayTeamId!],
        title: title,
      ),
    ),
  );
}

Match? _nextMatch(List<Match> mine) {
  final upcoming = mine.where((m) => !m.isCompleted).toList()
    ..sort((a, b) {
      final as = a.scheduledAt;
      final bs = b.scheduledAt;
      if (as != null && bs != null) return as.compareTo(bs);
      if (as != null) return -1;
      if (bs != null) return 1;
      return a.round.compareTo(b.round);
    });
  if (upcoming.isEmpty) return null;
  return upcoming.first;
}

({int rank, StandingRow row, int of})? _placeFor(
  List<StandingRow> standings,
  int teamId,
) {
  final row = standings.where((s) => s.teamId == teamId).firstOrNull;
  if (row == null) return null;
  final table = standings.where((s) => s.groupLabel == row.groupLabel).toList();
  final index = table.indexWhere((s) => s.teamId == teamId);
  if (index < 0) return null;
  return (rank: index + 1, row: row, of: table.length);
}

String _recordLine(List<Match> mine, int teamId) {
  var w = 0, d = 0, l = 0;
  for (final m in mine.where((m) => m.isCompleted)) {
    final winner = m.winnerTeamId;
    if (winner == null) {
      d++;
    } else if (winner == teamId) {
      w++;
    } else {
      l++;
    }
  }
  if (w + d + l == 0) return 'Standings appear after games are played.';
  return '$w–$d–$l';
}

String _ordinal(int n) {
  final mod = n % 100;
  if (mod >= 11 && mod <= 13) return '${n}th';
  return switch (n % 10) {
    1 => '${n}st',
    2 => '${n}nd',
    3 => '${n}rd',
    _ => '${n}th',
  };
}

Color _inkOn(Color kit) =>
    kit.computeLuminance() > 0.55 ? const Color(0xFF122019) : Colors.white;

Color _shift(Color color, double delta) {
  final hsl = HSLColor.fromColor(color);
  return hsl.withLightness((hsl.lightness + delta).clamp(0.0, 1.0)).toColor();
}

class _NoticeList extends ConsumerWidget {
  const _NoticeList({required this.team, required this.event});

  final Team team;
  final ({Tournament tournament, League? league})? event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes =
        ref.watch(notificationsProvider).asData?.value ??
        const <AppNotification>[];
    final hidden = ref.watch(dismissedNoticesProvider);
    final leagueId = event?.league?.id ?? event?.tournament.leagueId;
    final leagueNotes = notes
        .where(
          (note) =>
              note.scope == NotificationScope.league &&
              note.leagueId != null &&
              note.leagueId == leagueId &&
              !hidden.contains(note.id),
        )
        .toList();
    final teamNotes = notes
        .where(
          (note) =>
              note.scope == NotificationScope.team &&
              note.teamId == team.id &&
              !hidden.contains(note.id),
        )
        .toList();
    if (leagueNotes.isEmpty && teamNotes.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (leagueNotes.isNotEmpty)
          NoticeStack(label: 'League', notes: leagueNotes),
        if (teamNotes.isNotEmpty) NoticeStack(label: 'Coach', notes: teamNotes),
      ],
    );
  }
}
