import 'package:material_ui/material_ui.dart';

import 'presentation/pages/stage_page.dart';
import 'presentation/theme/nook_theme.dart';

class OmniNookApp extends StatelessWidget {
  const OmniNookApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Omni-Nook',
      debugShowCheckedModeBanner: false,
      theme: NookTheme.buildDarkTheme(),
      home: const StagePage(),
    );
  }
}
