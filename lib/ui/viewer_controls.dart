import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/ui/access_code_card.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/theme.dart';
import 'package:tourneez/ui/widgets.dart';

/// Persistent strip so a family-view session is obvious on a single device.
class ViewerModeBanner extends ConsumerWidget {
  const ViewerModeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewer = ref.watch(viewerProvider);
    if (viewer.isManager) return const SizedBox.shrink();

    final teams = ref.watch(teamsProvider).asData?.value ?? const <Team>[];
    final referees =
        ref.watch(refereesProvider).asData?.value ?? const <Referee>[];
    final team = teams.where((t) => t.id == viewer.familyTeamId).firstOrNull;
    final referee = referees.where((r) => r.id == viewer.refereeId).firstOrNull;
    final scheme = Theme.of(context).colorScheme;
    final label = switch (viewer.role) {
      AppRole.coach =>
        team == null ? 'Viewing as coach' : 'Viewing as coach · ${team.name}',
      AppRole.parent =>
        team == null ? 'Viewing as parent' : 'Viewing as parent · ${team.name}',
      AppRole.referee =>
        referee == null
            ? 'Viewing as referee'
            : 'Viewing as referee · ${referee.displayName}',
      AppRole.manager => 'Viewing as manager',
    };

    return Material(
      color: scheme.tertiaryContainer,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: 32,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.visibility_outlined,
                size: 14,
                color: scheme.onTertiaryContainer.withValues(alpha: 0.8),
              ),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TourneezText.eyebrow.copyWith(
                    fontSize: 10,
                    color: scheme.onTertiaryContainer,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ViewerSwitcherCard extends ConsumerWidget {
  const ViewerSwitcherCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (AppKind.portal) return const PortalAccountCard();
    final viewer = ref.watch(viewerProvider);
    final teams = ref.watch(teamsProvider).asData?.value ?? const <Team>[];
    final referees =
        ref.watch(refereesProvider).asData?.value ?? const <Referee>[];
    final selected = teams
        .where((t) => t.id == viewer.familyTeamId)
        .firstOrNull;
    final selectedRef = referees
        .where((r) => r.id == viewer.refereeId)
        .firstOrNull;
    final scheme = Theme.of(context).colorScheme;

    return TourneezCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('View as'),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final tileWidth = ((constraints.maxWidth - 10) / 2).clamp(
                0.0,
                constraints.maxWidth,
              );
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  SizedBox(
                    width: tileWidth,
                    child: _RoleTile(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Manager',
                      caption: 'Full control',
                      selected: viewer.isManager,
                      color: scheme.primary,
                      onTap: () => ref
                          .read(viewerProvider.notifier)
                          .setRole(AppRole.manager),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _RoleTile(
                      icon: Icons.campaign_outlined,
                      title: 'Coach',
                      caption: 'Team notes',
                      selected: viewer.isCoach,
                      color: scheme.secondary,
                      onTap: () => ref
                          .read(viewerProvider.notifier)
                          .setRole(AppRole.coach),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _RoleTile(
                      icon: Icons.family_restroom_outlined,
                      title: 'Parent',
                      caption: 'Read only',
                      selected: viewer.isParent,
                      color: scheme.tertiary,
                      onTap: () => ref
                          .read(viewerProvider.notifier)
                          .setRole(AppRole.parent),
                    ),
                  ),
                  SizedBox(
                    width: tileWidth,
                    child: _RoleTile(
                      icon: Icons.sports,
                      title: 'Referee',
                      caption: 'Assignments',
                      selected: viewer.isReferee,
                      color: scheme.error,
                      onTap: () => ref
                          .read(viewerProvider.notifier)
                          .setRole(AppRole.referee),
                    ),
                  ),
                ],
              );
            },
          ),
          if (viewer.isFamily) ...[
            const SizedBox(height: 12),
            _PickerRow(
              icon: Icons.groups_outlined,
              eyebrow: 'Looking as',
              value: selected?.name ?? 'Choose a team',
              onTap: () => _pickTeam(context, ref, teams, viewer.familyTeamId),
            ),
          ],
          if (viewer.isReferee) ...[
            const SizedBox(height: 12),
            _PickerRow(
              icon: Icons.sports_outlined,
              eyebrow: 'Looking as',
              value: selectedRef?.displayName ?? 'Choose a referee',
              onTap: () =>
                  _pickReferee(context, ref, referees, viewer.refereeId),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _pickTeam(
    BuildContext context,
    WidgetRef ref,
    List<Team> teams,
    int? selectedId,
  ) async {
    final picked = await showModalBottomSheet<Object?>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All teams'),
              trailing: selectedId == null ? const Icon(Icons.check) : null,
              onTap: () => Navigator.pop(ctx, false),
            ),
            for (final team in teams)
              ListTile(
                title: Text(team.name),
                trailing: selectedId == team.id
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, team),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    if (picked == false) {
      await ref.read(viewerProvider.notifier).setFamilyTeam(null);
    } else if (picked is Team) {
      await ref.read(viewerProvider.notifier).setFamilyTeam(picked.id);
    }
  }

  Future<void> _pickReferee(
    BuildContext context,
    WidgetRef ref,
    List<Referee> referees,
    int? selectedId,
  ) async {
    final picked = await showModalBottomSheet<Referee>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (referees.isEmpty)
              const ListTile(title: Text('No referees yet')),
            for (final referee in referees)
              ListTile(
                title: Text(referee.displayName),
                trailing: selectedId == referee.id
                    ? const Icon(Icons.check)
                    : null,
                onTap: () => Navigator.pop(ctx, referee),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await ref.read(viewerProvider.notifier).setReferee(picked.id);
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.icon,
    required this.eyebrow,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String eyebrow;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            children: [
              Icon(
                icon,
                size: 20,
                color: scheme.onSurface.withValues(alpha: 0.65),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Eyebrow(eyebrow),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: scheme.onSurface.withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.icon,
    required this.title,
    required this.caption,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String caption;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected ? color.withValues(alpha: 0.10) : Colors.transparent,
      borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
      child: InkWell(
        borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
        onTap: onTap,
        child: AnimatedContainer(
          duration: TourneezTokens.durationFast,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
            border: Border.all(
              color: selected
                  ? color.withValues(alpha: 0.45)
                  : scheme.outline.withValues(alpha: 0.6),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                icon,
                size: 20,
                color: selected
                    ? color
                    : scheme.onSurface.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: selected ? color : scheme.onSurface,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurface.withValues(alpha: 0.55),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Toggles a manager uses to decide what coach/parent screens include.
class FamilyViewSettingsCard extends StatelessWidget {
  const FamilyViewSettingsCard({
    super.key,
    required this.settings,
    required this.onChanged,
    this.embedded = false,
  });

  final FamilyViewSettings settings;
  final ValueChanged<FamilyViewSettings> onChanged;

  /// Drop the card chrome when the caller already provides a surface.
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!embedded)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'What families see',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        SwitchListTile(
          title: const Text('Schedule'),
          value: settings.showSchedule,
          onChanged: (v) => onChanged(settings.copyWith(showSchedule: v)),
        ),
        SwitchListTile(
          title: const Text('Scores and bracket'),
          value: settings.showScores,
          onChanged: (v) => onChanged(settings.copyWith(showScores: v)),
        ),
        SwitchListTile(
          title: const Text('Standings'),
          value: settings.showStandings,
          onChanged: (v) => onChanged(settings.copyWith(showStandings: v)),
        ),
        SwitchListTile(
          title: const Text('Venues and field map'),
          value: settings.showVenues,
          onChanged: (v) => onChanged(settings.copyWith(showVenues: v)),
        ),
        SwitchListTile(
          title: const Text('Power ratings'),
          value: settings.showPower,
          onChanged: (v) => onChanged(settings.copyWith(showPower: v)),
        ),
      ],
    );

    if (embedded) return content;
    return TourneezCard(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
      child: content,
    );
  }
}
