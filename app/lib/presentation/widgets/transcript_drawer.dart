import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/call_models.dart';
import '../theme/nook_theme.dart';

/// Secondary half-screen drawer for viewing conversation transcripts and typing
/// when speaking aloud is inconvenient (`docs/01-product-definition.md` §3.1 P1).
class TranscriptDrawer extends StatefulWidget {
  const TranscriptDrawer({
    super.key,
    required this.entries,
    required this.isCallActive,
    required this.onSendText,
    required this.onTriggerBargeIn,
  });

  final List<TranscriptEntry> entries;
  final bool isCallActive;
  final ValueChanged<String> onSendText;
  final VoidCallback onTriggerBargeIn;

  @override
  State<TranscriptDrawer> createState() => _TranscriptDrawerState();
}

class _TranscriptDrawerState extends State<TranscriptDrawer> {
  final TextEditingController _inputController = TextEditingController();

  void _submit() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    widget.onSendText(text);
    _inputController.clear();
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.nookPalette;
    final timeFormat = DateFormat('HH:mm');
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      height: MediaQuery.sizeOf(context).height * 0.62,
      decoration: BoxDecoration(
        color: palette.surfaceCard,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: palette.borderSubtle)),
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Column(
        children: <Widget>[
          const SizedBox(height: 12),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: palette.textMuted.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
            child: Row(
              children: <Widget>[
                Text(
                  '次级文字辅助与实时字幕',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
                const Spacer(),
                if (widget.isCallActive)
                  TextButton.icon(
                    onPressed: widget.onTriggerBargeIn,
                    icon: const Icon(Icons.pan_tool_alt_rounded, size: 16),
                    label: const Text('立即打断'),
                    style: TextButton.styleFrom(
                      foregroundColor: palette.accentWarm,
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: palette.divider),
          Expanded(
            child: widget.entries.isEmpty
                ? Center(
                    child: Text(
                      '暂无对话字幕记录\n拨通后语音内容会静默沉淀在这里',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: palette.textMuted,
                        fontSize: 14,
                        height: 1.6,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    itemCount: widget.entries.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final entry = widget.entries[index];
                      final isUser = entry.role == TranscriptRole.user;
                      return Align(
                        alignment: isUser
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          constraints: const BoxConstraints(maxWidth: 300),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: isUser
                                ? palette.accentPrimary.withValues(
                                    alpha: palette.isDark ? 0.22 : 0.14,
                                  )
                                : palette.surfaceElevated,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isUser
                                  ? palette.accentPrimary.withValues(alpha: 0.5)
                                  : palette.borderSubtle,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                entry.text,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  height: 1.45,
                                  color: palette.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    '${isUser ? "我" : "Omni-Nook"} · ${timeFormat.format(entry.createdAt)}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: palette.textMuted,
                                    ),
                                  ),
                                  if (entry.hadCameraFrame) ...<Widget>[
                                    const SizedBox(width: 6),
                                    Icon(
                                      Icons.videocam_rounded,
                                      size: 12,
                                      color: palette.accentWarm,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      key: const Key('drawer_text_input'),
                      controller: _inputController,
                      style: TextStyle(color: palette.textPrimary),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        hintText: widget.isCallActive
                            ? '不便说话时可在此输入（输入“生成今日笔记”可触发后台小结）'
                            : '请先在舞台主页拨通后再发送文字',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    key: const Key('drawer_send_btn'),
                    onPressed: _submit,
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.accentPrimary,
                      foregroundColor: palette.onAccentPrimary,
                      padding: const EdgeInsets.all(14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Icon(Icons.arrow_upward_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
