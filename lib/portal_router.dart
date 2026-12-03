import 'package:go_router/go_router.dart';
import 'package:tourneez/features/league/league_screens.dart';
import 'package:tourneez/features/portal/portal_shell.dart';
import 'package:tourneez/features/tournament/tournament_hub_screen.dart';
import 'package:tourneez/portal_unlock.dart';

final portalRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: portalUnlocked,
  redirect: (context, state) {
    final atHome = state.uri.path == '/';
    if (!portalUnlocked.value && !atHome) return '/';
    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (context, state) => const PortalShell()),
    GoRoute(
      path: '/league/:id',
      builder: (context, state) {
        final id = int.parse(state.pathParameters['id']!);
        return LeagueHubScreen(leagueId: id);
      },
      routes: [
        GoRoute(
          path: 'archive',
          builder: (context, state) {
            final id = int.parse(state.pathParameters['id']!);
            return LeagueArchiveScreen(leagueId: id);
          },
        ),
      ],
    ),
    GoRoute(
      path: '/tournament/:id',
      builder: (context, state) {
        final id = int.parse(state.pathParameters['id']!);
        return TournamentHubScreen(tournamentId: id);
      },
    ),
  ],
);
