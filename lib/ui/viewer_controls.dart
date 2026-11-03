import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/domain/models.dart';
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
    final team = teams.where((t) => t.id == viewer.familyTeamId).firstOrNull;
    final scheme = Theme.of(context).colorScheme;
    final label = team == null
        ? 'Viewing as coach / parent · all teams'
        : 'Viewing as coach / parent · ${team.name}';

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
    final viewer = ref.watch(viewerProvider);
    final teams = ref.watch(teamsProvider).asData?.value ?? const <Team>[];
    final selected = teams
        .where((t) => t.id == viewer.familyTeamId)
        .firstOrNull;
    final scheme = Theme.of(context).colorScheme;

    return TourneezCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('View as'),
          const SizedBox(height: 6),
          Text(
            'Preview the coach and parent screens on this device. '
            'Leagues stay in one database.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurface.withValues(alpha: 0.62),
            ),
          ),
          const SizedBox(height: 14),
          // Two tiles instead of a segmented button: the labels never have to
          // compete for width, and each option can explain itself.
          Row(
            children: [
              Expanded(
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
              const SizedBox(width: 10),
              Expanded(
                child: _RoleTile(
                  icon: Icons.family_restroom_outlined,
                  title: 'Coach / parent',
                  caption: 'Read only',
                  selected: viewer.isFamily,
                  color: scheme.secondary,
                  onTap: () =>
                      ref.read(viewerProvider.notifier).setRole(AppRole.family),
                ),
              ),
            ],
          ),
          if (viewer.isFamily) ...[
            const SizedBox(height: 12),
            Material(
              color: scheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
              child: InkWell(
                borderRadius: BorderRadius.circular(TourneezTokens.radiusMd),
                onTap: () =>
                    _pickTeam(context, ref, teams, viewer.familyTeamId),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.groups_outlined,
                        size: 20,
                        color: scheme.onSurface.withValues(alpha: 0.65),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Eyebrow('Looking as'),
                            const SizedBox(height: 2),
                            Text(
                              selected?.name ?? 'All teams',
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
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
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
              const SizedBox(height: 10),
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
    final scheme = Theme.of(context).colorScheme;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!embedded) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              'What families see',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Text(
              'Coach and parent view stays read-only. These toggles hide sections.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.62),
              ),
            ),
          ),
        ],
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
          subtitle: const Text('Off by default'),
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
