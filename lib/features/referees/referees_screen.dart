import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tourneez/domain/access_codes.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/viewer_provider.dart';
import 'package:tourneez/ui/access_code_card.dart';
import 'package:tourneez/ui/widgets.dart';

class RefereesScreen extends ConsumerWidget {
  const RefereesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(viewerProvider).isManager;
    final refereesAsync = ref.watch(refereesProvider);
    if (!manager) {
      return const Scaffold(
        body: EmptyState(
          icon: Icons.lock_outline,
          title: 'Managers only',
          message: 'Switch to the manager view to edit the referee pool.',
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Referees'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editReferee(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add referee'),
      ),
      body: refereesAsync.when(
        loading: () => const AppLoader(),
        error: (e, _) => EmptyState(
          icon: Icons.error_outline,
          title: 'Could not load referees',
          message: friendlyErrorMessage(e),
        ),
        data: (referees) {
          if (referees.isEmpty) {
            return const EmptyState(
              icon: Icons.sports,
              title: 'No referees yet',
              message:
                  'Add officials here, then link them to a league so scheduling can assign them.',
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            itemCount: referees.length,
            itemBuilder: (context, index) {
              final referee = referees[index];
              return TourneezCard(
                margin: const EdgeInsets.only(bottom: 10),
                onTap: () => _editReferee(context, ref, referee: referee),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            referee.displayName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(
                            [
                              if (!referee.active) 'Inactive',
                              if (referee.phone != null) referee.phone!,
                              if (referee.email != null) referee.email!,
                            ].join(' · '),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

Future<void> _editReferee(
  BuildContext context,
  WidgetRef ref, {
  Referee? referee,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _RefereeEditor(referee: referee),
  );
}

class _RefereeEditor extends ConsumerStatefulWidget {
  const _RefereeEditor({this.referee});

  final Referee? referee;

  @override
  ConsumerState<_RefereeEditor> createState() => _RefereeEditorState();
}

class _RefereeEditorState extends ConsumerState<_RefereeEditor> {
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _email;
  late final TextEditingController _notes;
  late bool _active;
  late String _accessCode;
  var _saving = false;

  /// Weekly windows the official is willing to work. Empty means any time.
  final List<({int weekday, int start, int end})> _windows = [];

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    final referee = widget.referee;
    _name = TextEditingController(text: referee?.displayName ?? '');
    _phone = TextEditingController(text: referee?.phone ?? '');
    _email = TextEditingController(text: referee?.email ?? '');
    _notes = TextEditingController(text: referee?.notes ?? '');
    _active = referee?.active ?? true;
    _accessCode = referee?.accessCode ?? '';
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    setState(() => _saving = true);
    final repo = ref.read(repositoryProvider);
    final int id;
    if (widget.referee == null) {
      id = await repo.createReferee(
        displayName: name,
        phone: _phone.text,
        email: _email.text,
        notes: _notes.text,
      );
    } else {
      id = widget.referee!.id;
      await repo.updateReferee(
        id: id,
        displayName: name,
        phone: _phone.text,
        email: _email.text,
        notes: _notes.text,
        active: _active,
      );
    }
    if (widget.referee == null || _windowsTouched) {
      await repo.replaceRefereeAvailability(
        refereeId: id,
        windows: [
          for (final window in _windows)
            (
              weekday: window.weekday,
              date: null,
              start: window.start,
              end: window.end,
            ),
        ],
      );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final existing = widget.referee;
    final stored = existing == null
        ? const <RefereeAvailability>[]
        : ref.watch(refereeAvailabilityProvider(existing.id)).asData?.value ??
              const <RefereeAvailability>[];
    final shown =
        _windows.isEmpty && stored.isNotEmpty && _windowsTouched == false
        ? [
            for (final window in stored)
              if (window.weekday != null)
                (
                  weekday: window.weekday!,
                  start: window.startMinutes,
                  end: window.endMinutes,
                ),
          ]
        : _windows;
    final bottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              existing == null ? 'New referee' : 'Edit referee',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Name'),
              textCapitalization: TextCapitalization.words,
            ),
            if (existing != null) ...[
              const SizedBox(height: 12),
              AccessCodeCard(
                title: 'Referee code',
                help: 'Only this official uses it. It opens their own games.',
                code: _accessCode,
                length: refereeCodeLength,
                onSubmit: (next) async {
                  await ref
                      .read(repositoryProvider)
                      .setRefereeAccessCode(id: existing.id, code: next);
                  final saved = await ref
                      .read(repositoryProvider)
                      .getReferee(existing.id);
                  if (mounted) {
                    setState(
                      () => _accessCode = saved?.accessCode ?? _accessCode,
                    );
                  }
                },
                onRegenerate: () async {
                  final code = await ref
                      .read(repositoryProvider)
                      .regenerateRefereeAccessCode(existing.id);
                  if (mounted) setState(() => _accessCode = code);
                  return code;
                },
              ),
              const SizedBox(height: 4),
            ],
            TextField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Phone'),
              keyboardType: TextInputType.phone,
            ),
            TextField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            TextField(
              controller: _notes,
              decoration: const InputDecoration(labelText: 'Notes'),
              minLines: 2,
              maxLines: 4,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              subtitle: const Text(
                'Inactive officials are skipped when scheduling',
              ),
              value: _active,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: 8),
            Text(
              'Available hours',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            Text(
              'Leave this empty and they can work any kickoff. Add a window, then set the day and the start and end times. Those become the only times.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            for (var i = 0; i < shown.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    DropdownButton<int>(
                      value: shown[i].weekday.clamp(0, 6),
                      menuMaxHeight: 320,
                      isDense: true,
                      items: [
                        for (var day = 0; day < _days.length; day++)
                          DropdownMenuItem(value: day, child: Text(_days[day])),
                      ],
                      onChanged: (day) {
                        if (day == null) return;
                        _updateWindow(shown, i, weekday: day);
                      },
                    ),
                    TextButton(
                      onPressed: () => _pickTime(shown, i, start: true),
                      child: Text(_fmt(shown[i].start)),
                    ),
                    const Text('–'),
                    TextButton(
                      onPressed: () => _pickTime(shown, i, start: false),
                      child: Text(_fmt(shown[i].end)),
                    ),
                    IconButton(
                      tooltip: 'Remove window',
                      icon: const Icon(Icons.close),
                      onPressed: () => _setWindows([
                        for (var j = 0; j < shown.length; j++)
                          if (j != i) shown[j],
                      ]),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _setWindows([
                  ...shown,
                  (weekday: 5, start: 8 * 60, end: 18 * 60),
                ]),
                icon: const Icon(Icons.add),
                label: const Text('Add window'),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save'),
            ),
            if (existing != null)
              TextButton(
                onPressed: () async {
                  await ref.read(repositoryProvider).deleteReferee(existing.id);
                  if (context.mounted) Navigator.pop(context);
                },
                child: const Text('Delete referee'),
              ),
          ],
        ),
      ),
    );
  }

  bool _windowsTouched = false;

  void _setWindows(List<({int weekday, int start, int end})> next) {
    setState(() {
      _windowsTouched = true;
      _windows
        ..clear()
        ..addAll(next);
    });
  }

  void _updateWindow(
    List<({int weekday, int start, int end})> shown,
    int index, {
    int? weekday,
    int? start,
    int? end,
  }) {
    final current = shown[index];
    var startM = (start ?? current.start).clamp(0, (24 * 60) - 1);
    var endM = (end ?? current.end).clamp(1, 24 * 60);
    if (endM <= startM) {
      if (end != null) {
        startM = (endM - 60).clamp(0, endM - 1);
      } else {
        endM = (startM + 60).clamp(startM + 1, 24 * 60);
      }
    }
    final next = [...shown];
    next[index] = (
      weekday: weekday ?? current.weekday,
      start: startM,
      end: endM,
    );
    _setWindows(next);
  }

  Future<void> _pickTime(
    List<({int weekday, int start, int end})> shown,
    int index, {
    required bool start,
  }) async {
    final minutes = start ? shown[index].start : shown[index].end;
    final picked = await showTimePicker(
      context: context,
      useRootNavigator: true,
      initialTime: TimeOfDay(
        hour: (minutes ~/ 60).clamp(0, 23),
        minute: minutes % 60,
      ),
    );
    if (picked == null || !mounted) return;
    final value = picked.hour * 60 + picked.minute;
    _updateWindow(
      shown,
      index,
      start: start ? value : null,
      end: start ? null : value,
    );
  }

  String _fmt(int minutes) {
    final hour = minutes ~/ 60;
    final minute = minutes % 60;
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final suffix = hour < 12 ? 'AM' : 'PM';
    return '$h:${minute.toString().padLeft(2, '0')} $suffix';
  }
}
