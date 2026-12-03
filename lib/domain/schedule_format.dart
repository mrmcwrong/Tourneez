import 'package:intl/intl.dart';
import 'package:tourneez/domain/models.dart';

/// Default planned match length when [Match.durationMinutes] is unset.
const defaultMatchDurationMinutes = 90;

/// Human-readable kickoff, e.g. `Sat, Sep 20 · 9:00 AM`.
String formatMatchKickoff(DateTime when) {
  final local = when.toLocal();
  try {
    return DateFormat('EEE, MMM d · h:mm a').format(local);
  } catch (_) {
    final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final suffix = local.hour < 12 ? 'AM' : 'PM';
    return '${local.month}/${local.day} · $hour:$minute $suffix';
  }
}

/// Compact day header for schedule lists, e.g. `Saturday, Sep 20`.
String formatScheduleDay(DateTime day) {
  final local = day.toLocal();
  try {
    return DateFormat('EEEE, MMM d').format(local);
  } catch (_) {
    return '${local.month}/${local.day}/${local.year}';
  }
}

DateTime matchEndTime(Match match) {
  final start = match.scheduledAt!;
  final minutes = match.durationMinutes ?? defaultMatchDurationMinutes;
  return start.add(Duration(minutes: minutes));
}

/// Builds a standard `.ics` calendar for [matches] that have a kickoff.
String buildTournamentIcs({
  required Tournament tournament,
  required List<Match> matches,
  required Map<int, TournamentTeam> teamsById,
}) {
  final stamped = DateTime.now().toUtc();
  final buffer = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//Tourneez//EN')
    ..writeln('CALSCALE:GREGORIAN')
    ..writeln('METHOD:PUBLISH')
    ..writeln('X-WR-CALNAME:${_escapeIcsText(tournament.name)}');

  final scheduled =
      matches
          .where((m) => m.scheduledAt != null && m.status != MatchStatus.bye)
          .toList()
        ..sort((a, b) => a.scheduledAt!.compareTo(b.scheduledAt!));

  for (final match in scheduled) {
    final home = match.homeTeamId == null
        ? 'TBD'
        : (teamsById[match.homeTeamId!]?.displayName ?? 'Team');
    final away = match.awayTeamId == null
        ? 'TBD'
        : (teamsById[match.awayTeamId!]?.displayName ?? 'Team');
    final start = match.scheduledAt!.toUtc();
    final end = matchEndTime(match).toUtc();
    final uid = 'tourneez-match-${match.id}@tourneez.local';
    final summary = '$home vs $away';
    final description = [
      tournament.name,
      'Round ${match.round}',
      if (match.location != null && match.location!.trim().isNotEmpty)
        match.location!.trim(),
    ].join('\\n');

    buffer
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:$uid')
      ..writeln('DTSTAMP:${_formatIcsUtc(stamped)}')
      ..writeln('DTSTART:${_formatIcsUtc(start)}')
      ..writeln('DTEND:${_formatIcsUtc(end)}')
      ..writeln('SUMMARY:${_escapeIcsText(summary)}')
      ..writeln('DESCRIPTION:${_escapeIcsText(description)}');
    if (match.location != null && match.location!.trim().isNotEmpty) {
      buffer.writeln('LOCATION:${_escapeIcsText(match.location!.trim())}');
    }
    buffer.writeln('END:VEVENT');
  }

  buffer.writeln('END:VCALENDAR');
  return buffer.toString();
}

/// ICS for an arbitrary set of dated events (team or referee calendars).
String buildEventsIcs({
  required String calendarName,
  required List<CalendarEventDraft> events,
}) {
  final stamped = DateTime.now().toUtc();
  final buffer = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//Tourneez//EN')
    ..writeln('CALSCALE:GREGORIAN')
    ..writeln('METHOD:PUBLISH')
    ..writeln('X-WR-CALNAME:${_escapeIcsText(calendarName)}');
  for (final event in events) {
    buffer
      ..writeln('BEGIN:VEVENT')
      ..writeln('UID:${event.uid}')
      ..writeln('DTSTAMP:${_formatIcsUtc(stamped)}')
      ..writeln('DTSTART:${_formatIcsUtc(event.start.toUtc())}')
      ..writeln('DTEND:${_formatIcsUtc(event.end.toUtc())}')
      ..writeln('SUMMARY:${_escapeIcsText(event.summary)}');
    if (event.description != null && event.description!.trim().isNotEmpty) {
      buffer.writeln(
        'DESCRIPTION:${_escapeIcsText(event.description!.trim())}',
      );
    }
    if (event.location != null && event.location!.trim().isNotEmpty) {
      buffer.writeln('LOCATION:${_escapeIcsText(event.location!.trim())}');
    }
    buffer.writeln('END:VEVENT');
  }
  buffer.writeln('END:VCALENDAR');
  return buffer.toString();
}

class CalendarEventDraft {
  const CalendarEventDraft({
    required this.uid,
    required this.summary,
    required this.start,
    required this.end,
    this.location,
    this.description,
  });

  final String uid;
  final String summary;
  final DateTime start;
  final DateTime end;
  final String? location;
  final String? description;
}

/// Opens Google Calendar's "add event" form. No account link is required.
String googleCalendarTemplateUrl({
  required String title,
  required DateTime start,
  required DateTime end,
  String? details,
  String? location,
}) {
  String stamp(DateTime value) {
    final utc = value.toUtc();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${utc.year}${two(utc.month)}${two(utc.day)}'
        'T${two(utc.hour)}${two(utc.minute)}${two(utc.second)}Z';
  }

  return Uri.https('calendar.google.com', '/calendar/render', {
    'action': 'TEMPLATE',
    'text': title,
    'dates': '${stamp(start)}/${stamp(end)}',
    if (details != null && details.trim().isNotEmpty) 'details': details,
    if (location != null && location.trim().isNotEmpty) 'location': location,
  }).toString();
}

CalendarEventDraft? calendarEventForMatch({
  required Match match,
  required String summary,
  String? description,
  String? calendarName,
}) {
  final start = match.scheduledAt;
  if (start == null || match.status == MatchStatus.bye) return null;
  return CalendarEventDraft(
    uid: 'tourneez-match-${match.id}@tourneez.local',
    summary: summary,
    start: start,
    end: matchEndTime(match),
    location: match.location,
    description: description ?? calendarName,
  );
}

String _formatIcsUtc(DateTime value) {
  final utc = value.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${utc.year}'
      '${two(utc.month)}'
      '${two(utc.day)}'
      'T'
      '${two(utc.hour)}'
      '${two(utc.minute)}'
      '${two(utc.second)}'
      'Z';
}

String _escapeIcsText(String value) {
  return value
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\n', '\\n')
      .replaceAll('\r', '');
}
