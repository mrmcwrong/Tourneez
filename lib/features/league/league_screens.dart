import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/ui/access_code_card.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/manager_alerts.dart';
import 'package:tourneez/ui/notification_sheet.dart';
import 'package:tourneez/ui/viewer_controls.dart';
import 'package:tourneez/ui/format_config_editor.dart';
import 'package:tourneez/ui/int_number_field.dart';
import 'package:tourneez/ui/team_list_picker.dart';
import 'package:tourneez/ui/theme.dart';
import 'package:tourneez/ui/venue_overview.dart';
import 'package:tourneez/ui/widgets.dart';

void _goBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go('/');
  }
}

Future<void> _offerResetLeagueScores(
  BuildContext context,
  WidgetRef ref,
  League league,
) async {
  if (league.status != LeagueStatus.active &&
      league.status != LeagueStatus.completed) {
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Reset all scores?'),
      content: Text(
        'Clear every score in the current season of “${league.name}” '
        'and restart each division’s fixtures. Career stats from any '
        'completed division seasons will be undone. This cannot be undone.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Reset scores'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final err = await ref
      .read(repositoryProvider)
      .resetLeagueSeasonScores(league.id);
  if (!context.mounted) return;
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(err ?? 'All scores reset')));
}

class CreateLeagueScreen extends ConsumerStatefulWidget {
  const CreateLeagueScreen({super.key});

  @override
  ConsumerState<CreateLeagueScreen> createState() => _CreateLeagueScreenState();
}

class _CreateLeagueScreenState extends ConsumerState<CreateLeagueScreen> {
  final _name = TextEditingController();
  final _divisions = <TextEditingController>[
    TextEditingController(text: 'Division 1'),
  ];
  TournamentFormat _format = TournamentFormat.roundRobin;
  late TournamentConfig _config = TournamentConfig.defaultsFor(
    TournamentFormat.roundRobin,
  );
  int _promote = 2;
  int _relegate = 2;
  bool _promoEnabled = true;
  bool _saving = false;

  bool get _showPromoUi =>
      _divisions.length >= 2 && formatAllowsPromoReleg(_format);

  @override
  void dispose() {
    _name.dispose();
    for (final c in _divisions) {
      c.dispose();
    }
    super.dispose();
  }

  void _setFormat(TournamentFormat format) {
    setState(() {
      _format = format;
      _config = TournamentConfig.defaultsFor(format);
      if (!formatAllowsPromoReleg(format)) {
        _promoEnabled = false;
      } else if (_divisions.length >= 2) {
        _promoEnabled = true;
      }
    });
  }

  void _addDivision() {
    setState(() {
      _divisions.add(
        TextEditingController(text: 'Division ${_divisions.length + 1}'),
      );
      if (formatAllowsPromoReleg(_format) && _divisions.length >= 2) {
        _promoEnabled = true;
      }
    });
  }

  void _removeDivision(int index) {
    if (_divisions.length <= 1) return;
    final removed = _divisions.removeAt(index);
    setState(() {});
    // Dispose after the TextField unmounts — disposing mid-build causes
    // `_dependents.isEmpty` assertion failures.
    WidgetsBinding.instance.addPostFrameCallback((_) => removed.dispose());
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Enter a league name.')));
      return;
    }
    final names = _divisions
        .map((c) => c.text.trim())
        .where((n) => n.isNotEmpty)
        .toList();
    if (names.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Need at least 1 named division.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final id = await ref
          .read(repositoryProvider)
          .createLeague(
            name: name,
            divisionNames: names,
            format: _format,
            config: _config,
            promoteCount: _promote,
            relegateCount: _relegate,
            promoRelegEnabled:
                _promoEnabled &&
                formatAllowsPromoReleg(_format) &&
                names.length >= 2,
          );
      if (mounted) context.go('/league/$id');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _goBack(context),
        ),
        title: const Text('New league'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          20,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'League name',
              hintText: 'e.g. National Pyramid',
            ),
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 20),
          Text(
            'Divisions (top → bottom)',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _divisions.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            TextField(
              controller: _divisions[i],
              decoration: InputDecoration(
                labelText: i == 0 ? 'Top division' : 'Division ${i + 1}',
                suffixIcon: _divisions.length > 1
                    ? IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => _removeDivision(i),
                      )
                    : null,
              ),
            ),
          ],
          TextButton.icon(
            onPressed: _addDivision,
            icon: const Icon(Icons.add),
            label: const Text('Add division'),
          ),
          const Divider(height: 28),
          InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Format',
              border: OutlineInputBorder(),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<TournamentFormat>(
                isExpanded: true,
                value: _format,
                items: [
                  for (final f in TournamentFormat.values)
                    DropdownMenuItem(value: f, child: Text(f.label)),
                ],
                onChanged: (f) {
                  if (f != null) _setFormat(f);
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          FormatConfigEditor(
            format: _format,
            config: _config,
            teamCount: 0,
            onChanged: (c) => setState(() => _config = c),
          ),
          if (_showPromoUi) ...[
            const Divider(height: 28),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Promotion & relegation'),
              subtitle: const Text(
                'Move teams between divisions at the end of a season.',
              ),
              value: _promoEnabled,
              onChanged: (v) => setState(() => _promoEnabled = v),
            ),
            if (_promoEnabled) ...[
              IntNumberField(
                label: 'Promoted per boundary',
                value: _promote,
                min: 0,
                max: 10,
                helperText: 'How many teams move up from each lower division.',
                onChanged: (v) => setState(() => _promote = v),
              ),
              IntNumberField(
                label: 'Relegated per boundary',
                value: _relegate,
                min: 0,
                max: 10,
                helperText: 'How many teams drop from each higher division.',
                onChanged: (v) => setState(() => _relegate = v),
              ),
            ],
          ],
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _create,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Create league'),
          ),
        ],
      ),
    );
  }
}

class LeagueHubScreen extends ConsumerWidget {
  const LeagueHubScreen({super.key, required this.leagueId});

  final int leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leagueAsync = ref.watch(leagueProvider(leagueId));
    final divisionsAsync = ref.watch(divisionsProvider(leagueId));
    final promoReadyAsync = ref.watch(leaguePromoReadyProvider(leagueId));
    final nextSeasonReadyAsync = ref.watch(
      leagueNextSeasonReadyProvider(leagueId),
    );

    return leagueAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _goBack(context),
          ),
        ),
        body: const AppLoader(),
      ),
      error: (e, _) => Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _goBack(context),
          ),
        ),
        body: EmptyState(
          icon: Icons.error_outline,
          title: 'League not found',
          message: friendlyErrorMessage(e),
        ),
      ),
      data: (league) {
        if (league == null) {
          return Scaffold(
            appBar: AppBar(
              leading: IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () => _goBack(context),
              ),
            ),
            body: const EmptyState(
              icon: Icons.search_off,
              title: 'League not found',
              message: 'It may have been deleted.',
            ),
          );
        }

        final manager = ref.watch(viewerProvider).isManager;
        final showVenues = manager || league.config.familyView.showVenues;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => _goBack(context),
            ),
            // The name is given room as a page heading below instead; league
            // names are routinely too long for an app bar beside the chip.
            title: const Text('League'),
            actions: [
              if (manager) ManagerAlertsButton(leagueId: league.id),
              if (showVenues)
                IconButton(
                  tooltip: 'League venues map',
                  onPressed: () {
                    final divisions =
                        divisionsAsync.value ?? const <Division>[];
                    final ids = [
                      for (final d in divisions)
                        if (d.currentTournamentId != null)
                          d.currentTournamentId!,
                    ];
                    showVenueOverviewSheet(
                      context,
                      ref,
                      title: 'League venues',
                      tournamentIds: ids,
                    );
                  },
                  icon: const Icon(Icons.map_outlined),
                ),
              LeagueStatusChip(
                status: league.status,
                onTap:
                    manager &&
                        (league.status == LeagueStatus.active ||
                            league.status == LeagueStatus.completed)
                    ? () => _offerResetLeagueScores(context, ref, league)
                    : null,
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: divisionsAsync.when(
            loading: () => const SkeletonList(itemCount: 4),
            error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
            data: (divisions) {
              final promoReady = promoReadyAsync.asData?.value == true;
              final nextSeasonReady =
                  nextSeasonReadyAsync.asData?.value == true;
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 4, 2, 2),
                    child: Text(
                      league.name,
                      style: TourneezText.display.copyWith(fontSize: 28),
                    ),
                  ),
                  _LeagueFacts(league: league, divisionCount: divisions.length),
                  SectionHeader(
                    title: 'Divisions',
                    count: divisions.isEmpty ? null : divisions.length,
                  ),
                  for (var i = 0; i < divisions.length; i++)
                    EntranceFade(
                      index: i,
                      child: _DivisionCard(
                        league: league,
                        division: divisions[i],
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (manager &&
                      (league.status == LeagueStatus.draft ||
                          divisions.every(
                            (d) => d.currentTournamentId == null,
                          )))
                    FilledButton.icon(
                      onPressed: () async {
                        final err = await ref
                            .read(repositoryProvider)
                            .startLeagueSeason(leagueId);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(err ?? 'Season started')),
                          );
                        }
                      },
                      icon: const Icon(Icons.play_arrow),
                      label: Text(
                        league.seasonNumber == 1
                            ? 'Start season'
                            : 'Start season ${league.seasonNumber}',
                      ),
                    ),
                  if (manager && league.canUsePromoReleg && promoReady)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton.tonalIcon(
                        onPressed: () => _showPromoReleg(context, ref, league),
                        icon: const Icon(Icons.swap_vert),
                        label: const Text('Apply promotion & relegation'),
                      ),
                    ),
                  if (manager && !league.canUsePromoReleg && nextSeasonReady)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: FilledButton(
                        onPressed: () async {
                          final err = await ref
                              .read(repositoryProvider)
                              .advanceLeagueToNextSeason(leagueId);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  err ??
                                      'Advanced to season ${league.seasonNumber + 1}',
                                ),
                              ),
                            );
                          }
                        },
                        child: const Text('Next season'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () => context.push('/league/$leagueId/archive'),
                    icon: const Icon(Icons.history),
                    label: const Text('Past seasons'),
                  ),
                  if (manager) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => showComposeNotificationSheet(
                        context,
                        ref,
                        scope: NotificationScope.league,
                        leagueId: league.id,
                        audienceLabel: league.name,
                        createdByRole: AppRole.manager.name,
                      ),
                      icon: const Icon(Icons.campaign_outlined),
                      label: const Text('Notify league'),
                    ),
                    const SizedBox(height: 12),
                    _LeagueReferees(leagueId: league.id),
                    const SectionHeader(title: 'Family site'),
                    const FamilySiteCard(),
                    const SectionHeader(title: 'Family view'),
                    // Collapsed by default: it is a set-once preference, and
                    // open switches crowded out the divisions.
                    _CollapsibleSection(
                      title: 'What families see',
                      icon: Icons.visibility_outlined,
                      child: FamilyViewSettingsCard(
                        embedded: true,
                        settings: league.config.familyView,
                        onChanged: (next) {
                          ref
                              .read(repositoryProvider)
                              .updateLeague(
                                id: league.id,
                                config: league.config.copyWith(
                                  familyView: next,
                                ),
                              );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        side: BorderSide(
                          color: Theme.of(
                            context,
                          ).colorScheme.error.withValues(alpha: 0.4),
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('Delete league?'),
                            content: Text(
                              'Delete "${league.name}" and its seasons?',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Delete'),
                              ),
                            ],
                          ),
                        );
                        if (ok == true && context.mounted) {
                          await ref
                              .read(repositoryProvider)
                              .deleteLeague(leagueId);
                          if (context.mounted) context.go('/');
                        }
                      },
                      label: const Text('Delete league'),
                    ),
                  ],
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showPromoReleg(
    BuildContext context,
    WidgetRef ref,
    League league,
  ) async {
    final moves = await ref
        .read(repositoryProvider)
        .previewPromoReleg(league.id);
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Promotion & relegation'),
        content: SizedBox(
          width: 400,
          child: moves.isEmpty
              ? const Text('No moves with current settings.')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final m in moves)
                      ListTile(
                        dense: true,
                        leading: Icon(
                          m.promoted
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                          color: m.promoted ? Colors.green : Colors.orange,
                        ),
                        title: Text(m.teamName ?? 'Team #${m.teamId}'),
                        subtitle: Text(
                          '${m.fromDivisionName} → ${m.toDivisionName}',
                        ),
                      ),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      final err = await ref.read(repositoryProvider).applyPromoReleg(league.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              err ?? 'Rosters updated for season ${league.seasonNumber + 1}.',
            ),
          ),
        );
      }
    }
  }
}

/// Season, format, and promotion rules as scannable facts rather than one
/// long run-on subtitle.
class _LeagueFacts extends StatelessWidget {
  const _LeagueFacts({required this.league, required this.divisionCount});

  final League league;
  final int divisionCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final facts = <(String, String)>[
      ('Season', '${league.seasonNumber}'),
      ('Format', league.format.label),
      ('Divisions', '$divisionCount'),
      if (league.canUsePromoReleg)
        ('Up / down', '${league.promoteCount} / ${league.relegateCount}'),
    ];

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: TourneezCard(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          children: [
            for (var i = 0; i < facts.length; i++) ...[
              if (i > 0)
                Container(
                  width: 1,
                  height: 28,
                  color: TourneezTokens.of(context).hairline,
                ),
              Expanded(
                child: Column(
                  children: [
                    Eyebrow(facts[i].$1),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        facts[i].$2,
                        maxLines: 1,
                        style: TourneezText.stat.copyWith(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Card that hides low-frequency settings behind a tap so the main content
/// of a screen stays in view.
class _CollapsibleSection extends StatefulWidget {
  const _CollapsibleSection({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TourneezCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Icon(
                    widget.icon,
                    size: 20,
                    color: scheme.onSurface.withValues(alpha: 0.65),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.title,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                      ],
                    ),
                  ),
                  AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: TourneezTokens.durationFast,
                    child: Icon(
                      Icons.expand_more,
                      color: scheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: TourneezTokens.durationBase,
            curve: TourneezTokens.curveEmphasized,
            alignment: Alignment.topCenter,
            child: _open
                ? Column(
                    children: [
                      Divider(
                        height: 1,
                        color: TourneezTokens.of(context).hairline,
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: widget.child,
                      ),
                    ],
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _DivisionCard extends ConsumerWidget {
  const _DivisionCard({required this.league, required this.division});

  final League league;
  final Division division;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final teamsAsync = ref.watch(divisionTeamsProvider(division.id));
    final tournamentAsync = division.currentTournamentId == null
        ? const AsyncValue<Tournament?>.data(null)
        : ref.watch(tournamentProvider(division.currentTournamentId!));

    final scheme = Theme.of(context).colorScheme;
    // Tier 1 is the top flight; tint the rank badge so the ladder reads at a
    // glance when a league has several divisions.
    final tierColor = division.tierIndex == 0
        ? TourneezTokens.of(context).gold
        : scheme.primary;

    return TourneezCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: tierColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(TourneezTokens.radiusSm),
                  border: Border.all(color: tierColor.withValues(alpha: 0.3)),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${division.tierIndex + 1}',
                  style: TourneezText.stat.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: tierColor,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  division.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              tournamentAsync.when(
                data: (t) => t == null
                    ? const SizedBox.shrink()
                    : StatusChip(status: t.status),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),
            ],
          ),
          const SizedBox(height: 12),
          teamsAsync.when(
            loading: () => const Skeleton(height: 14),
            error: (e, _) => Text(friendlyErrorMessage(e)),
            data: (teams) => Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.groups_outlined,
                  size: 15,
                  color: scheme.onSurface.withValues(alpha: 0.5),
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    teams.isEmpty
                        ? 'No teams yet'
                        : '${teams.length} teams · '
                              '${teams.map((t) => t.team?.name ?? '#${t.teamId}').take(3).join(', ')}'
                              '${teams.length > 3 ? ' +${teams.length - 3} more' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurface.withValues(alpha: 0.62),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (ref.watch(viewerProvider).isManager)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _editRoster(context, ref),
                    child: const Text('Edit roster'),
                  ),
                ),
              if (ref.watch(viewerProvider).isManager &&
                  division.currentTournamentId != null)
                const SizedBox(width: 10),
              if (division.currentTournamentId != null)
                Expanded(
                  child: FilledButton(
                    onPressed: () => context.push(
                      '/tournament/${division.currentTournamentId}',
                    ),
                    child: const Text('Open season'),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editRoster(BuildContext context, WidgetRef ref) async {
    final current = await ref
        .read(repositoryProvider)
        .getDivisionTeams(division.id);
    final selected = current.map((t) => t.teamId).toSet();
    final occupied = await ref
        .read(repositoryProvider)
        .teamsInOtherDivisions(
          leagueId: league.id,
          excludeDivisionId: division.id,
        );

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (ctx) => _DivisionRosterSheet(
        division: division,
        initialSelected: selected,
        occupied: occupied,
      ),
    );
  }
}

class _DivisionRosterSheet extends ConsumerStatefulWidget {
  const _DivisionRosterSheet({
    required this.division,
    required this.initialSelected,
    required this.occupied,
  });

  final Division division;
  final Set<int> initialSelected;
  final Map<int, String> occupied;

  @override
  ConsumerState<_DivisionRosterSheet> createState() =>
      _DivisionRosterSheetState();
}

class _DivisionRosterSheetState extends ConsumerState<_DivisionRosterSheet> {
  late final Set<int> _selected = {...widget.initialSelected};

  @override
  Widget build(BuildContext context) {
    final library = ref.watch(teamsProvider).value ?? const <Team>[];
    final lists = ref.watch(teamListsProvider).value ?? const <TeamList>[];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          16,
          0,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '${widget.division.name} roster',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                'Teams already assigned to another division cannot be selected.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(
                    context,
                  ).colorScheme.onSurface.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: TeamListPicker(
                  library: library,
                  lists: lists,
                  selected: _selected,
                  occupiedElsewhere: widget.occupied,
                  onToggleTeam: (id) {
                    setState(() {
                      if (_selected.contains(id)) {
                        _selected.remove(id);
                      } else {
                        _selected.add(id);
                      }
                    });
                  },
                  onApplyList: (list) {
                    final available = list.teamIds
                        .where((tid) => !widget.occupied.containsKey(tid))
                        .toSet();
                    final skipped = list.teamIds.length - available.length;
                    setState(() {
                      _selected
                        ..clear()
                        ..addAll(available);
                    });
                    if (skipped > 0) {
                      showAppSnackBar(
                        'Skipped $skipped team${skipped == 1 ? '' : 's'} already in another division.',
                      );
                    } else {
                      showAppSnackBar(
                        'Loaded "${list.name}" (${available.length} teams)',
                      );
                    }
                  },
                ),
              ),
              FilledButton(
                onPressed: () async {
                  final nav = Navigator.of(context);
                  final err = await ref
                      .read(repositoryProvider)
                      .setDivisionTeams(
                        divisionId: widget.division.id,
                        teamIds: _selected.toList(),
                      );
                  if (!mounted) return;
                  if (err != null) {
                    showAppSnackBar(err);
                  } else {
                    nav.pop();
                  }
                },
                child: Text('Save (${_selected.length} teams)'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LeagueArchiveScreen extends ConsumerWidget {
  const LeagueArchiveScreen({super.key, required this.leagueId});

  final int leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final leagueAsync = ref.watch(leagueProvider(leagueId));
    final archiveAsync = ref.watch(leagueArchiveProvider(leagueId));

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => _goBack(context),
        ),
        title: Text(
          leagueAsync.asData?.value?.name != null
              ? '${leagueAsync.asData!.value!.name} · Past seasons'
              : 'Past seasons',
        ),
      ),
      body: archiveAsync.when(
        loading: () => const SkeletonList(itemCount: 5),
        error: (e, _) => Center(child: Text(friendlyErrorMessage(e))),
        data: (seasons) {
          if (seasons.isEmpty) {
            return const EmptyState(
              icon: Icons.history,
              title: 'No past seasons yet',
              message:
                  'Completed division seasons will appear here so you can revisit results.',
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: seasons.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final t = seasons[index];
              return EntranceFade(
                index: index,
                child: TourneezCard(
                  accent: TourneezTokens.of(context).gold,
                  onTap: () => context.push('/tournament/${t.id}'),
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.emoji_events_outlined,
                        color: TourneezTokens.of(context).gold,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t.format.label,
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface
                                        .withValues(alpha: 0.6),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        size: 20,
                        color: Theme.of(
                          context,
                        ).colorScheme.onSurface.withValues(alpha: 0.35),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _LeagueReferees extends ConsumerWidget {
  const _LeagueReferees({required this.leagueId});

  final int leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final referees =
        ref.watch(refereesProvider).asData?.value ?? const <Referee>[];
    final links =
        ref.watch(leagueRefereeLinksProvider(leagueId)).asData?.value ??
        const <RefereeLeagueLink>[];
    final divisions =
        ref.watch(divisionsProvider(leagueId)).asData?.value ??
        const <Division>[];
    final linked = links.length;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.sports),
      title: const Text('Officials'),
      subtitle: Text(
        referees.isEmpty
            ? 'Add referees from the referees screen'
            : '$linked of ${referees.length} can work this league',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: referees.isEmpty
          ? null
          : () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (ctx) =>
                  _LeagueRefereeSheet(leagueId: leagueId, divisions: divisions),
            ),
    );
  }
}

class _LeagueRefereeSheet extends ConsumerStatefulWidget {
  const _LeagueRefereeSheet({required this.leagueId, required this.divisions});

  final int leagueId;
  final List<Division> divisions;

  @override
  ConsumerState<_LeagueRefereeSheet> createState() =>
      _LeagueRefereeSheetState();
}

class _LeagueRefereeSheetState extends ConsumerState<_LeagueRefereeSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final referees =
        ref.watch(refereesProvider).asData?.value ?? const <Referee>[];
    final links =
        ref.watch(leagueRefereeLinksProvider(widget.leagueId)).asData?.value ??
        const <RefereeLeagueLink>[];
    final linkByRef = {for (final link in links) link.refereeId: link};
    final shown = referees
        .where(
          (referee) => referee.displayName.toLowerCase().contains(
            _query.trim().toLowerCase(),
          ),
        )
        .toList();
    final height = MediaQuery.sizeOf(context).height * 0.72;
    return SizedBox(
      height: height,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Search officials',
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          Expanded(
            child: ListView(
              children: [
                for (final referee in shown)
                  _RefereeLinkTile(
                    referee: referee,
                    link: linkByRef[referee.id],
                    divisions: widget.divisions,
                    onChanged: (linked, all, ids) {
                      ref
                          .read(repositoryProvider)
                          .setLeagueReferee(
                            leagueId: widget.leagueId,
                            refereeId: referee.id,
                            linked: linked,
                            allDivisions: all,
                            divisionIds: ids,
                          );
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RefereeLinkTile extends StatelessWidget {
  const _RefereeLinkTile({
    required this.referee,
    required this.link,
    required this.divisions,
    required this.onChanged,
  });

  final Referee referee;
  final RefereeLeagueLink? link;
  final List<Division> divisions;
  final void Function(bool linked, bool allDivisions, List<int> divisionIds)
  onChanged;

  @override
  Widget build(BuildContext context) {
    final linked = link != null;
    final all = link?.allDivisions ?? true;
    return Column(
      children: [
        SwitchListTile(
          title: Text(referee.displayName),
          subtitle: Text(referee.active ? 'Can be scheduled' : 'Inactive'),
          value: linked,
          onChanged: (v) => onChanged(v, true, const []),
        ),
        if (linked && divisions.length > 1)
          SwitchListTile(
            title: const Text('All divisions'),
            value: all,
            onChanged: (v) => onChanged(
              true,
              v,
              v ? const [] : [for (final d in divisions) d.id],
            ),
          ),
        if (linked && !all)
          for (final division in divisions)
            CheckboxListTile(
              title: Text(division.name),
              value: link!.divisionIds.contains(division.id),
              onChanged: (checked) {
                final ids = [...link!.divisionIds];
                if (checked == true) {
                  ids.add(division.id);
                } else {
                  ids.remove(division.id);
                }
                onChanged(true, false, ids);
              },
            ),
      ],
    );
  }
}
