import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/data/family_site.dart';
import 'package:tourneez/data/portal_client.dart';
import 'package:tourneez/domain/access_codes.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/portal_unlock.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/theme_provider.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/theme.dart';
import 'package:tourneez/ui/widgets.dart';

class AccessCodeCard extends StatelessWidget {
  const AccessCodeCard({
    super.key,
    required this.title,
    this.help = '',
    required this.code,
    required this.length,
    required this.onSubmit,
    required this.onRegenerate,
  });

  final String title;
  final String help;
  final String code;
  final int length;
  final Future<void> Function(String code) onSubmit;
  final Future<String> Function() onRegenerate;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TourneezCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(title),
          const SizedBox(height: 6),
          SelectableText(
            code.isEmpty ? '—' : code,
            style: TourneezText.stat.copyWith(
              fontSize: 22,
              letterSpacing: 3,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          if (help.isNotEmpty)
            Text(
              help,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurface.withValues(alpha: 0.68),
              ),
            ),
          SelectableText(
            AppKind.familyWebUrl,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: code.isEmpty
                    ? null
                    : () async {
                        await Clipboard.setData(ClipboardData(text: code));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Code copied')),
                        );
                      },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copy'),
              ),
              TextButton.icon(
                onPressed: () => _edit(context),
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit'),
              ),
              TextButton.icon(
                onPressed: () async {
                  try {
                    await onRegenerate();
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('New code saved')),
                    );
                  } on AccessCodeException catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(error.message)));
                  }
                },
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('New code'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context) async {
    final controller = TextEditingController(text: code);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z]')),
            LengthLimitingTextInputFormatter(length),
          ],
          decoration: InputDecoration(
            labelText: '$length letters',
            helperText: 'Letters only, A through Z.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (next == null || !context.mounted) return;
    try {
      await onSubmit(next);
    } on AccessCodeException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }
}

class FamilySiteCard extends ConsumerWidget {
  const FamilySiteCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(familySiteProvider);
    final scheme = Theme.of(context).colorScheme;
    final when = status.updatedAt == null
        ? 'Not published yet'
        : 'Updated ${DateFormat.MMMd().add_jm().format(status.updatedAt!.toLocal())}';
    return TourneezCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Eyebrow('Family site'),
          const SizedBox(height: 8),
          SelectableText(
            AppKind.familyWebUrl,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            status.busy ? 'Publishing…' : (status.message ?? when),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: status.message == null
                  ? scheme.onSurface.withValues(alpha: 0.62)
                  : scheme.error,
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: status.busy
                  ? null
                  : () => ref
                        .read(familySiteProvider.notifier)
                        .publish(force: true),
              icon: const Icon(Icons.cloud_upload_outlined, size: 18),
              label: const Text('Update family site'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Account actions inside the family app.
class PortalAccountCard extends ConsumerWidget {
  const PortalAccountCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TourneezCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Eyebrow('This device'),
          const SizedBox(height: 8),
          FilledButton.tonalIcon(
            onPressed: () => _refresh(context, ref),
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _signOut(context, ref),
            icon: const Icon(Icons.logout),
            label: const Text('Use a different code'),
          ),
        ],
      ),
    );
  }

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final code = ref.read(sharedPreferencesProvider).getString(portalCodeKey);
    if (code == null) return;
    try {
      await unlockPortalCode(ref.read(repositoryProvider), code);
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Updated')));
    } on PortalCodeException catch (error) {
      if (!context.mounted) return;
      if (!error.isNetwork) {
        await _signOut(context, ref);
      }
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    portalUnlocked.value = false;
    await ref.read(sharedPreferencesProvider).remove(portalCodeKey);
    await ref.read(viewerProvider.notifier).setRole(AppRole.manager);
    await ref.read(viewerProvider.notifier).setFamilyTeam(null);
    await ref.read(viewerProvider.notifier).setReferee(null);
    if (!context.mounted) return;
    final navigator = Navigator.of(context, rootNavigator: true);
    if (navigator.canPop()) navigator.pop();
    if (context.mounted) context.go('/');
  }
}
