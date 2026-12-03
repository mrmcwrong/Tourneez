import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/theme_provider.dart';

const viewerRoleKey = 'viewer_role';
const viewerFamilyTeamKey = 'viewer_family_team_id';
const viewerRefereeKey = 'viewer_referee_id';

AppRole _roleFromPrefs(String? raw) {
  return switch (raw) {
    'coach' => AppRole.coach,
    'parent' => AppRole.parent,
    'referee' => AppRole.referee,
    'family' => AppRole.parent,
    _ => AppRole.manager,
  };
}

class ViewerNotifier extends Notifier<ViewerSettings> {
  @override
  ViewerSettings build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return ViewerSettings(
      role: _roleFromPrefs(prefs.getString(viewerRoleKey)),
      familyTeamId: prefs.getInt(viewerFamilyTeamKey),
      refereeId: prefs.getInt(viewerRefereeKey),
    );
  }

  Future<void> setRole(AppRole role) async {
    state = state.copyWith(role: role);
    await ref
        .read(sharedPreferencesProvider)
        .setString(viewerRoleKey, role.name);
  }

  Future<void> setFamilyTeam(int? teamId) async {
    state = state.copyWith(
      familyTeamId: teamId,
      clearFamilyTeam: teamId == null,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    if (teamId == null) {
      await prefs.remove(viewerFamilyTeamKey);
    } else {
      await prefs.setInt(viewerFamilyTeamKey, teamId);
    }
  }

  Future<void> setReferee(int? refereeId) async {
    state = state.copyWith(
      refereeId: refereeId,
      clearReferee: refereeId == null,
    );
    final prefs = ref.read(sharedPreferencesProvider);
    if (refereeId == null) {
      await prefs.remove(viewerRefereeKey);
    } else {
      await prefs.setInt(viewerRefereeKey, refereeId);
    }
  }
}

final viewerProvider = NotifierProvider<ViewerNotifier, ViewerSettings>(
  ViewerNotifier.new,
);

/// Notices hidden on this view only. A parent closing one leaves it on the
/// coach screen, and the other way around.
class DismissedNoticesNotifier extends Notifier<Set<int>> {
  late String _key;

  @override
  Set<int> build() {
    final viewer = ref.watch(viewerProvider);
    _key = switch (viewer.role) {
      AppRole.parent => 'dismissed_notices_parent_${viewer.familyTeamId ?? 0}',
      AppRole.coach => 'dismissed_notices_coach_${viewer.familyTeamId ?? 0}',
      AppRole.referee => 'dismissed_notices_referee_${viewer.refereeId ?? 0}',
      AppRole.manager => 'dismissed_notices_manager',
    };
    final raw =
        ref.read(sharedPreferencesProvider).getStringList(_key) ?? const [];
    return {for (final id in raw) ?int.tryParse(id)};
  }

  Future<void> dismiss(int id) async {
    if (state.contains(id)) return;
    final next = {...state, id};
    state = next;
    await ref.read(sharedPreferencesProvider).setStringList(_key, [
      for (final value in next) '$value',
    ]);
  }
}

final dismissedNoticesProvider =
    NotifierProvider<DismissedNoticesNotifier, Set<int>>(
      DismissedNoticesNotifier.new,
    );

/// Family visibility for a tournament. League-linked events use the league's flags.
final familyViewForTournamentProvider =
    Provider.family<FamilyViewSettings, int>((ref, tournamentId) {
      final tournament = ref
          .watch(tournamentProvider(tournamentId))
          .asData
          ?.value;
      if (tournament == null) return FamilyViewSettings.defaults;
      final leagueId = tournament.leagueId;
      if (leagueId != null) {
        final league = ref.watch(leagueProvider(leagueId)).asData?.value;
        if (league != null) return league.config.familyView;
      }
      return tournament.config.familyView;
    });
