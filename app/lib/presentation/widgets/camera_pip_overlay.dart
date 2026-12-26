import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/nook_theme.dart';

/// Draggable picture-in-picture camera preview window (`docs/03-ui-ux-design.md` §3).
/// Supports flipping front/rear lens and tapping the preview to trigger a high-detail
/// DuFlex vision frame capture.
class CameraPipOverlay extends StatefulWidget {
  const CameraPipOverlay({
    super.key,
    required this.controller,
    required this.isDemoPlaceholder,
    required this.onFlipCamera,
    required this.onFocusCapture,
    required this.onClose,
  });

  final CameraController? controller;
  final bool isDemoPlaceholder;
  final VoidCallback onFlipCamera;
  final VoidCallback onFocusCapture;
  final VoidCallback onClose;

  @override
  State<CameraPipOverlay> createState() => _CameraPipOverlayState();
}

class _CameraPipOverlayState extends State<CameraPipOverlay> {
  Offset _offset = const Offset(16, 98);

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    const pipW = 114.0;
    const pipH = 158.0;

    final clampedRight = _offset.dx.clamp(12.0, screen.width - pipW - 12.0);
    final clampedTop = _offset.dy.clamp(76.0, screen.height - pipH - 150.0);

    return Positioned(
      right: clampedRight,
      top: clampedTop,
      child: GestureDetector(
        onPanUpdate: (DragUpdateDetails details) {
          setState(() {
            _offset = Offset(
              _offset.dx - details.delta.dx,
              _offset.dy + details.delta.dy,
            );
          });
        },
        onTap: widget.onFocusCapture,
        child: Container(
          width: pipW,
          height: pipH,
          decoration: BoxDecoration(
            color: const Color(0xFF121A2B),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: NookColors.listeningTeal.withValues(alpha: 0.65),
              width: 1.5,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x66000000),
                blurRadius: 16,
                offset: Offset(0, 8),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (widget.controller != null &&
                  widget.controller!.value.isInitialized)
                FittedBox(
                  fit: BoxFit.cover,
                  child: SizedBox(
                    width: widget.controller!.value.previewSize?.height ?? pipW,
                    height: widget.controller!.value.previewSize?.width ?? pipH,
                    child: CameraPreview(widget.controller!),
                  ),
                )
              else
                Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[Color(0xFF1E2D45), Color(0xFF101828)],
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      const Icon(
                        Icons.videocam_rounded,
                        color: NookColors.listeningTeal,
                        size: 28,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.isDemoPlaceholder ? '视觉感知模拟\n1fps 抽帧' : '镜头准备中',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                        ),
                      ),
                    ],
                  ),
                ),
              Positioned(
                left: 6,
                top: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '1fps',
                    style: TextStyle(
                      fontSize: 10,
                      color: NookColors.listeningTeal,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 4,
                right: 4,
                bottom: 4,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _PipMiniButton(
                      icon: Icons.cameraswitch_rounded,
                      tooltip: '翻转镜头',
                      onTap: widget.onFlipCamera,
                    ),
                    _PipMiniButton(
                      icon: Icons.close_rounded,
                      tooltip: '关闭摄像头',
                      onTap: widget.onClose,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PipMiniButton extends StatelessWidget {
  const _PipMiniButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(99),
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.55),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, size: 15, color: Colors.white),
        ),
      ),
    );
  }
}
