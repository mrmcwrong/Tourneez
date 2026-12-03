import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/domain/models.dart';
import 'package:tourneez/providers/viewer_provider.dart';

/// League or coach notices. Closing one hides it on this view only.
class NoticeStack extends ConsumerStatefulWidget {
  const NoticeStack({super.key, required this.label, required this.notes});

  final String label;
  final List<AppNotification> notes;

  @override
  ConsumerState<NoticeStack> createState() => _NoticeStackState();
}

class _NoticeStackState extends ConsumerState<NoticeStack> {
  var _open = false;

  @override
  Widget build(BuildContext context) {
    final notes = [...widget.notes]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final shown = _open ? notes : notes.take(1).toList();
    final hidden = notes.length - shown.length;
    final league = widget.label == 'League';
    final header = league ? const Color(0xFF143D32) : const Color(0xFF7A3E12);
    final paper = league ? const Color(0xFFF4F8F5) : const Color(0xFFFFF7EE);
    const ink = Color(0xFF1C1917);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: paper,
        elevation: 3,
        shadowColor: header.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: header,
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      league ? 'LEAGUE' : 'COACH',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.1,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Text(
                    '${notes.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            for (final note in shown)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 4, 4),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: notes.length > 1
                            ? () => setState(() => _open = !_open)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              note.title,
                              style: const TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(note.body, style: const TextStyle(color: ink)),
                            if (hidden > 0 && note == shown.first)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  'Tap to see $hidden more',
                                  style: TextStyle(
                                    color: header,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss',
                      onPressed: () => ref
                          .read(dismissedNoticesProvider.notifier)
                          .dismiss(note.id),
                      icon: Icon(Icons.close, color: header),
                    ),
                  ],
                ),
              ),
            if (hidden > 0)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _open = true),
                  child: Text('Show $hidden more'),
                ),
              ),
            if (_open && notes.length > 1)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => setState(() => _open = false),
                  child: const Text('Show latest only'),
                ),
              ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}
