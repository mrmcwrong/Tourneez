import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/providers/providers.dart';

Future<void> showComposeNotificationSheet(
  BuildContext context,
  WidgetRef ref, {
  required NotificationScope scope,
  int? leagueId,
  int? teamId,
  required String audienceLabel,
  required String createdByRole,
}) async {
  final titleCtrl = TextEditingController();
  final bodyCtrl = TextEditingController();
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      var saving = false;
      return StatefulBuilder(
        builder: (ctx, setLocal) {
          final bottom = MediaQuery.viewInsetsOf(ctx).bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16 + bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Notify $audienceLabel',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  scope == NotificationScope.league
                      ? 'Everyone in this league will see this note.'
                      : 'The coach and parents of this team will see this note.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: bodyCtrl,
                  decoration: const InputDecoration(labelText: 'Message'),
                  minLines: 3,
                  maxLines: 6,
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          final body = bodyCtrl.text.trim();
                          if (title.isEmpty || body.isEmpty) return;
                          setLocal(() => saving = true);
                          await ref
                              .read(repositoryProvider)
                              .createNotification(
                                scope: scope,
                                leagueId: leagueId,
                                teamId: teamId,
                                title: title,
                                body: body,
                                createdByRole: createdByRole,
                              );
                          if (ctx.mounted) Navigator.pop(ctx, true);
                        },
                  child: const Text('Send'),
                ),
              ],
            ),
          );
        },
      );
    },
  );
  titleCtrl.dispose();
  bodyCtrl.dispose();
  if (sent == true && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Notification sent')));
  }
}
