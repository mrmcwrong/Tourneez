import 'dart:convert';
import 'dart:io';

const _repo = 'mrmcwrong/Tourneez';
const _branch = 'gh-pages';

/// Uploads [snapshotJson] to the public family site with the signed-in GitHub CLI.
/// Returns an error message, or null when the site was updated.
Future<String?> uploadFamilySnapshot(String snapshotJson) async {
  try {
    final parent = await _sha('repos/$_repo/git/ref/heads/$_branch', [
      'object',
      'sha',
    ]);
    if (parent == null) return 'The family site is not published yet.';
    final baseTree = await _sha('repos/$_repo/git/commits/$parent', [
      'tree',
      'sha',
    ]);
    if (baseTree == null) return 'The family site could not be updated.';

    final blob = await _post('repos/$_repo/git/blobs', {
      'content': base64Encode(utf8.encode(snapshotJson)),
      'encoding': 'base64',
    });
    final blobSha = blob?['sha'] as String?;
    if (blobSha == null) return 'The family site could not be updated.';

    final tree = await _post('repos/$_repo/git/trees', {
      'base_tree': baseTree,
      'tree': [
        {
          'path': 'snapshot.json',
          'mode': '100644',
          'type': 'blob',
          'sha': blobSha,
        },
      ],
    });
    final treeSha = tree?['sha'] as String?;
    if (treeSha == null) return 'The family site could not be updated.';

    final commit = await _post('repos/$_repo/git/commits', {
      'message': 'Publish family and referee snapshot',
      'tree': treeSha,
      'parents': [parent],
    });
    final commitSha = commit?['sha'] as String?;
    if (commitSha == null) return 'The family site could not be updated.';

    final updated = await _post('repos/$_repo/git/refs/heads/$_branch', {
      'sha': commitSha,
    }, method: 'PATCH');
    if (updated == null) return 'The family site could not be updated.';
    return null;
  } on ProcessException {
    return 'Install the GitHub CLI on this computer to update the family site.';
  } catch (_) {
    return 'The family site could not be updated.';
  }
}

Future<String?> _sha(String path, List<String> keys) async {
  final json = await _get(path);
  Object? cursor = json;
  for (final key in keys) {
    if (cursor is! Map) return null;
    cursor = cursor[key];
  }
  final value = cursor?.toString();
  if (value == null || value.isEmpty || value == 'null') return null;
  return value;
}

Future<Map<String, dynamic>?> _get(String path) async {
  final result = await Process.run('gh', ['api', path]);
  if (result.exitCode != 0) return null;
  final decoded = jsonDecode('${result.stdout}');
  return decoded is Map<String, dynamic> ? decoded : null;
}

Future<Map<String, dynamic>?> _post(
  String path,
  Object body, {
  String method = 'POST',
}) async {
  final file = File(
    '${Directory.systemTemp.path}${Platform.pathSeparator}'
    'tourneez-family-${DateTime.now().microsecondsSinceEpoch}.json',
  );
  await file.writeAsString(jsonEncode(body));
  try {
    final result = await Process.run('gh', [
      'api',
      '--method',
      method,
      path,
      '--input',
      file.path,
    ]);
    if (result.exitCode != 0) return null;
    final decoded = jsonDecode('${result.stdout}');
    return decoded is Map<String, dynamic> ? decoded : null;
  } finally {
    if (file.existsSync()) file.deleteSync();
  }
}
