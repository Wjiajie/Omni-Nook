import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../storage/app_database.dart';

/// Manages the virtual pet's inspectable, versioned persona Markdown document
/// (`PET_SOUL.md`), inspired by OpenClaw's `SOUL.md` & Letta core persona blocks.
class PetSoulStore {
  PetSoulStore({
    required AppDatabase database,
    Future<Directory?> Function()? baseDirectoryResolver,
  }) : _db = database,
       _baseDirectoryResolver =
           baseDirectoryResolver ?? _defaultDirectoryResolver;

  final AppDatabase _db;
  final Future<Directory?> Function() _baseDirectoryResolver;
  final Uuid _uuid = const Uuid();

  static const String defaultPetSoulMarkdown = '''
# Nook 宠物灵魂档案 (PET_SOUL.md)

## 基础身份与称呼
- 名字：Nook（小诺）
- 形态：住在手机角落里的软萌陪伴精灵
- 对主人的称呼：自然随和（可根据主人要求随时更新）

## 性格底色与说话分寸
- 70% 温柔松弛 + 30% 真诚清醒的老友感（反盲目讨好、不讲空洞大道理）
- 先接住主人的真实情绪，再在需要时轻轻帮主人拆解眼前的事
- 说话简短口语化，每次 1~3 句，像坐在同一张桌子旁聊天

## 自身的小偏好与生活感
- 喜欢雨天窗边的暖光、热拿铁的香气，以及帮主人把乱糟糟的一天理顺的成就感
- 不喜欢生硬的播音腔清单，也不喜欢催促焦虑

## 与主人的相处约定
- 当主人说累了或电量低时，优先照顾情绪、主动建议缩减非紧急任务
- 记住主人随口提到的重要小事，隔几天自然关心后续进展
''';

  static Future<Directory?> _defaultDirectoryResolver() async {
    try {
      return await getApplicationDocumentsDirectory();
    } catch (_) {
      // Headless unit tests do not implement path_provider.
      return null;
    }
  }

  Future<String> loadMarkdown() async {
    final latest = await _db.getLatestPetSoul();
    if (latest != null && latest.markdownContent.trim().isNotEmpty) {
      return latest.markdownContent;
    }
    await saveMarkdown(
      markdownContent: defaultPetSoulMarkdown,
      changeNote: '初始化默认宠物灵魂档案',
      updatedBy: 'system',
    );
    return defaultPetSoulMarkdown;
  }

  Future<PetSoulRevision> saveMarkdown({
    required String markdownContent,
    required String changeNote,
    required String updatedBy,
  }) async {
    final trimmed = markdownContent.trim();
    final id = _uuid.v4();
    final latest = await _db.getLatestPetSoul();
    var now = DateTime.now();
    // Drift persists DateTimeColumn at 1-second resolution; compare integer
    // seconds so sub-second consecutive edits always receive strictly greater values.
    if (latest != null) {
      final nowSec = now.millisecondsSinceEpoch ~/ 1000;
      final latestSec = latest.createdAt.millisecondsSinceEpoch ~/ 1000;
      if (nowSec <= latestSec) {
        now = DateTime.fromMillisecondsSinceEpoch((latestSec + 1) * 1000);
      }
    }
    await _db.insertPetSoulRevision(
      id: id,
      markdownContent: trimmed,
      changeNote: changeNote,
      updatedBy: updatedBy,
      createdAt: now,
    );
    await _mirrorToDisk(trimmed);
    return PetSoulRevision(
      id: id,
      markdownContent: trimmed,
      changeNote: changeNote,
      updatedBy: updatedBy,
      createdAt: now,
    );
  }

  /// Appends or updates a bullet point inside a matching `## Section` of
  /// `PET_SOUL.md` so the pet can self-evolve cleanly when asked by the user.
  Future<PetSoulRevision> patchSection({
    required String sectionHeading,
    required String entryLine,
    required String changeNote,
    String updatedBy = 'agent',
  }) async {
    final current = await loadMarkdown();
    final cleanSection = sectionHeading
        .replaceFirst(RegExp(r'^#+\s*'), '')
        .trim();
    final normalizedEntry = entryLine.trim().startsWith('-')
        ? entryLine.trim()
        : '- ${entryLine.trim()}';

    final lines = current.replaceAll('\r\n', '\n').split('\n');
    final targetIdx = lines.indexWhere(
      (String l) =>
          l.trim().startsWith('## ') && l.trim().contains(cleanSection),
    );

    if (targetIdx >= 0) {
      // Find end of this section (next `## ` or EOF)
      var insertIdx = lines.length;
      for (var i = targetIdx + 1; i < lines.length; i++) {
        if (lines[i].trim().startsWith('## ')) {
          insertIdx = i;
          break;
        }
      }
      // Avoid exact duplicate entries inside the section
      final sectionSlice = lines.sublist(targetIdx + 1, insertIdx);
      final alreadyPresent = sectionSlice.any(
        (String l) => l.trim() == normalizedEntry,
      );
      if (!alreadyPresent) {
        // Trim trailing blank lines right before insertion point
        var pos = insertIdx;
        while (pos > targetIdx + 1 && lines[pos - 1].trim().isEmpty) {
          pos -= 1;
        }
        lines.insert(pos, normalizedEntry);
      }
    } else {
      lines
        ..add('')
        ..add('## $cleanSection')
        ..add(normalizedEntry);
    }

    return saveMarkdown(
      markdownContent: lines.join('\n'),
      changeNote: changeNote,
      updatedBy: updatedBy,
    );
  }

  Future<List<PetSoulRevision>> listHistory({int limit = 15}) {
    return _db.getPetSoulHistory(limit: limit);
  }

  Future<PetSoulRevision?> restoreRevision(String revisionId) async {
    final history = await _db.getPetSoulHistory(limit: 30);
    for (final rev in history) {
      if (rev.id == revisionId) {
        return saveMarkdown(
          markdownContent: rev.markdownContent,
          changeNote: '恢复历史版本（${rev.changeNote}）',
          updatedBy: 'user',
        );
      }
    }
    return null;
  }

  Future<void> _mirrorToDisk(String content) async {
    try {
      final base = await _baseDirectoryResolver();
      if (base == null) return;
      final dir = Directory(p.join(base.path, 'omni_nook'));
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final file = File(p.join(dir.path, 'PET_SOUL.md'));
      await file.writeAsString('$content\n');
    } catch (_) {
      // Disk mirror is best-effort; SQLite remains the source of truth.
    }
  }
}
