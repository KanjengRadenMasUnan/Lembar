import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/theme/app_theme.dart';
import 'features/library/screens/library_screen.dart';
import 'features/settings/providers/theme_provider.dart';
import 'services/database_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final results = await Future.wait([
    DatabaseService.initialize(),
    SharedPreferences.getInstance(),
  ]);
  final prefs = results[1] as SharedPreferences;

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const LembarApp(),
    ),
  );
}

class LembarApp extends ConsumerWidget {
  const LembarApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final readingTheme = ref.watch(themeProvider);

    return MaterialApp(
      title: 'Lembar',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromReadingTheme(readingTheme),
      home: const LibraryScreen(),
    );
  }
}
