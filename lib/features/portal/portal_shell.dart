import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/data/backup.dart';
import 'package:tourneez/data/portal_client.dart';
import 'package:tourneez/data/portal_snapshot.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/features/home/coach_home_screen.dart';
import 'package:tourneez/features/home/parent_home_screen.dart';
import 'package:tourneez/features/home/referee_home_screen.dart';
import 'package:tourneez/portal_unlock.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/theme_provider.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

bool portalSessionReady(ViewerSettings viewer) {
  if ((viewer.isParent || viewer.isCoach) && viewer.familyTeamId != null) {
    return true;
  }
  return viewer.isReferee && viewer.refereeId != null;
}

class PortalShell extends ConsumerStatefulWidget {
  const PortalShell({super.key});

  @override
  ConsumerState<PortalShell> createState() => _PortalShellState();
}

class _PortalShellState extends ConsumerState<PortalShell>
    with WidgetsBindingObserver {
  String? _error;
  bool _busy = false;
  bool _refreshing = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _refreshSaved());
    _poll = Timer.periodic(const Duration(minutes: 2), (_) => _refreshSaved());
  }

  @override
  void dispose() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refreshSaved();
  }

  bool _ready() => portalSessionReady(ref.read(viewerProvider));

  Future<void> _refreshSaved() async {
    final code = ref.read(sharedPreferencesProvider).getString(portalCodeKey);
    if (code == null || !_ready() || _refreshing || _busy) return;
    _refreshing = true;
    try {
      final unlocked = await unlockPortalCode(
        ref.read(repositoryProvider),
        code,
      );
      if (!mounted) return;
      final viewer = ref.read(viewerProvider);
      if (unlocked.isTeam) {
        if (viewer.role != unlocked.role ||
            viewer.familyTeamId != unlocked.team!.id) {
          await ref.read(viewerProvider.notifier).setRole(unlocked.role);
          await ref
              .read(viewerProvider.notifier)
              .setFamilyTeam(unlocked.team!.id);
          await ref.read(viewerProvider.notifier).setReferee(null);
        }
      } else if (unlocked.referee != null &&
          (viewer.role != AppRole.referee ||
              viewer.refereeId != unlocked.referee!.id)) {
        await ref.read(viewerProvider.notifier).setRole(AppRole.referee);
        await ref
            .read(viewerProvider.notifier)
            .setReferee(unlocked.referee!.id);
        await ref.read(viewerProvider.notifier).setFamilyTeam(null);
      }
    } on PortalCodeException catch (error) {
      if (!mounted) return;
      if (!error.isNetwork) {
        portalUnlocked.value = false;
        await ref.read(sharedPreferencesProvider).remove(portalCodeKey);
        await ref.read(viewerProvider.notifier).setRole(AppRole.manager);
        await ref.read(viewerProvider.notifier).setFamilyTeam(null);
        await ref.read(viewerProvider.notifier).setReferee(null);
        setState(() => _error = error.message);
      }
    } on PortalSnapshotException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      _refreshing = false;
    }
  }

  Future<void> _submit(String raw) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final unlocked = await unlockPortalCode(
        ref.read(repositoryProvider),
        raw,
      );
      await ref
          .read(sharedPreferencesProvider)
          .setString(portalCodeKey, unlocked.code);
      if (!mounted) return;
      if (unlocked.isTeam) {
        await _enterFamily(unlocked);
        return;
      }
      await _enterReferee(unlocked.referee!.id);
    } on PortalCodeException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } on PortalSnapshotException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } on BackupException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Something went wrong opening that code.';
      });
    }
  }

  Future<void> _enterFamily(PortalUnlock unlocked) async {
    final team = unlocked.team;
    if (team == null) return;
    await ref.read(viewerProvider.notifier).setRole(unlocked.role);
    await ref.read(viewerProvider.notifier).setFamilyTeam(team.id);
    await ref.read(viewerProvider.notifier).setReferee(null);
    portalUnlocked.value = true;
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _enterReferee(int refereeId) async {
    await ref.read(viewerProvider.notifier).setRole(AppRole.referee);
    await ref.read(viewerProvider.notifier).setReferee(refereeId);
    await ref.read(viewerProvider.notifier).setFamilyTeam(null);
    portalUnlocked.value = true;
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final viewer = ref.watch(viewerProvider);
    final ready = portalSessionReady(viewer);
    if (ready) {
      if (viewer.isReferee) return const RefereeHomeScreen();
      if (viewer.isCoach) return const CoachHomeScreen();
      return const ParentHomeScreen();
    }
    return _Gate(busy: _busy, error: _error, onSubmit: _busy ? null : _submit);
  }
}

class _Gate extends StatefulWidget {
  const _Gate({
    required this.busy,
    required this.error,
    required this.onSubmit,
  });

  final bool busy;
  final String? error;
  final Future<void> Function(String code)? onSubmit;

  @override
  State<_Gate> createState() => _GateState();
}

class _GateState extends State<_Gate> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BrandWordmark(),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _code,
                    enabled: !widget.busy,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z ]')),
                      LengthLimitingTextInputFormatter(14),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Code',
                      hintText: 'Letters only',
                    ),
                    onSubmitted: widget.onSubmit == null
                        ? null
                        : (value) => widget.onSubmit!(value),
                  ),
                  if (widget.error != null) ...[
                    const SizedBox(height: 12),
                    Text(widget.error!, style: TextStyle(color: scheme.error)),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: widget.onSubmit == null
                        ? null
                        : () => widget.onSubmit!(_code.text),
                    child: widget.busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Continue'),
                  ),
                  if (kIsWeb) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => launchUrl(
                          Uri.parse(AppKind.androidDownloadUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                        icon: const Icon(Icons.android, size: 18),
                        label: const Text('Download the Android app'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
