import 'package:material_ui/material_ui.dart';

import '../../domain/models/provider_models.dart';
import '../theme/nook_theme.dart';

/// Gentle bottom sheet shown when user taps "Call" before configuring the active
/// realtime voice provider's real API credentials.
class ApiKeyGuideSheet extends StatelessWidget {
  const ApiKeyGuideSheet({
    super.key,
    required this.provider,
    required this.onGoToSettings,
  });

  final AiProviderDescriptor provider;
  final VoidCallback onGoToSettings;

  @override
  Widget build(BuildContext context) {
    final subtitle = provider.id == AiProviderId.doubao
        ? '请前往设置页填写豆包实时语音 App ID 与 Access Key 后即可开始真实全双工通话。'
        : '请前往设置页填写 ${provider.displayName} 的 API Key 后即可开始真实全双工通话。';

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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '还未配置 ${provider.displayName}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (provider.networkHint.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: NookColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '网络提示：${provider.networkHint}',
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
              ],
              const SizedBox(height: 22),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton.icon(
                  key: const Key('guide_open_settings_btn'),
                  onPressed: onGoToSettings,
                  style: FilledButton.styleFrom(
                    backgroundColor: NookColors.listeningTeal,
                    foregroundColor: const Color(0xFF07171B),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.tune_rounded),
                  label: const Text(
                    '前往设置页配置服务商与 API Key',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
