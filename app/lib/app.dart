import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'domain/models/app_settings.dart';
import 'presentation/pages/stage_page.dart';
import 'presentation/providers/app_providers.dart';
import 'presentation/theme/nook_theme.dart';

class OmniNookApp extends ConsumerWidget {
  const OmniNookApp({super.key});

  ThemeMode _toFlutterThemeMode(AppThemeMode mode) {
    return switch (mode) {
      AppThemeMode.system => ThemeMode.system,
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appThemeMode = ref.watch(
      settingsControllerProvider.select((AppSettings s) => s.themeMode),
    );
    return MaterialApp(
      title: 'Omni-Nook',
      debugShowCheckedModeBanner: false,
      theme: NookTheme.buildLightTheme(),
      darkTheme: NookTheme.buildDarkTheme(),
      themeMode: _toFlutterThemeMode(appThemeMode),
      home: const StagePage(),
    );
  }
}
