import 'package:flutter/material.dart';
import 'package:tourneez/features/home/parent_home_screen.dart';

/// Coach home is the parent schedule plus team notifications.
class CoachHomeScreen extends StatelessWidget {
  const CoachHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ParentHomeScreen(allowCompose: true);
  }
}
