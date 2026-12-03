import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/data/portal_publish_stub.dart'
    if (dart.library.io) 'package:tourneez/data/portal_publish_io.dart';
import 'package:tourneez/data/portal_snapshot.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/theme_provider.dart';

const familySnapshotHashKey = 'family_snapshot_hash';

class FamilySiteStatus {
  const FamilySiteStatus({this.message, this.updatedAt, this.busy = false});

  final String? message;
  final DateTime? updatedAt;
  final bool busy;

  bool get isCurrent => message == null && updatedAt != null;
}

class FamilySiteController extends Notifier<FamilySiteStatus> {
  Timer? _timer;
  bool _busy = false;

  @override
  FamilySiteStatus build() {
    if (!AppKind.portal && !kIsWeb) {
      _timer = Timer.periodic(const Duration(seconds: 45), (_) {
        publish();
      });
      ref.onDispose(() => _timer?.cancel());
      Future<void>.microtask(publish);
    }
    return const FamilySiteStatus();
  }

  Future<void> publish({bool force = false}) async {
    if (AppKind.portal || kIsWeb || _busy) return;
    _busy = true;
    state = FamilySiteStatus(
      message: state.message,
      updatedAt: state.updatedAt,
      busy: true,
    );
    try {
      final backup = await ref.read(repositoryProvider).exportBackupJson();
      final tables = (jsonDecode(backup) as Map)['tables'];
      final digest = await Sha256().hash(utf8.encode(jsonEncode(tables)));
      final hash = digest.bytes
          .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
          .join();
      final prefs = ref.read(sharedPreferencesProvider);
      if (!force && prefs.getString(familySnapshotHashKey) == hash) {
        state = FamilySiteStatus(updatedAt: state.updatedAt ?? DateTime.now());
        return;
      }
      final snapshot = await buildPortalSnapshotJson(backup);
      final error = await uploadFamilySnapshot(snapshot);
      if (error != null) {
        state = FamilySiteStatus(message: error, updatedAt: state.updatedAt);
        return;
      }
      await prefs.setString(familySnapshotHashKey, hash);
      state = FamilySiteStatus(updatedAt: DateTime.now());
    } catch (_) {
      state = const FamilySiteStatus(
        message: 'The family site could not be updated.',
      );
    } finally {
      _busy = false;
      if (state.busy) {
        state = FamilySiteStatus(
          message: state.message,
          updatedAt: state.updatedAt,
        );
      }
    }
  }
}

final familySiteProvider =
    NotifierProvider<FamilySiteController, FamilySiteStatus>(
      FamilySiteController.new,
    );
