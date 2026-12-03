import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tourneez/app_kind.dart';
import 'package:tourneez/data/database.dart';
import 'package:tourneez/data/portal_client.dart';
import 'package:tourneez/portal_app.dart';
import 'package:tourneez/portal_unlock.dart';
import 'package:tourneez/providers/providers.dart';
import 'package:tourneez/providers/theme_provider.dart';
import 'package:tourneez/providers/viewer_provider.dart';

Future<void> main() async {
  AppKind.portal = true;
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('en_US');
  final prefs = await SharedPreferences.getInstance();
  final role = prefs.getString(viewerRoleKey);
  final teamId = prefs.getInt(viewerFamilyTeamKey);
  final refereeId = prefs.getInt(viewerRefereeKey);
  final code = prefs.getString(portalCodeKey);
  portalUnlocked.value =
      code != null &&
      (((role == 'parent' || role == 'coach') && teamId != null) ||
          (role == 'referee' && refereeId != null));
  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        databaseProvider.overrideWith((ref) {
          final db = AppDatabase.portal();
          ref.onDispose(db.close);
          return db;
        }),
      ],
      child: const PortalApp(),
    ),
  );
}
