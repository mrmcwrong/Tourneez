import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tourneez/portal_router.dart';
import 'package:tourneez/providers/theme_provider.dart';
import 'package:tourneez/ui/theme.dart';
import 'package:tourneez/ui/widgets.dart';

class PortalApp extends ConsumerWidget {
  const PortalApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return MaterialApp.router(
      title: 'Tourneez Family',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: tourneezMessengerKey,
      theme: TourneezTheme.light(),
      darkTheme: TourneezTheme.dark(),
      themeMode: themeMode,
      scrollBehavior: const _PortalScrollBehavior(),
      routerConfig: portalRouter,
    );
  }
}

class _PortalScrollBehavior extends MaterialScrollBehavior {
  const _PortalScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
  };

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
}
