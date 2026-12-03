import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/features/home/coach_home_screen.dart';
import 'package:tourneez/features/home/parent_home_screen.dart';
import 'package:tourneez/features/home/referee_home_screen.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/manager_alerts.dart';
import 'package:tourneez/ui/theme.dart';
import 'package:tourneez/ui/viewer_controls.dart';
import 'package:tourneez/ui/widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tournamentsAsync = ref.watch(tournamentsProvider);
    final leaguesAsync = ref.watch(leaguesProvider);
    final viewer = ref.watch(viewerProvider);
    if (viewer.isReferee) return const RefereeHomeScreen();
    if (viewer.isCoach) return const CoachHomeScreen();
    if (viewer.isParent) return const ParentHomeScreen();
    final manager = viewer.isManager;
    final theme = Theme.of(context);

    return IconButtonTheme(
      data: IconButtonThemeData(
        style: IconButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.all(6),
          minimumSize: const Size(36, 36),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: theme.scaffoldBackgroundColor,
              surfaceTintColor: Colors.transparent,
              scrolledUnderElevation: 0,
              titleSpacing: 20,
              shape: Border(
                bottom: BorderSide(color: TourneezTokens.of(context).hairline),
              ),
              title: const BrandWordmark(),
              actions: [
                const ManagerAlertsButton(),
                _RoleButton(manager: manager),
                IconButton(
                  tooltip: 'Referees',
                  onPressed: () => context.push('/referees'),
                  icon: const Icon(Icons.sports),
                ),
                IconButton(
                  tooltip: 'Teams',
                  onPressed: () => context.push('/teams'),
                  icon: const Icon(Icons.groups_outlined),
                ),
                IconButton(
                  tooltip: 'Venues',
                  onPressed: () => context.push('/venues'),
                  icon: const Icon(Icons.place_outlined),
                ),
                IconButton(
                  tooltip: 'App settings',
                  onPressed: () => context.push('/settings'),
                  icon: const Icon(Icons.settings_outlined),
                ),
                const SizedBox(width: 6),
              ],
            ),
            SliverToBoxAdapter(
              child: _Hero(
                tournaments: tournamentsAsync.value ?? const [],
                leagues: leaguesAsync.value ?? const [],
              ),
            ),
            leaguesAsync.when(
              loading: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
              error: (_, _) =>
                  const SliverToBoxAdapter(child: SizedBox.shrink()),
              data: (leagues) {
                if (leagues.isEmpty) {
                  return const SliverToBoxAdapter(child: SizedBox.shrink());
                }
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                  sliver: SliverList.list(
                    children: [
                      SectionHeader(title: 'Leagues', count: leagues.length),
                      for (var i = 0; i < leagues.length; i++)
                        EntranceFade(
                          index: i,
                          child: _LeagueTile(league: leagues[i]),
                        ),
                    ],
                  ),
                );
              },
            ),
            tournamentsAsync.when(
              loading: () => const SliverToBoxAdapter(child: SkeletonList()),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  icon: Icons.error_outline,
                  title: 'Could not load tournaments',
                  message: friendlyErrorMessage(e),
                ),
              ),
              data: (tournaments) {
                final leagues = leaguesAsync.value ?? const <League>[];
                if (tournaments.isEmpty && leagues.isEmpty) {
                  return SliverFillRemaining(
                    hasScrollBody: false,
                    child: EmptyState(
                      icon: Icons.emoji_events_outlined,
                      title: 'Ready when you are',
                      message: manager
                          ? 'Spin up a knockout bracket or a multi-division league with promotion and relegation.'
                          : 'When a league is published for families, its schedule and scores show up here.',
                    ),
                  );
                }

                final active = tournaments
                    .where((t) => t.status == TournamentStatus.active)
                    .toList();
                final drafts = manager
                    ? tournaments
                          .where((t) => t.status == TournamentStatus.draft)
                          .toList()
                    : const <Tournament>[];
                final done = tournaments
                    .where((t) => t.status == TournamentStatus.completed)
                    .toList();

                var row = 0;
                Widget tile(Tournament t) => EntranceFade(
                  index: row++,
                  child: _TournamentTile(tournament: t),
                );

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                  sliver: SliverList.list(
                    children: [
                      if (active.isNotEmpty) ...[
                        SectionHeader(title: 'Active', count: active.length),
                        ...active.map(tile),
                      ],
                      if (drafts.isNotEmpty) ...[
                        SectionHeader(title: 'Drafts', count: drafts.length),
                        ...drafts.map(tile),
                      ],
                      if (done.isNotEmpty) ...[
                        SectionHeader(title: 'Completed', count: done.length),
                        ...done.map(tile),
                      ],
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        floatingActionButton: manager
            ? _CreateSpeedDial(
                onLeague: () => context.push('/create-league'),
                onTournament: () => context.push('/create'),
              )
            : null,
      ),
    );
  }
}

/// Tagline plus a live read on what is running right now.
class _Hero extends StatelessWidget {
  const _Hero({required this.tournaments, required this.leagues});

  final List<Tournament> tournaments;
  final List<League> leagues;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final activeCount = tournaments
        .where((t) => t.status == TournamentStatus.active)
        .length;
    final liveLeagues = leagues
        .where((l) => l.status == LeagueStatus.active)
        .length;

    return PitchBackdrop(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Leagues, brackets, and seasons —\nall in one pocket.',
              style: theme.textTheme.bodyLarge?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.64),
                height: 1.4,
              ),
            ),
            if (activeCount > 0 || liveLeagues > 0) ...[
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (liveLeagues > 0)
                    _Stat(
                      count: liveLeagues,
                      label: liveLeagues == 1
                          ? 'season running'
                          : 'seasons running',
                      color: scheme.secondary,
                    ),
                  if (activeCount > 0)
                    _Stat(
                      count: activeCount,
                      label: activeCount == 1
                          ? 'tournament live'
                          : 'tournaments live',
                      color: scheme.primary,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.count, required this.label, required this.color});

  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 12, 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(TourneezTokens.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 22,
            height: 22,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(
              '$count',
              style: TourneezText.stat.copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TourneezText.eyebrow.copyWith(fontSize: 10, color: color),
          ),
        ],
      ),
    );
  }
}

/// Current viewing role. Icon-only so the app bar still fits a wordmark plus
/// the three destinations on a narrow phone.
class _RoleButton extends StatelessWidget {
  const _RoleButton({required this.manager});

  final bool manager;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: manager ? 'Viewing as manager' : 'Switch view',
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
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            manager
                ? Icons.admin_panel_settings_outlined
                : Icons.family_restroom_outlined,
          ),
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: manager ? scheme.primary : scheme.secondary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  width: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CreateSpeedDial extends StatefulWidget {
  const _CreateSpeedDial({required this.onLeague, required this.onTournament});

  final VoidCallback onLeague;
  final VoidCallback onTournament;

  @override
  State<_CreateSpeedDial> createState() => _CreateSpeedDialState();
}

class _CreateSpeedDialState extends State<_CreateSpeedDial>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _open = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: TourneezTokens.durationBase,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() {
      _open = !_open;
      if (_open) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Each action scales up from the FAB rather than simply appearing.
    Widget action(double start, Widget child) {
      final curve = CurvedAnimation(
        parent: _ctrl,
        curve: Interval(start, 1, curve: TourneezTokens.curveEmphasized),
      );
      return ScaleTransition(
        scale: curve,
        alignment: Alignment.bottomRight,
        child: FadeTransition(opacity: curve, child: child),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        _VerticalReveal(
          factor: CurvedAnimation(
            parent: _ctrl,
            curve: TourneezTokens.curveEmphasized,
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                action(
                  0.15,
                  FloatingActionButton.extended(
                    heroTag: 'league',
                    onPressed: () {
                      _toggle();
                      widget.onLeague();
                    },
                    backgroundColor: scheme.secondary,
                    icon: const Icon(Icons.layers_outlined),
                    label: const Text('New league'),
                  ),
                ),
                const SizedBox(height: 10),
                action(
                  0,
                  FloatingActionButton.extended(
                    heroTag: 'tournament',
                    onPressed: () {
                      _toggle();
                      widget.onTournament();
                    },
                    icon: const Icon(Icons.account_tree_outlined),
                    label: const Text('New tournament'),
                  ),
                ),
              ],
            ),
          ),
        ),
        FloatingActionButton(
          heroTag: 'create',
          onPressed: _toggle,
          // Rotating the plus 45 degrees is what forms the close cross, so the
          // icon itself must stay Icons.add — swapping to Icons.close and
          // rotating it lands back on a plus.
          child: AnimatedRotation(
            turns: _open ? 0.125 : 0,
            duration: TourneezTokens.durationBase,
            curve: TourneezTokens.curveEmphasized,
            child: const Icon(Icons.add),
          ),
        ),
      ],
    );
  }
}

/// Collapses a child vertically, keeping it sized to its own width.
///
/// [SizeTransition] cannot be used here: on a vertical axis it aligns its
/// child to the horizontal start and takes all the width it is offered, which
/// stretches the Scaffold's FAB slot and throws the actions to the far left.
class _VerticalReveal extends StatelessWidget {
  const _VerticalReveal({required this.factor, required this.child});

  final Animation<double> factor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: factor,
      child: child,
      builder: (context, child) {
        if (factor.value == 0) return const SizedBox.shrink();
        return ClipRect(
          child: Align(
            alignment: Alignment.bottomRight,
            heightFactor: factor.value,
            widthFactor: 1,
            child: child,
          ),
        );
      },
    );
  }
}

class _LeagueTile extends StatelessWidget {
  const _LeagueTile({required this.league});

  final League league;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TourneezCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      accent: scheme.secondary.withValues(alpha: 0.75),
      onTap: () => context.push('/league/${league.id}'),
      child: Row(
        children: [
          _TileIcon(icon: Icons.layers_outlined, color: scheme.secondary),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  league.name,
                  style: Theme.of(context).textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 7),
                Row(
                  children: [
                    Eyebrow('Season ${league.seasonNumber}'),
                    const SizedBox(width: 10),
                    LeagueStatusChip(status: league.status),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rounded square behind a tile's glyph — reads cleaner than a circle avatar
/// next to square team logos.
class _TileIcon extends StatelessWidget {
  const _TileIcon({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Icon(icon, color: color, size: 21),
    );
  }
}

class _TournamentTile extends ConsumerWidget {
  const _TournamentTile({required this.tournament});
  final Tournament tournament;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final icon = switch (tournament.format.category) {
      TournamentCategory.bracket => Icons.account_tree_outlined,
      TournamentCategory.league => Icons.table_rows_outlined,
      TournamentCategory.hybrid => Icons.hub_outlined,
    };
    final dimmed = tournament.status == TournamentStatus.completed;

    return TourneezCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      accent: tournament.status == TournamentStatus.active
          ? scheme.primary
          : null,
      onTap: () => context.push('/tournament/${tournament.id}'),
      onLongPress: ref.watch(viewerProvider).isManager
          ? () => _confirmDelete(context, ref)
          : null,
      child: Opacity(
        opacity: dimmed ? 0.78 : 1,
        child: Row(
          children: [
            _TileIcon(icon: icon, color: scheme.primary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tournament.name,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Flexible(child: Eyebrow(tournament.format.label)),
                      const SizedBox(width: 10),
                      StatusChip(status: tournament.status),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => keyboardAware(
        context: ctx,
        child: AlertDialog(
          title: const Text('Delete tournament?'),
          content: Text('Delete "${tournament.name}" permanently?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ),
    );
    if (confirm == true) {
      await ref.read(repositoryProvider).deleteTournament(tournament.id);
    }
  }
}
