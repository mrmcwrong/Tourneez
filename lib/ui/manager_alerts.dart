import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tourneez/providers/providers.dart';

/// Badge in the manager app bar. Hidden when nothing needs attention.
class ManagerAlertsButton extends ConsumerWidget {
  const ManagerAlertsButton({super.key, this.tournamentId, this.leagueId});

  final int? tournamentId;
  final int? leagueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alerts = _visible(ref);
    if (alerts.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: '${alerts.length} alert${alerts.length == 1 ? '' : 's'}',
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => _AlertsSheet(
          alerts: alerts,
          onOpen: (alert) {
            Navigator.pop(ctx);
            context.push('/tournament/${alert.tournamentId}');
          },
        ),
      ),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(Icons.notification_important_outlined),
          Positioned(
            right: -8,
            top: -6,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: scheme.error,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '${alerts.length}',
                style: TextStyle(
                  color: scheme.onError,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  height: 1.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<ManagerAlert> _visible(WidgetRef ref) {
    final alerts = ref.watch(managerAlertsProvider);
    if (tournamentId != null) {
      return alerts.where((a) => a.tournamentId == tournamentId).toList();
    }
    if (leagueId != null) {
      final tournaments =
          ref.watch(tournamentsProvider).asData?.value ?? const [];
      final ids = {
        for (final tournament in tournaments)
          if (tournament.leagueId == leagueId) tournament.id,
      };
      return alerts.where((a) => ids.contains(a.tournamentId)).toList();
    }
    return alerts;
  }
}

class _AlertsSheet extends StatelessWidget {
  const _AlertsSheet({required this.alerts, required this.onOpen});

  final List<ManagerAlert> alerts;
  final ValueChanged<ManagerAlert> onOpen;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.6;
    return SafeArea(
      child: SizedBox(
        height: height,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Alerts',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            for (final alert in alerts)
              ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: Text(alert.title),
                subtitle: Text(alert.detail),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => onOpen(alert),
              ),
          ],
        ),
      ),
    );
  }
}
