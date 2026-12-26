import 'package:material_ui/material_ui.dart';

import '../../domain/models/avatar_models.dart';
import 'aura_shader_avatar.dart';
import 'cute_pet_avatar.dart';

/// Unified AvatarStage container decoupling call logic from visual skins.
class AvatarStage extends StatelessWidget {
  const AvatarStage({
    super.key,
    required this.skin,
    required this.snapshot,
    this.onTapAvatar,
  });

  final AvatarSkinType skin;
  final AvatarRenderSnapshot snapshot;
  final VoidCallback? onTapAvatar;

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 360),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: switch (skin) {
        AvatarSkinType.aura => AuraShaderAvatar(
          key: const ValueKey<String>('avatar_skin_aura'),
          snapshot: snapshot,
          onTap: onTapAvatar,
        ),
        AvatarSkinType.pet => CutePetAvatar(
          key: const ValueKey<String>('avatar_skin_pet'),
          snapshot: snapshot,
          onTap: onTapAvatar,
        ),
      },
    );
  }
}
