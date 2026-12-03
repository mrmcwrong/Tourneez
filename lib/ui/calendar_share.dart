import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:tourneez/ui/widgets.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> shareIcsFile(
  BuildContext context, {
  required String ics,
  required String fileName,
  required String subject,
}) async {
  try {
    final bytes = Uint8List.fromList(utf8.encode(ics));
    final useShare =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (useShare) {
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(bytes, mimeType: 'text/calendar', name: fileName),
          ],
          subject: subject,
        ),
      );
    } else {
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Export calendar',
        fileName: fileName,
        bytes: bytes,
        type: FileType.custom,
        allowedExtensions: const ['ics'],
        mimeType: 'text/calendar',
      );
      if (saved == null) return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Calendar exported')));
  } catch (e) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(friendlyErrorMessage(e))));
  }
}

Future<void> openGoogleCalendar(String url) async {
  final uri = Uri.parse(url);
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
