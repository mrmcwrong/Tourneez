import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/domain/schedule_format.dart';
import 'package:tourneez/features/home/parent_home_screen.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/calendar_share.dart';
import 'package:tourneez/ui/notice_stack.dart';
import 'package:tourneez/ui/viewer_controls.dart';
import 'package:tourneez/ui/widgets.dart';

void _openViewSwitcher(BuildContext context) {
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
}

class RefereeHomeScreen extends ConsumerWidget {
  const RefereeHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer = ref.watch(viewerProvider);
    final refereesAsync = ref.watch(refereesProvider);
    return refereesAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(
          title: const Text('Referee'),
          actions: [
            IconButton(
              tooltip: AppKind.portal ? 'Account' : 'Switch view',
              onPressed: () => _openViewSwitcher(context),
              icon: const Icon(Icons.visibility_outlined),
            ),
          ],
        ),
        body: const AppLoader(label: 'Loading referees'),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(
          title: const Text('Referee'),
          actions: [
            IconButton(
              tooltip: AppKind.portal ? 'Account' : 'Switch view',
              onPressed: () => _openViewSwitcher(context),
              icon: const Icon(Icons.visibility_outlined),
            ),
          ],
        ),
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load referees',
          message: friendlyErrorMessage(e),
        ),
      ),
      data: (referees) {
        final referee = referees
            .where((r) => r.id == viewer.refereeId)
            .firstOrNull;
        if (referee == null) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Referee'),
              actions: [
                IconButton(
                  tooltip: AppKind.portal ? 'Account' : 'Switch view',
                  onPressed: () => _openViewSwitcher(context),
                  icon: const Icon(Icons.visibility_outlined),
                ),
              ],
            ),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const ViewerSwitcherCard(),
                const SizedBox(height: 16),
                EmptyState(
                  icon: Icons.sports,
                  title: referees.isEmpty
                      ? 'No referees yet'
                      : 'Choose a referee',
                  message: '',
                ),
                for (final person in referees)
                  ListTile(
                    title: Text(person.displayName),
                    subtitle: Text(person.active ? 'Active' : 'Inactive'),
                    onTap: () =>
                        ref.read(viewerProvider.notifier).setReferee(person.id),
                  ),
              ],
            ),
          );
        }
        return _RefereeBoard(referee: referee);
      },
    );
  }
}

class _RefereeBoard extends ConsumerWidget {
  const _RefereeBoard({required this.referee});

  final Referee referee;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dutiesAsync = ref.watch(refereeDutiesProvider(referee.id));
    final links =
        ref.watch(refereeLinksProvider(referee.id)).asData?.value ??
        const <RefereeLeagueLink>[];
    final hidden = ref.watch(dismissedNoticesProvider);
    final leagueIds = {
      for (final link in links) link.leagueId,
      for (final duty in dutiesAsync.asData?.value ?? const [])
        ?duty.tournament?.leagueId,
    };
    final leagueNotes =
        (ref.watch(notificationsProvider).asData?.value ??
                const <AppNotification>[])
            .where(
              (note) =>
                  note.scope == NotificationScope.league &&
                  note.leagueId != null &&
                  leagueIds.contains(note.leagueId) &&
                  !hidden.contains(note.id),
            )
            .toList();
    final teams = ref.watch(teamsProvider).asData?.value ?? const <Team>[];
    final byId = {for (final team in teams) team.id: team};
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(referee.displayName),
        actions: [
          IconButton(
            tooltip: AppKind.portal ? 'Account' : 'Switch view',
            onPressed: () => _openViewSwitcher(context),
            icon: const Icon(Icons.visibility_outlined),
          ),
        ],
      ),
      body: dutiesAsync.when(
        loading: () => const AppLoader(),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load assignments',
          message: friendlyErrorMessage(e),
        ),
        data: (duties) {
          final now = DateTime.now();
          final weekEnd = now.add(const Duration(days: 7));
          final thisWeek = duties.where((duty) {
            final when = duty.match.scheduledAt;
            if (when == null) return false;
            if (duty.assignment.status == RefereeAssignmentStatus.declined) {
              return false;
            }
            return !when.isBefore(now.subtract(const Duration(hours: 3))) &&
                when.isBefore(weekEnd);
          }).length;
          final upcoming =
              <
                ({MatchReferee assignment, Match match, Tournament? tournament})
              >[];
          final past =
              <
                ({MatchReferee assignment, Match match, Tournament? tournament})
              >[];
          for (final duty in duties) {
            final when = duty.match.scheduledAt;
            final played =
                duty.match.isCompleted ||
                (when != null &&
                    when.isBefore(now.subtract(const Duration(hours: 3))));
            if (played) {
              past.add(duty);
            } else {
              upcoming.add(duty);
            }
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              Text(
                [
                  if (referee.phone != null) referee.phone!,
                  if (referee.email != null) referee.email!,
                  if (referee.notes != null) referee.notes!,
                ].join(' · '),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.7),
                ),
              ),
              const SizedBox(height: 8),
              if (leagueNotes.isNotEmpty)
                NoticeStack(label: 'League', notes: leagueNotes),
              const SizedBox(height: 8),
              Text(
                '$thisWeek game${thisWeek == 1 ? '' : 's'} in the next 7 days',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => _export(context, upcoming, byId),
                icon: const Icon(Icons.calendar_month_outlined),
                label: const Text('Export calendar'),
              ),
              const SizedBox(height: 16),
              if (upcoming.isEmpty)
                const EmptyState(
                  icon: Icons.event_busy_outlined,
                  title: 'No upcoming games',
                  message:
                      'When a league schedules you, the games show up here.',
                ),
              for (final duty in upcoming) _DutyCard(duty: duty, teams: byId),
              if (past.isNotEmpty) _PastGames(duties: past, teams: byId),
            ],
          );
        },
      ),
    );
  }

  String _summary(Match match, Map<int, Team> teams) {
    final home = teams[match.homeTeamId]?.name ?? 'TBD';
    final away = teams[match.awayTeamId]?.name ?? 'TBD';
    return '$home vs $away';
  }

  Future<void> _export(
    BuildContext context,
    List<({MatchReferee assignment, Match match, Tournament? tournament})>
    duties,
    Map<int, Team> teams,
  ) async {
    final events = <CalendarEventDraft>[];
    for (final duty in duties) {
      final draft = calendarEventForMatch(
        match: duty.match,
        summary: '${_summary(duty.match, teams)} · referee',
        description: duty.tournament?.name,
      );
      if (draft != null) events.add(draft);
    }
    if (!context.mounted) return;
    if (events.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No scheduled games to export.')),
      );
      return;
    }
    await shareIcsFile(
      context,
      ics: buildEventsIcs(calendarName: referee.displayName, events: events),
      fileName: 'tourneez-referee-${referee.id}.ics',
      subject: '${referee.displayName} assignments',
    );
  }
}

class _PastGames extends StatefulWidget {
  const _PastGames({required this.duties, required this.teams});

  final List<({MatchReferee assignment, Match match, Tournament? tournament})>
  duties;
  final Map<int, Team> teams;

  @override
  State<_PastGames> createState() => _PastGamesState();
}

class _PastGamesState extends State<_PastGames> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton.icon(
          onPressed: () => setState(() => _open = !_open),
          icon: Icon(_open ? Icons.expand_less : Icons.history),
          label: Text(
            _open ? 'Hide past games' : 'Past games (${widget.duties.length})',
          ),
        ),
        if (_open)
          for (final duty in widget.duties)
            _DutyCard(duty: duty, teams: widget.teams),
      ],
    );
  }
}

class _DutyCard extends StatelessWidget {
  const _DutyCard({required this.duty, required this.teams});

  final ({MatchReferee assignment, Match match, Tournament? tournament}) duty;
  final Map<int, Team> teams;

  @override
  Widget build(BuildContext context) {
    final match = duty.match;
    final home = teams[match.homeTeamId]?.name ?? 'TBD';
    final away = teams[match.awayTeamId]?.name ?? 'TBD';
    return TourneezCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: () => _openDetail(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$home vs $away',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            [
              duty.tournament?.name ?? 'Game',
              duty.assignment.role.name,
              if (match.scheduledAt != null)
                formatMatchKickoff(match.scheduledAt!),
              if (match.location != null) match.location!,
              if (match.homeJerseyArgb != null && match.awayJerseyArgb != null)
                'kits set',
            ].join(' · '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (match.homeJerseyArgb != null || match.awayJerseyArgb != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  _swatch(match.homeJerseyArgb),
                  const SizedBox(width: 8),
                  const Text('vs'),
                  const SizedBox(width: 8),
                  _swatch(match.awayJerseyArgb),
                ],
              ),
            ),
          if (match.scheduledAt != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => openGoogleCalendar(
                  googleCalendarTemplateUrl(
                    title: '$home vs $away',
                    start: match.scheduledAt!,
                    end: matchEndTime(match),
                    details: duty.tournament?.name,
                    location: match.location,
                  ),
                ),
                icon: const Icon(Icons.event_available_outlined, size: 18),
                label: const Text('Add to Google Calendar'),
              ),
            ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context) {
    final match = duty.match;
    TournamentTeam? side(int? teamId) {
      final team = teamId == null ? null : teams[teamId];
      if (team == null) return null;
      return TournamentTeam(
        id: 0,
        tournamentId: match.tournamentId,
        teamId: team.id,
        team: team,
      );
    }

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ParentGameDetailScreen(
          match: match,
          home: side(match.homeTeamId),
          away: side(match.awayTeamId),
          title: duty.tournament?.name ?? 'Game',
        ),
      ),
    );
  }

  Widget _swatch(int? argb) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: argb == null ? Colors.transparent : Color(argb),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black26),
      ),
    );
  }
}
