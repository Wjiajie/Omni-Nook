import 'package:material_ui/material_ui.dart';

import '../theme/nook_theme.dart';

/// Gentle bottom sheet shown when user taps "Call" before configuring API Keys
/// (`docs/03-ui-ux-design.md` §5), offering both Settings jump and one-tap Demo mode.
class ApiKeyGuideSheet extends StatelessWidget {
  const ApiKeyGuideSheet({
    super.key,
    required this.onGoToSettings,
    required this.onStartDemoMode,
  });

  final VoidCallback onGoToSettings;
  final VoidCallback onStartDemoMode;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: Container(
          decoration: const BoxDecoration(
            color: NookColors.surfaceCard,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.fromLTRB(
            24,
            14,
            24,
            24 + MediaQuery.paddingOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: <Widget>[
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: NookColors.warmAmber.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.key_rounded,
                      color: NookColors.warmAmber,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '还未配置实时通话 API Key',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          '可前往设置页填写 MiniCPM-o 5.5 密钥，或先开启本地仿真模式体验',
                          style: TextStyle(fontSize: 13, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  key: const Key('guide_start_demo_btn'),
                  onPressed: onStartDemoMode,
                  style: FilledButton.styleFrom(
                    backgroundColor: NookColors.listeningTeal,
                    foregroundColor: const Color(0xFF07171B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: const Text(
                    '立即体验交互演示模式（无需 Key）',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  key: const Key('guide_open_settings_btn'),
                  onPressed: onGoToSettings,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,
                    side: const BorderSide(color: NookColors.borderSubtle),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text('前往设置页填写并测试连通性'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
