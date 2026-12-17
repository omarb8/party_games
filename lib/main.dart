import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  // Phase 2: load profile from SQLite, then override localPlayerProvider.
  runApp(const ProviderScope(child: PartyGamesApp()));
}

class PartyGamesApp extends StatelessWidget {
  const PartyGamesApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'ألعاب الجلسة',
        locale: const Locale('ar'),
        builder: (c, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
        home: const Scaffold(body: Center(child: Text('المرحلة 1: الشبكة'))),
      );
}
