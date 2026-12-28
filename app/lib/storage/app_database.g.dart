// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ConversationsTable extends Conversations
    with TableInfo<$ConversationsTable, Conversation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConversationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endedAtMeta = const VerificationMeta(
    'endedAt',
  );
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
    'ended_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avatarTypeMeta = const VerificationMeta(
    'avatarType',
  );
  @override
  late final GeneratedColumn<String> avatarType = GeneratedColumn<String>(
    'avatar_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('aura'),
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    startedAt,
    endedAt,
    avatarType,
    durationSec,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'conversations';
  @override
  VerificationContext validateIntegrity(
    Insertable<Conversation> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(
        _endedAtMeta,
        endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta),
      );
    }
    if (data.containsKey('avatar_type')) {
      context.handle(
        _avatarTypeMeta,
        avatarType.isAcceptableOrUnknown(data['avatar_type']!, _avatarTypeMeta),
      );
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Conversation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Conversation(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      endedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ended_at'],
      ),
      avatarType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_type'],
      )!,
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      )!,
    );
  }

  @override
  $ConversationsTable createAlias(String alias) {
    return $ConversationsTable(attachedDatabase, alias);
  }
}

class Conversation extends DataClass implements Insertable<Conversation> {
  final String id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String avatarType;
  final int durationSec;
  const Conversation({
    required this.id,
    required this.startedAt,
    this.endedAt,
    required this.avatarType,
    required this.durationSec,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || endedAt != null) {
      map['ended_at'] = Variable<DateTime>(endedAt);
    }
    map['avatar_type'] = Variable<String>(avatarType);
    map['duration_sec'] = Variable<int>(durationSec);
    return map;
  }

  ConversationsCompanion toCompanion(bool nullToAbsent) {
    return ConversationsCompanion(
      id: Value(id),
      startedAt: Value(startedAt),
      endedAt: endedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(endedAt),
      avatarType: Value(avatarType),
      durationSec: Value(durationSec),
    );
  }

  factory Conversation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Conversation(
      id: serializer.fromJson<String>(json['id']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime?>(json['endedAt']),
      avatarType: serializer.fromJson<String>(json['avatarType']),
      durationSec: serializer.fromJson<int>(json['durationSec']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime?>(endedAt),
      'avatarType': serializer.toJson<String>(avatarType),
      'durationSec': serializer.toJson<int>(durationSec),
    };
  }

  Conversation copyWith({
    String? id,
    DateTime? startedAt,
    Value<DateTime?> endedAt = const Value.absent(),
    String? avatarType,
    int? durationSec,
  }) => Conversation(
    id: id ?? this.id,
    startedAt: startedAt ?? this.startedAt,
    endedAt: endedAt.present ? endedAt.value : this.endedAt,
    avatarType: avatarType ?? this.avatarType,
    durationSec: durationSec ?? this.durationSec,
  );
  Conversation copyWithCompanion(ConversationsCompanion data) {
    return Conversation(
      id: data.id.present ? data.id.value : this.id,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      avatarType: data.avatarType.present
          ? data.avatarType.value
          : this.avatarType,
      durationSec: data.durationSec.present
          ? data.durationSec.value
          : this.durationSec,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Conversation(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('avatarType: $avatarType, ')
          ..write('durationSec: $durationSec')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, startedAt, endedAt, avatarType, durationSec);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Conversation &&
          other.id == this.id &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.avatarType == this.avatarType &&
          other.durationSec == this.durationSec);
}

class ConversationsCompanion extends UpdateCompanion<Conversation> {
  final Value<String> id;
  final Value<DateTime> startedAt;
  final Value<DateTime?> endedAt;
  final Value<String> avatarType;
  final Value<int> durationSec;
  final Value<int> rowid;
  const ConversationsCompanion({
    this.id = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.avatarType = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ConversationsCompanion.insert({
    required String id,
    required DateTime startedAt,
    this.endedAt = const Value.absent(),
    this.avatarType = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       startedAt = Value(startedAt);
  static Insertable<Conversation> custom({
    Expression<String>? id,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<String>? avatarType,
    Expression<int>? durationSec,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (avatarType != null) 'avatar_type': avatarType,
      if (durationSec != null) 'duration_sec': durationSec,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ConversationsCompanion copyWith({
    Value<String>? id,
    Value<DateTime>? startedAt,
    Value<DateTime?>? endedAt,
    Value<String>? avatarType,
    Value<int>? durationSec,
    Value<int>? rowid,
  }) {
    return ConversationsCompanion(
      id: id ?? this.id,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      avatarType: avatarType ?? this.avatarType,
      durationSec: durationSec ?? this.durationSec,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (avatarType.present) {
      map['avatar_type'] = Variable<String>(avatarType.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConversationsCompanion(')
          ..write('id: $id, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('avatarType: $avatarType, ')
          ..write('durationSec: $durationSec, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MessagesTable extends Messages with TableInfo<$MessagesTable, Message> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conversationIdMeta = const VerificationMeta(
    'conversationId',
  );
  @override
  late final GeneratedColumn<String> conversationId = GeneratedColumn<String>(
    'conversation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conversations (id)',
    ),
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transcriptMeta = const VerificationMeta(
    'transcript',
  );
  @override
  late final GeneratedColumn<String> transcript = GeneratedColumn<String>(
    'transcript',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _hadCameraFrameMeta = const VerificationMeta(
    'hadCameraFrame',
  );
  @override
  late final GeneratedColumn<bool> hadCameraFrame = GeneratedColumn<bool>(
    'had_camera_frame',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("had_camera_frame" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    conversationId,
    role,
    transcript,
    hadCameraFrame,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<Message> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
        _conversationIdMeta,
        conversationId.isAcceptableOrUnknown(
          data['conversation_id']!,
          _conversationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_conversationIdMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('transcript')) {
      context.handle(
        _transcriptMeta,
        transcript.isAcceptableOrUnknown(data['transcript']!, _transcriptMeta),
      );
    } else if (isInserting) {
      context.missing(_transcriptMeta);
    }
    if (data.containsKey('had_camera_frame')) {
      context.handle(
        _hadCameraFrameMeta,
        hadCameraFrame.isAcceptableOrUnknown(
          data['had_camera_frame']!,
          _hadCameraFrameMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Message map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Message(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      conversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversation_id'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      transcript: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transcript'],
      )!,
      hadCameraFrame: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}had_camera_frame'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $MessagesTable createAlias(String alias) {
    return $MessagesTable(attachedDatabase, alias);
  }
}

class Message extends DataClass implements Insertable<Message> {
  final String id;
  final String conversationId;
  final String role;
  final String transcript;
  final bool hadCameraFrame;
  final DateTime createdAt;
  const Message({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.transcript,
    required this.hadCameraFrame,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conversation_id'] = Variable<String>(conversationId);
    map['role'] = Variable<String>(role);
    map['transcript'] = Variable<String>(transcript);
    map['had_camera_frame'] = Variable<bool>(hadCameraFrame);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  MessagesCompanion toCompanion(bool nullToAbsent) {
    return MessagesCompanion(
      id: Value(id),
      conversationId: Value(conversationId),
      role: Value(role),
      transcript: Value(transcript),
      hadCameraFrame: Value(hadCameraFrame),
      createdAt: Value(createdAt),
    );
  }

  factory Message.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Message(
      id: serializer.fromJson<String>(json['id']),
      conversationId: serializer.fromJson<String>(json['conversationId']),
      role: serializer.fromJson<String>(json['role']),
      transcript: serializer.fromJson<String>(json['transcript']),
      hadCameraFrame: serializer.fromJson<bool>(json['hadCameraFrame']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'conversationId': serializer.toJson<String>(conversationId),
      'role': serializer.toJson<String>(role),
      'transcript': serializer.toJson<String>(transcript),
      'hadCameraFrame': serializer.toJson<bool>(hadCameraFrame),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Message copyWith({
    String? id,
    String? conversationId,
    String? role,
    String? transcript,
    bool? hadCameraFrame,
    DateTime? createdAt,
  }) => Message(
    id: id ?? this.id,
    conversationId: conversationId ?? this.conversationId,
    role: role ?? this.role,
    transcript: transcript ?? this.transcript,
    hadCameraFrame: hadCameraFrame ?? this.hadCameraFrame,
    createdAt: createdAt ?? this.createdAt,
  );
  Message copyWithCompanion(MessagesCompanion data) {
    return Message(
      id: data.id.present ? data.id.value : this.id,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      role: data.role.present ? data.role.value : this.role,
      transcript: data.transcript.present
          ? data.transcript.value
          : this.transcript,
      hadCameraFrame: data.hadCameraFrame.present
          ? data.hadCameraFrame.value
          : this.hadCameraFrame,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Message(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('role: $role, ')
          ..write('transcript: $transcript, ')
          ..write('hadCameraFrame: $hadCameraFrame, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    conversationId,
    role,
    transcript,
    hadCameraFrame,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Message &&
          other.id == this.id &&
          other.conversationId == this.conversationId &&
          other.role == this.role &&
          other.transcript == this.transcript &&
          other.hadCameraFrame == this.hadCameraFrame &&
          other.createdAt == this.createdAt);
}

class MessagesCompanion extends UpdateCompanion<Message> {
  final Value<String> id;
  final Value<String> conversationId;
  final Value<String> role;
  final Value<String> transcript;
  final Value<bool> hadCameraFrame;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const MessagesCompanion({
    this.id = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.role = const Value.absent(),
    this.transcript = const Value.absent(),
    this.hadCameraFrame = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MessagesCompanion.insert({
    required String id,
    required String conversationId,
    required String role,
    required String transcript,
    this.hadCameraFrame = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       conversationId = Value(conversationId),
       role = Value(role),
       transcript = Value(transcript),
       createdAt = Value(createdAt);
  static Insertable<Message> custom({
    Expression<String>? id,
    Expression<String>? conversationId,
    Expression<String>? role,
    Expression<String>? transcript,
    Expression<bool>? hadCameraFrame,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (conversationId != null) 'conversation_id': conversationId,
      if (role != null) 'role': role,
      if (transcript != null) 'transcript': transcript,
      if (hadCameraFrame != null) 'had_camera_frame': hadCameraFrame,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MessagesCompanion copyWith({
    Value<String>? id,
    Value<String>? conversationId,
    Value<String>? role,
    Value<String>? transcript,
    Value<bool>? hadCameraFrame,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return MessagesCompanion(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      role: role ?? this.role,
      transcript: transcript ?? this.transcript,
      hadCameraFrame: hadCameraFrame ?? this.hadCameraFrame,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<String>(conversationId.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (transcript.present) {
      map['transcript'] = Variable<String>(transcript.value);
    }
    if (hadCameraFrame.present) {
      map['had_camera_frame'] = Variable<bool>(hadCameraFrame.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MessagesCompanion(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('role: $role, ')
          ..write('transcript: $transcript, ')
          ..write('hadCameraFrame: $hadCameraFrame, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $NoteStylesTable extends NoteStyles
    with TableInfo<$NoteStylesTable, NoteStyle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NoteStylesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _systemPromptMeta = const VerificationMeta(
    'systemPrompt',
  );
  @override
  late final GeneratedColumn<String> systemPrompt = GeneratedColumn<String>(
    'system_prompt',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isBuiltinMeta = const VerificationMeta(
    'isBuiltin',
  );
  @override
  late final GeneratedColumn<bool> isBuiltin = GeneratedColumn<bool>(
    'is_builtin',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_builtin" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, systemPrompt, isBuiltin];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'note_styles';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoteStyle> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('system_prompt')) {
      context.handle(
        _systemPromptMeta,
        systemPrompt.isAcceptableOrUnknown(
          data['system_prompt']!,
          _systemPromptMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_systemPromptMeta);
    }
    if (data.containsKey('is_builtin')) {
      context.handle(
        _isBuiltinMeta,
        isBuiltin.isAcceptableOrUnknown(data['is_builtin']!, _isBuiltinMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteStyle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteStyle(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      systemPrompt: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}system_prompt'],
      )!,
      isBuiltin: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_builtin'],
      )!,
    );
  }

  @override
  $NoteStylesTable createAlias(String alias) {
    return $NoteStylesTable(attachedDatabase, alias);
  }
}

class NoteStyle extends DataClass implements Insertable<NoteStyle> {
  final String id;
  final String name;
  final String systemPrompt;
  final bool isBuiltin;
  const NoteStyle({
    required this.id,
    required this.name,
    required this.systemPrompt,
    required this.isBuiltin,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['system_prompt'] = Variable<String>(systemPrompt);
    map['is_builtin'] = Variable<bool>(isBuiltin);
    return map;
  }

  NoteStylesCompanion toCompanion(bool nullToAbsent) {
    return NoteStylesCompanion(
      id: Value(id),
      name: Value(name),
      systemPrompt: Value(systemPrompt),
      isBuiltin: Value(isBuiltin),
    );
  }

  factory NoteStyle.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteStyle(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      systemPrompt: serializer.fromJson<String>(json['systemPrompt']),
      isBuiltin: serializer.fromJson<bool>(json['isBuiltin']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'systemPrompt': serializer.toJson<String>(systemPrompt),
      'isBuiltin': serializer.toJson<bool>(isBuiltin),
    };
  }

  NoteStyle copyWith({
    String? id,
    String? name,
    String? systemPrompt,
    bool? isBuiltin,
  }) => NoteStyle(
    id: id ?? this.id,
    name: name ?? this.name,
    systemPrompt: systemPrompt ?? this.systemPrompt,
    isBuiltin: isBuiltin ?? this.isBuiltin,
  );
  NoteStyle copyWithCompanion(NoteStylesCompanion data) {
    return NoteStyle(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      systemPrompt: data.systemPrompt.present
          ? data.systemPrompt.value
          : this.systemPrompt,
      isBuiltin: data.isBuiltin.present ? data.isBuiltin.value : this.isBuiltin,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteStyle(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('systemPrompt: $systemPrompt, ')
          ..write('isBuiltin: $isBuiltin')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, systemPrompt, isBuiltin);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteStyle &&
          other.id == this.id &&
          other.name == this.name &&
          other.systemPrompt == this.systemPrompt &&
          other.isBuiltin == this.isBuiltin);
}

class NoteStylesCompanion extends UpdateCompanion<NoteStyle> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> systemPrompt;
  final Value<bool> isBuiltin;
  final Value<int> rowid;
  const NoteStylesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.systemPrompt = const Value.absent(),
    this.isBuiltin = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  NoteStylesCompanion.insert({
    required String id,
    required String name,
    required String systemPrompt,
    this.isBuiltin = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       systemPrompt = Value(systemPrompt);
  static Insertable<NoteStyle> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? systemPrompt,
    Expression<bool>? isBuiltin,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (systemPrompt != null) 'system_prompt': systemPrompt,
      if (isBuiltin != null) 'is_builtin': isBuiltin,
      if (rowid != null) 'rowid': rowid,
    });
  }

  NoteStylesCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? systemPrompt,
    Value<bool>? isBuiltin,
    Value<int>? rowid,
  }) {
    return NoteStylesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      systemPrompt: systemPrompt ?? this.systemPrompt,
      isBuiltin: isBuiltin ?? this.isBuiltin,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (systemPrompt.present) {
      map['system_prompt'] = Variable<String>(systemPrompt.value);
    }
    if (isBuiltin.present) {
      map['is_builtin'] = Variable<bool>(isBuiltin.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NoteStylesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('systemPrompt: $systemPrompt, ')
          ..write('isBuiltin: $isBuiltin, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DailyNotesTable extends DailyNotes
    with TableInfo<$DailyNotesTable, DailyNote> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DailyNotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _styleIdMeta = const VerificationMeta(
    'styleId',
  );
  @override
  late final GeneratedColumn<String> styleId = GeneratedColumn<String>(
    'style_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES note_styles (id)',
    ),
  );
  static const VerificationMeta _avatarTypeMeta = const VerificationMeta(
    'avatarType',
  );
  @override
  late final GeneratedColumn<String> avatarType = GeneratedColumn<String>(
    'avatar_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('aura'),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMarkdownMeta = const VerificationMeta(
    'contentMarkdown',
  );
  @override
  late final GeneratedColumn<String> contentMarkdown = GeneratedColumn<String>(
    'content_markdown',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryShortMeta = const VerificationMeta(
    'summaryShort',
  );
  @override
  late final GeneratedColumn<String> summaryShort = GeneratedColumn<String>(
    'summary_short',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isEditedByUserMeta = const VerificationMeta(
    'isEditedByUser',
  );
  @override
  late final GeneratedColumn<bool> isEditedByUser = GeneratedColumn<bool>(
    'is_edited_by_user',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_edited_by_user" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dateKey,
    styleId,
    avatarType,
    title,
    contentMarkdown,
    summaryShort,
    isEditedByUser,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'daily_notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<DailyNote> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('style_id')) {
      context.handle(
        _styleIdMeta,
        styleId.isAcceptableOrUnknown(data['style_id']!, _styleIdMeta),
      );
    } else if (isInserting) {
      context.missing(_styleIdMeta);
    }
    if (data.containsKey('avatar_type')) {
      context.handle(
        _avatarTypeMeta,
        avatarType.isAcceptableOrUnknown(data['avatar_type']!, _avatarTypeMeta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('content_markdown')) {
      context.handle(
        _contentMarkdownMeta,
        contentMarkdown.isAcceptableOrUnknown(
          data['content_markdown']!,
          _contentMarkdownMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentMarkdownMeta);
    }
    if (data.containsKey('summary_short')) {
      context.handle(
        _summaryShortMeta,
        summaryShort.isAcceptableOrUnknown(
          data['summary_short']!,
          _summaryShortMeta,
        ),
      );
    }
    if (data.containsKey('is_edited_by_user')) {
      context.handle(
        _isEditedByUserMeta,
        isEditedByUser.isAcceptableOrUnknown(
          data['is_edited_by_user']!,
          _isEditedByUserMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DailyNote map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DailyNote(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      styleId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}style_id'],
      )!,
      avatarType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_type'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      contentMarkdown: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_markdown'],
      )!,
      summaryShort: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary_short'],
      )!,
      isEditedByUser: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_edited_by_user'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $DailyNotesTable createAlias(String alias) {
    return $DailyNotesTable(attachedDatabase, alias);
  }
}

class DailyNote extends DataClass implements Insertable<DailyNote> {
  final String id;
  final String dateKey;
  final String styleId;
  final String avatarType;
  final String title;
  final String contentMarkdown;
  final String summaryShort;
  final bool isEditedByUser;
  final DateTime updatedAt;
  const DailyNote({
    required this.id,
    required this.dateKey,
    required this.styleId,
    required this.avatarType,
    required this.title,
    required this.contentMarkdown,
    required this.summaryShort,
    required this.isEditedByUser,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date_key'] = Variable<String>(dateKey);
    map['style_id'] = Variable<String>(styleId);
    map['avatar_type'] = Variable<String>(avatarType);
    map['title'] = Variable<String>(title);
    map['content_markdown'] = Variable<String>(contentMarkdown);
    map['summary_short'] = Variable<String>(summaryShort);
    map['is_edited_by_user'] = Variable<bool>(isEditedByUser);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  DailyNotesCompanion toCompanion(bool nullToAbsent) {
    return DailyNotesCompanion(
      id: Value(id),
      dateKey: Value(dateKey),
      styleId: Value(styleId),
      avatarType: Value(avatarType),
      title: Value(title),
      contentMarkdown: Value(contentMarkdown),
      summaryShort: Value(summaryShort),
      isEditedByUser: Value(isEditedByUser),
      updatedAt: Value(updatedAt),
    );
  }

  factory DailyNote.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DailyNote(
      id: serializer.fromJson<String>(json['id']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      styleId: serializer.fromJson<String>(json['styleId']),
      avatarType: serializer.fromJson<String>(json['avatarType']),
      title: serializer.fromJson<String>(json['title']),
      contentMarkdown: serializer.fromJson<String>(json['contentMarkdown']),
      summaryShort: serializer.fromJson<String>(json['summaryShort']),
      isEditedByUser: serializer.fromJson<bool>(json['isEditedByUser']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dateKey': serializer.toJson<String>(dateKey),
      'styleId': serializer.toJson<String>(styleId),
      'avatarType': serializer.toJson<String>(avatarType),
      'title': serializer.toJson<String>(title),
      'contentMarkdown': serializer.toJson<String>(contentMarkdown),
      'summaryShort': serializer.toJson<String>(summaryShort),
      'isEditedByUser': serializer.toJson<bool>(isEditedByUser),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  DailyNote copyWith({
    String? id,
    String? dateKey,
    String? styleId,
    String? avatarType,
    String? title,
    String? contentMarkdown,
    String? summaryShort,
    bool? isEditedByUser,
    DateTime? updatedAt,
  }) => DailyNote(
    id: id ?? this.id,
    dateKey: dateKey ?? this.dateKey,
    styleId: styleId ?? this.styleId,
    avatarType: avatarType ?? this.avatarType,
    title: title ?? this.title,
    contentMarkdown: contentMarkdown ?? this.contentMarkdown,
    summaryShort: summaryShort ?? this.summaryShort,
    isEditedByUser: isEditedByUser ?? this.isEditedByUser,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  DailyNote copyWithCompanion(DailyNotesCompanion data) {
    return DailyNote(
      id: data.id.present ? data.id.value : this.id,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      styleId: data.styleId.present ? data.styleId.value : this.styleId,
      avatarType: data.avatarType.present
          ? data.avatarType.value
          : this.avatarType,
      title: data.title.present ? data.title.value : this.title,
      contentMarkdown: data.contentMarkdown.present
          ? data.contentMarkdown.value
          : this.contentMarkdown,
      summaryShort: data.summaryShort.present
          ? data.summaryShort.value
          : this.summaryShort,
      isEditedByUser: data.isEditedByUser.present
          ? data.isEditedByUser.value
          : this.isEditedByUser,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DailyNote(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('styleId: $styleId, ')
          ..write('avatarType: $avatarType, ')
          ..write('title: $title, ')
          ..write('contentMarkdown: $contentMarkdown, ')
          ..write('summaryShort: $summaryShort, ')
          ..write('isEditedByUser: $isEditedByUser, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dateKey,
    styleId,
    avatarType,
    title,
    contentMarkdown,
    summaryShort,
    isEditedByUser,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DailyNote &&
          other.id == this.id &&
          other.dateKey == this.dateKey &&
          other.styleId == this.styleId &&
          other.avatarType == this.avatarType &&
          other.title == this.title &&
          other.contentMarkdown == this.contentMarkdown &&
          other.summaryShort == this.summaryShort &&
          other.isEditedByUser == this.isEditedByUser &&
          other.updatedAt == this.updatedAt);
}

class DailyNotesCompanion extends UpdateCompanion<DailyNote> {
  final Value<String> id;
  final Value<String> dateKey;
  final Value<String> styleId;
  final Value<String> avatarType;
  final Value<String> title;
  final Value<String> contentMarkdown;
  final Value<String> summaryShort;
  final Value<bool> isEditedByUser;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const DailyNotesCompanion({
    this.id = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.styleId = const Value.absent(),
    this.avatarType = const Value.absent(),
    this.title = const Value.absent(),
    this.contentMarkdown = const Value.absent(),
    this.summaryShort = const Value.absent(),
    this.isEditedByUser = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DailyNotesCompanion.insert({
    required String id,
    required String dateKey,
    required String styleId,
    this.avatarType = const Value.absent(),
    required String title,
    required String contentMarkdown,
    this.summaryShort = const Value.absent(),
    this.isEditedByUser = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dateKey = Value(dateKey),
       styleId = Value(styleId),
       title = Value(title),
       contentMarkdown = Value(contentMarkdown),
       updatedAt = Value(updatedAt);
  static Insertable<DailyNote> custom({
    Expression<String>? id,
    Expression<String>? dateKey,
    Expression<String>? styleId,
    Expression<String>? avatarType,
    Expression<String>? title,
    Expression<String>? contentMarkdown,
    Expression<String>? summaryShort,
    Expression<bool>? isEditedByUser,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dateKey != null) 'date_key': dateKey,
      if (styleId != null) 'style_id': styleId,
      if (avatarType != null) 'avatar_type': avatarType,
      if (title != null) 'title': title,
      if (contentMarkdown != null) 'content_markdown': contentMarkdown,
      if (summaryShort != null) 'summary_short': summaryShort,
      if (isEditedByUser != null) 'is_edited_by_user': isEditedByUser,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DailyNotesCompanion copyWith({
    Value<String>? id,
    Value<String>? dateKey,
    Value<String>? styleId,
    Value<String>? avatarType,
    Value<String>? title,
    Value<String>? contentMarkdown,
    Value<String>? summaryShort,
    Value<bool>? isEditedByUser,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return DailyNotesCompanion(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      styleId: styleId ?? this.styleId,
      avatarType: avatarType ?? this.avatarType,
      title: title ?? this.title,
      contentMarkdown: contentMarkdown ?? this.contentMarkdown,
      summaryShort: summaryShort ?? this.summaryShort,
      isEditedByUser: isEditedByUser ?? this.isEditedByUser,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (styleId.present) {
      map['style_id'] = Variable<String>(styleId.value);
    }
    if (avatarType.present) {
      map['avatar_type'] = Variable<String>(avatarType.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (contentMarkdown.present) {
      map['content_markdown'] = Variable<String>(contentMarkdown.value);
    }
    if (summaryShort.present) {
      map['summary_short'] = Variable<String>(summaryShort.value);
    }
    if (isEditedByUser.present) {
      map['is_edited_by_user'] = Variable<bool>(isEditedByUser.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DailyNotesCompanion(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('styleId: $styleId, ')
          ..write('avatarType: $avatarType, ')
          ..write('title: $title, ')
          ..write('contentMarkdown: $contentMarkdown, ')
          ..write('summaryShort: $summaryShort, ')
          ..write('isEditedByUser: $isEditedByUser, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PluginStatesTable extends PluginStates
    with TableInfo<$PluginStatesTable, PluginState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PluginStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _pluginIdMeta = const VerificationMeta(
    'pluginId',
  );
  @override
  late final GeneratedColumn<String> pluginId = GeneratedColumn<String>(
    'plugin_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _configJsonMeta = const VerificationMeta(
    'configJson',
  );
  @override
  late final GeneratedColumn<String> configJson = GeneratedColumn<String>(
    'config_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    pluginId,
    enabled,
    configJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'plugin_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<PluginState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('plugin_id')) {
      context.handle(
        _pluginIdMeta,
        pluginId.isAcceptableOrUnknown(data['plugin_id']!, _pluginIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pluginIdMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('config_json')) {
      context.handle(
        _configJsonMeta,
        configJson.isAcceptableOrUnknown(data['config_json']!, _configJsonMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {pluginId};
  @override
  PluginState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PluginState(
      pluginId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}plugin_id'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      configJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}config_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PluginStatesTable createAlias(String alias) {
    return $PluginStatesTable(attachedDatabase, alias);
  }
}

class PluginState extends DataClass implements Insertable<PluginState> {
  final String pluginId;
  final bool enabled;
  final String configJson;
  final DateTime updatedAt;
  const PluginState({
    required this.pluginId,
    required this.enabled,
    required this.configJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['plugin_id'] = Variable<String>(pluginId);
    map['enabled'] = Variable<bool>(enabled);
    map['config_json'] = Variable<String>(configJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PluginStatesCompanion toCompanion(bool nullToAbsent) {
    return PluginStatesCompanion(
      pluginId: Value(pluginId),
      enabled: Value(enabled),
      configJson: Value(configJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory PluginState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PluginState(
      pluginId: serializer.fromJson<String>(json['pluginId']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      configJson: serializer.fromJson<String>(json['configJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'pluginId': serializer.toJson<String>(pluginId),
      'enabled': serializer.toJson<bool>(enabled),
      'configJson': serializer.toJson<String>(configJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PluginState copyWith({
    String? pluginId,
    bool? enabled,
    String? configJson,
    DateTime? updatedAt,
  }) => PluginState(
    pluginId: pluginId ?? this.pluginId,
    enabled: enabled ?? this.enabled,
    configJson: configJson ?? this.configJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PluginState copyWithCompanion(PluginStatesCompanion data) {
    return PluginState(
      pluginId: data.pluginId.present ? data.pluginId.value : this.pluginId,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      configJson: data.configJson.present
          ? data.configJson.value
          : this.configJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PluginState(')
          ..write('pluginId: $pluginId, ')
          ..write('enabled: $enabled, ')
          ..write('configJson: $configJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(pluginId, enabled, configJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PluginState &&
          other.pluginId == this.pluginId &&
          other.enabled == this.enabled &&
          other.configJson == this.configJson &&
          other.updatedAt == this.updatedAt);
}

class PluginStatesCompanion extends UpdateCompanion<PluginState> {
  final Value<String> pluginId;
  final Value<bool> enabled;
  final Value<String> configJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PluginStatesCompanion({
    this.pluginId = const Value.absent(),
    this.enabled = const Value.absent(),
    this.configJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PluginStatesCompanion.insert({
    required String pluginId,
    this.enabled = const Value.absent(),
    this.configJson = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : pluginId = Value(pluginId),
       updatedAt = Value(updatedAt);
  static Insertable<PluginState> custom({
    Expression<String>? pluginId,
    Expression<bool>? enabled,
    Expression<String>? configJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (pluginId != null) 'plugin_id': pluginId,
      if (enabled != null) 'enabled': enabled,
      if (configJson != null) 'config_json': configJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PluginStatesCompanion copyWith({
    Value<String>? pluginId,
    Value<bool>? enabled,
    Value<String>? configJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PluginStatesCompanion(
      pluginId: pluginId ?? this.pluginId,
      enabled: enabled ?? this.enabled,
      configJson: configJson ?? this.configJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (pluginId.present) {
      map['plugin_id'] = Variable<String>(pluginId.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (configJson.present) {
      map['config_json'] = Variable<String>(configJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PluginStatesCompanion(')
          ..write('pluginId: $pluginId, ')
          ..write('enabled: $enabled, ')
          ..write('configJson: $configJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PetSoulRevisionsTable extends PetSoulRevisions
    with TableInfo<$PetSoulRevisionsTable, PetSoulRevision> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PetSoulRevisionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _markdownContentMeta = const VerificationMeta(
    'markdownContent',
  );
  @override
  late final GeneratedColumn<String> markdownContent = GeneratedColumn<String>(
    'markdown_content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _changeNoteMeta = const VerificationMeta(
    'changeNote',
  );
  @override
  late final GeneratedColumn<String> changeNote = GeneratedColumn<String>(
    'change_note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('system'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    markdownContent,
    changeNote,
    updatedBy,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pet_soul_revisions';
  @override
  VerificationContext validateIntegrity(
    Insertable<PetSoulRevision> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('markdown_content')) {
      context.handle(
        _markdownContentMeta,
        markdownContent.isAcceptableOrUnknown(
          data['markdown_content']!,
          _markdownContentMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_markdownContentMeta);
    }
    if (data.containsKey('change_note')) {
      context.handle(
        _changeNoteMeta,
        changeNote.isAcceptableOrUnknown(data['change_note']!, _changeNoteMeta),
      );
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PetSoulRevision map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PetSoulRevision(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      markdownContent: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}markdown_content'],
      )!,
      changeNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}change_note'],
      )!,
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PetSoulRevisionsTable createAlias(String alias) {
    return $PetSoulRevisionsTable(attachedDatabase, alias);
  }
}

class PetSoulRevision extends DataClass implements Insertable<PetSoulRevision> {
  final String id;
  final String markdownContent;
  final String changeNote;
  final String updatedBy;
  final DateTime createdAt;
  const PetSoulRevision({
    required this.id,
    required this.markdownContent,
    required this.changeNote,
    required this.updatedBy,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['markdown_content'] = Variable<String>(markdownContent);
    map['change_note'] = Variable<String>(changeNote);
    map['updated_by'] = Variable<String>(updatedBy);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PetSoulRevisionsCompanion toCompanion(bool nullToAbsent) {
    return PetSoulRevisionsCompanion(
      id: Value(id),
      markdownContent: Value(markdownContent),
      changeNote: Value(changeNote),
      updatedBy: Value(updatedBy),
      createdAt: Value(createdAt),
    );
  }

  factory PetSoulRevision.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PetSoulRevision(
      id: serializer.fromJson<String>(json['id']),
      markdownContent: serializer.fromJson<String>(json['markdownContent']),
      changeNote: serializer.fromJson<String>(json['changeNote']),
      updatedBy: serializer.fromJson<String>(json['updatedBy']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'markdownContent': serializer.toJson<String>(markdownContent),
      'changeNote': serializer.toJson<String>(changeNote),
      'updatedBy': serializer.toJson<String>(updatedBy),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PetSoulRevision copyWith({
    String? id,
    String? markdownContent,
    String? changeNote,
    String? updatedBy,
    DateTime? createdAt,
  }) => PetSoulRevision(
    id: id ?? this.id,
    markdownContent: markdownContent ?? this.markdownContent,
    changeNote: changeNote ?? this.changeNote,
    updatedBy: updatedBy ?? this.updatedBy,
    createdAt: createdAt ?? this.createdAt,
  );
  PetSoulRevision copyWithCompanion(PetSoulRevisionsCompanion data) {
    return PetSoulRevision(
      id: data.id.present ? data.id.value : this.id,
      markdownContent: data.markdownContent.present
          ? data.markdownContent.value
          : this.markdownContent,
      changeNote: data.changeNote.present
          ? data.changeNote.value
          : this.changeNote,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PetSoulRevision(')
          ..write('id: $id, ')
          ..write('markdownContent: $markdownContent, ')
          ..write('changeNote: $changeNote, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, markdownContent, changeNote, updatedBy, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PetSoulRevision &&
          other.id == this.id &&
          other.markdownContent == this.markdownContent &&
          other.changeNote == this.changeNote &&
          other.updatedBy == this.updatedBy &&
          other.createdAt == this.createdAt);
}

class PetSoulRevisionsCompanion extends UpdateCompanion<PetSoulRevision> {
  final Value<String> id;
  final Value<String> markdownContent;
  final Value<String> changeNote;
  final Value<String> updatedBy;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PetSoulRevisionsCompanion({
    this.id = const Value.absent(),
    this.markdownContent = const Value.absent(),
    this.changeNote = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PetSoulRevisionsCompanion.insert({
    required String id,
    required String markdownContent,
    this.changeNote = const Value.absent(),
    this.updatedBy = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       markdownContent = Value(markdownContent),
       createdAt = Value(createdAt);
  static Insertable<PetSoulRevision> custom({
    Expression<String>? id,
    Expression<String>? markdownContent,
    Expression<String>? changeNote,
    Expression<String>? updatedBy,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (markdownContent != null) 'markdown_content': markdownContent,
      if (changeNote != null) 'change_note': changeNote,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PetSoulRevisionsCompanion copyWith({
    Value<String>? id,
    Value<String>? markdownContent,
    Value<String>? changeNote,
    Value<String>? updatedBy,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PetSoulRevisionsCompanion(
      id: id ?? this.id,
      markdownContent: markdownContent ?? this.markdownContent,
      changeNote: changeNote ?? this.changeNote,
      updatedBy: updatedBy ?? this.updatedBy,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (markdownContent.present) {
      map['markdown_content'] = Variable<String>(markdownContent.value);
    }
    if (changeNote.present) {
      map['change_note'] = Variable<String>(changeNote.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PetSoulRevisionsCompanion(')
          ..write('id: $id, ')
          ..write('markdownContent: $markdownContent, ')
          ..write('changeNote: $changeNote, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UserFactsTable extends UserFacts
    with TableInfo<$UserFactsTable, UserFact> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UserFactsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _factKeyMeta = const VerificationMeta(
    'factKey',
  );
  @override
  late final GeneratedColumn<String> factKey = GeneratedColumn<String>(
    'fact_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _factValueMeta = const VerificationMeta(
    'factValue',
  );
  @override
  late final GeneratedColumn<String> factValue = GeneratedColumn<String>(
    'fact_value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _confidenceMeta = const VerificationMeta(
    'confidence',
  );
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
    'confidence',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.85),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('active'),
  );
  static const VerificationMeta _supersededByMeta = const VerificationMeta(
    'supersededBy',
  );
  @override
  late final GeneratedColumn<String> supersededBy = GeneratedColumn<String>(
    'superseded_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceConversationIdMeta =
      const VerificationMeta('sourceConversationId');
  @override
  late final GeneratedColumn<String> sourceConversationId =
      GeneratedColumn<String>(
        'source_conversation_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    category,
    factKey,
    factValue,
    confidence,
    status,
    supersededBy,
    sourceConversationId,
    pinned,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'user_facts';
  @override
  VerificationContext validateIntegrity(
    Insertable<UserFact> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('fact_key')) {
      context.handle(
        _factKeyMeta,
        factKey.isAcceptableOrUnknown(data['fact_key']!, _factKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_factKeyMeta);
    }
    if (data.containsKey('fact_value')) {
      context.handle(
        _factValueMeta,
        factValue.isAcceptableOrUnknown(data['fact_value']!, _factValueMeta),
      );
    } else if (isInserting) {
      context.missing(_factValueMeta);
    }
    if (data.containsKey('confidence')) {
      context.handle(
        _confidenceMeta,
        confidence.isAcceptableOrUnknown(data['confidence']!, _confidenceMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('superseded_by')) {
      context.handle(
        _supersededByMeta,
        supersededBy.isAcceptableOrUnknown(
          data['superseded_by']!,
          _supersededByMeta,
        ),
      );
    }
    if (data.containsKey('source_conversation_id')) {
      context.handle(
        _sourceConversationIdMeta,
        sourceConversationId.isAcceptableOrUnknown(
          data['source_conversation_id']!,
          _sourceConversationIdMeta,
        ),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UserFact map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UserFact(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      factKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fact_key'],
      )!,
      factValue: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fact_value'],
      )!,
      confidence: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}confidence'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      supersededBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}superseded_by'],
      ),
      sourceConversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_conversation_id'],
      ),
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $UserFactsTable createAlias(String alias) {
    return $UserFactsTable(attachedDatabase, alias);
  }
}

class UserFact extends DataClass implements Insertable<UserFact> {
  final String id;
  final String category;
  final String factKey;
  final String factValue;
  final double confidence;
  final String status;
  final String? supersededBy;
  final String? sourceConversationId;
  final bool pinned;
  final DateTime updatedAt;
  const UserFact({
    required this.id,
    required this.category,
    required this.factKey,
    required this.factValue,
    required this.confidence,
    required this.status,
    this.supersededBy,
    this.sourceConversationId,
    required this.pinned,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category'] = Variable<String>(category);
    map['fact_key'] = Variable<String>(factKey);
    map['fact_value'] = Variable<String>(factValue);
    map['confidence'] = Variable<double>(confidence);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || supersededBy != null) {
      map['superseded_by'] = Variable<String>(supersededBy);
    }
    if (!nullToAbsent || sourceConversationId != null) {
      map['source_conversation_id'] = Variable<String>(sourceConversationId);
    }
    map['pinned'] = Variable<bool>(pinned);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  UserFactsCompanion toCompanion(bool nullToAbsent) {
    return UserFactsCompanion(
      id: Value(id),
      category: Value(category),
      factKey: Value(factKey),
      factValue: Value(factValue),
      confidence: Value(confidence),
      status: Value(status),
      supersededBy: supersededBy == null && nullToAbsent
          ? const Value.absent()
          : Value(supersededBy),
      sourceConversationId: sourceConversationId == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceConversationId),
      pinned: Value(pinned),
      updatedAt: Value(updatedAt),
    );
  }

  factory UserFact.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UserFact(
      id: serializer.fromJson<String>(json['id']),
      category: serializer.fromJson<String>(json['category']),
      factKey: serializer.fromJson<String>(json['factKey']),
      factValue: serializer.fromJson<String>(json['factValue']),
      confidence: serializer.fromJson<double>(json['confidence']),
      status: serializer.fromJson<String>(json['status']),
      supersededBy: serializer.fromJson<String?>(json['supersededBy']),
      sourceConversationId: serializer.fromJson<String?>(
        json['sourceConversationId'],
      ),
      pinned: serializer.fromJson<bool>(json['pinned']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'category': serializer.toJson<String>(category),
      'factKey': serializer.toJson<String>(factKey),
      'factValue': serializer.toJson<String>(factValue),
      'confidence': serializer.toJson<double>(confidence),
      'status': serializer.toJson<String>(status),
      'supersededBy': serializer.toJson<String?>(supersededBy),
      'sourceConversationId': serializer.toJson<String?>(sourceConversationId),
      'pinned': serializer.toJson<bool>(pinned),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  UserFact copyWith({
    String? id,
    String? category,
    String? factKey,
    String? factValue,
    double? confidence,
    String? status,
    Value<String?> supersededBy = const Value.absent(),
    Value<String?> sourceConversationId = const Value.absent(),
    bool? pinned,
    DateTime? updatedAt,
  }) => UserFact(
    id: id ?? this.id,
    category: category ?? this.category,
    factKey: factKey ?? this.factKey,
    factValue: factValue ?? this.factValue,
    confidence: confidence ?? this.confidence,
    status: status ?? this.status,
    supersededBy: supersededBy.present ? supersededBy.value : this.supersededBy,
    sourceConversationId: sourceConversationId.present
        ? sourceConversationId.value
        : this.sourceConversationId,
    pinned: pinned ?? this.pinned,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  UserFact copyWithCompanion(UserFactsCompanion data) {
    return UserFact(
      id: data.id.present ? data.id.value : this.id,
      category: data.category.present ? data.category.value : this.category,
      factKey: data.factKey.present ? data.factKey.value : this.factKey,
      factValue: data.factValue.present ? data.factValue.value : this.factValue,
      confidence: data.confidence.present
          ? data.confidence.value
          : this.confidence,
      status: data.status.present ? data.status.value : this.status,
      supersededBy: data.supersededBy.present
          ? data.supersededBy.value
          : this.supersededBy,
      sourceConversationId: data.sourceConversationId.present
          ? data.sourceConversationId.value
          : this.sourceConversationId,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UserFact(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('factKey: $factKey, ')
          ..write('factValue: $factValue, ')
          ..write('confidence: $confidence, ')
          ..write('status: $status, ')
          ..write('supersededBy: $supersededBy, ')
          ..write('sourceConversationId: $sourceConversationId, ')
          ..write('pinned: $pinned, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    category,
    factKey,
    factValue,
    confidence,
    status,
    supersededBy,
    sourceConversationId,
    pinned,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UserFact &&
          other.id == this.id &&
          other.category == this.category &&
          other.factKey == this.factKey &&
          other.factValue == this.factValue &&
          other.confidence == this.confidence &&
          other.status == this.status &&
          other.supersededBy == this.supersededBy &&
          other.sourceConversationId == this.sourceConversationId &&
          other.pinned == this.pinned &&
          other.updatedAt == this.updatedAt);
}

class UserFactsCompanion extends UpdateCompanion<UserFact> {
  final Value<String> id;
  final Value<String> category;
  final Value<String> factKey;
  final Value<String> factValue;
  final Value<double> confidence;
  final Value<String> status;
  final Value<String?> supersededBy;
  final Value<String?> sourceConversationId;
  final Value<bool> pinned;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const UserFactsCompanion({
    this.id = const Value.absent(),
    this.category = const Value.absent(),
    this.factKey = const Value.absent(),
    this.factValue = const Value.absent(),
    this.confidence = const Value.absent(),
    this.status = const Value.absent(),
    this.supersededBy = const Value.absent(),
    this.sourceConversationId = const Value.absent(),
    this.pinned = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UserFactsCompanion.insert({
    required String id,
    required String category,
    required String factKey,
    required String factValue,
    this.confidence = const Value.absent(),
    this.status = const Value.absent(),
    this.supersededBy = const Value.absent(),
    this.sourceConversationId = const Value.absent(),
    this.pinned = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       category = Value(category),
       factKey = Value(factKey),
       factValue = Value(factValue),
       updatedAt = Value(updatedAt);
  static Insertable<UserFact> custom({
    Expression<String>? id,
    Expression<String>? category,
    Expression<String>? factKey,
    Expression<String>? factValue,
    Expression<double>? confidence,
    Expression<String>? status,
    Expression<String>? supersededBy,
    Expression<String>? sourceConversationId,
    Expression<bool>? pinned,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (category != null) 'category': category,
      if (factKey != null) 'fact_key': factKey,
      if (factValue != null) 'fact_value': factValue,
      if (confidence != null) 'confidence': confidence,
      if (status != null) 'status': status,
      if (supersededBy != null) 'superseded_by': supersededBy,
      if (sourceConversationId != null)
        'source_conversation_id': sourceConversationId,
      if (pinned != null) 'pinned': pinned,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UserFactsCompanion copyWith({
    Value<String>? id,
    Value<String>? category,
    Value<String>? factKey,
    Value<String>? factValue,
    Value<double>? confidence,
    Value<String>? status,
    Value<String?>? supersededBy,
    Value<String?>? sourceConversationId,
    Value<bool>? pinned,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return UserFactsCompanion(
      id: id ?? this.id,
      category: category ?? this.category,
      factKey: factKey ?? this.factKey,
      factValue: factValue ?? this.factValue,
      confidence: confidence ?? this.confidence,
      status: status ?? this.status,
      supersededBy: supersededBy ?? this.supersededBy,
      sourceConversationId: sourceConversationId ?? this.sourceConversationId,
      pinned: pinned ?? this.pinned,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (factKey.present) {
      map['fact_key'] = Variable<String>(factKey.value);
    }
    if (factValue.present) {
      map['fact_value'] = Variable<String>(factValue.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (supersededBy.present) {
      map['superseded_by'] = Variable<String>(supersededBy.value);
    }
    if (sourceConversationId.present) {
      map['source_conversation_id'] = Variable<String>(
        sourceConversationId.value,
      );
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UserFactsCompanion(')
          ..write('id: $id, ')
          ..write('category: $category, ')
          ..write('factKey: $factKey, ')
          ..write('factValue: $factValue, ')
          ..write('confidence: $confidence, ')
          ..write('status: $status, ')
          ..write('supersededBy: $supersededBy, ')
          ..write('sourceConversationId: $sourceConversationId, ')
          ..write('pinned: $pinned, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EpisodicMemoriesTable extends EpisodicMemories
    with TableInfo<$EpisodicMemoriesTable, EpisodicMemory> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EpisodicMemoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conversationIdMeta = const VerificationMeta(
    'conversationId',
  );
  @override
  late final GeneratedColumn<String> conversationId = GeneratedColumn<String>(
    'conversation_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _summaryMeta = const VerificationMeta(
    'summary',
  );
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
    'summary',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _keywordsMeta = const VerificationMeta(
    'keywords',
  );
  @override
  late final GeneratedColumn<String> keywords = GeneratedColumn<String>(
    'keywords',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _entitiesMeta = const VerificationMeta(
    'entities',
  );
  @override
  late final GeneratedColumn<String> entities = GeneratedColumn<String>(
    'entities',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _emotionTagMeta = const VerificationMeta(
    'emotionTag',
  );
  @override
  late final GeneratedColumn<String> emotionTag = GeneratedColumn<String>(
    'emotion_tag',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _embeddingBytesMeta = const VerificationMeta(
    'embeddingBytes',
  );
  @override
  late final GeneratedColumn<Uint8List> embeddingBytes =
      GeneratedColumn<Uint8List>(
        'embedding_bytes',
        aliasedName,
        true,
        type: DriftSqlType.blob,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _embeddingDimMeta = const VerificationMeta(
    'embeddingDim',
  );
  @override
  late final GeneratedColumn<int> embeddingDim = GeneratedColumn<int>(
    'embedding_dim',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    conversationId,
    dateKey,
    summary,
    keywords,
    entities,
    emotionTag,
    embeddingBytes,
    embeddingDim,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'episodic_memories';
  @override
  VerificationContext validateIntegrity(
    Insertable<EpisodicMemory> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
        _conversationIdMeta,
        conversationId.isAcceptableOrUnknown(
          data['conversation_id']!,
          _conversationIdMeta,
        ),
      );
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('summary')) {
      context.handle(
        _summaryMeta,
        summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta),
      );
    } else if (isInserting) {
      context.missing(_summaryMeta);
    }
    if (data.containsKey('keywords')) {
      context.handle(
        _keywordsMeta,
        keywords.isAcceptableOrUnknown(data['keywords']!, _keywordsMeta),
      );
    }
    if (data.containsKey('entities')) {
      context.handle(
        _entitiesMeta,
        entities.isAcceptableOrUnknown(data['entities']!, _entitiesMeta),
      );
    }
    if (data.containsKey('emotion_tag')) {
      context.handle(
        _emotionTagMeta,
        emotionTag.isAcceptableOrUnknown(data['emotion_tag']!, _emotionTagMeta),
      );
    }
    if (data.containsKey('embedding_bytes')) {
      context.handle(
        _embeddingBytesMeta,
        embeddingBytes.isAcceptableOrUnknown(
          data['embedding_bytes']!,
          _embeddingBytesMeta,
        ),
      );
    }
    if (data.containsKey('embedding_dim')) {
      context.handle(
        _embeddingDimMeta,
        embeddingDim.isAcceptableOrUnknown(
          data['embedding_dim']!,
          _embeddingDimMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EpisodicMemory map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EpisodicMemory(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      conversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversation_id'],
      ),
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      summary: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}summary'],
      )!,
      keywords: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}keywords'],
      )!,
      entities: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entities'],
      )!,
      emotionTag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}emotion_tag'],
      )!,
      embeddingBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}embedding_bytes'],
      ),
      embeddingDim: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}embedding_dim'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $EpisodicMemoriesTable createAlias(String alias) {
    return $EpisodicMemoriesTable(attachedDatabase, alias);
  }
}

class EpisodicMemory extends DataClass implements Insertable<EpisodicMemory> {
  final String id;
  final String? conversationId;
  final String dateKey;
  final String summary;
  final String keywords;
  final String entities;
  final String emotionTag;
  final Uint8List? embeddingBytes;
  final int embeddingDim;
  final DateTime createdAt;
  const EpisodicMemory({
    required this.id,
    this.conversationId,
    required this.dateKey,
    required this.summary,
    required this.keywords,
    required this.entities,
    required this.emotionTag,
    this.embeddingBytes,
    required this.embeddingDim,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || conversationId != null) {
      map['conversation_id'] = Variable<String>(conversationId);
    }
    map['date_key'] = Variable<String>(dateKey);
    map['summary'] = Variable<String>(summary);
    map['keywords'] = Variable<String>(keywords);
    map['entities'] = Variable<String>(entities);
    map['emotion_tag'] = Variable<String>(emotionTag);
    if (!nullToAbsent || embeddingBytes != null) {
      map['embedding_bytes'] = Variable<Uint8List>(embeddingBytes);
    }
    map['embedding_dim'] = Variable<int>(embeddingDim);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  EpisodicMemoriesCompanion toCompanion(bool nullToAbsent) {
    return EpisodicMemoriesCompanion(
      id: Value(id),
      conversationId: conversationId == null && nullToAbsent
          ? const Value.absent()
          : Value(conversationId),
      dateKey: Value(dateKey),
      summary: Value(summary),
      keywords: Value(keywords),
      entities: Value(entities),
      emotionTag: Value(emotionTag),
      embeddingBytes: embeddingBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(embeddingBytes),
      embeddingDim: Value(embeddingDim),
      createdAt: Value(createdAt),
    );
  }

  factory EpisodicMemory.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EpisodicMemory(
      id: serializer.fromJson<String>(json['id']),
      conversationId: serializer.fromJson<String?>(json['conversationId']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      summary: serializer.fromJson<String>(json['summary']),
      keywords: serializer.fromJson<String>(json['keywords']),
      entities: serializer.fromJson<String>(json['entities']),
      emotionTag: serializer.fromJson<String>(json['emotionTag']),
      embeddingBytes: serializer.fromJson<Uint8List?>(json['embeddingBytes']),
      embeddingDim: serializer.fromJson<int>(json['embeddingDim']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'conversationId': serializer.toJson<String?>(conversationId),
      'dateKey': serializer.toJson<String>(dateKey),
      'summary': serializer.toJson<String>(summary),
      'keywords': serializer.toJson<String>(keywords),
      'entities': serializer.toJson<String>(entities),
      'emotionTag': serializer.toJson<String>(emotionTag),
      'embeddingBytes': serializer.toJson<Uint8List?>(embeddingBytes),
      'embeddingDim': serializer.toJson<int>(embeddingDim),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  EpisodicMemory copyWith({
    String? id,
    Value<String?> conversationId = const Value.absent(),
    String? dateKey,
    String? summary,
    String? keywords,
    String? entities,
    String? emotionTag,
    Value<Uint8List?> embeddingBytes = const Value.absent(),
    int? embeddingDim,
    DateTime? createdAt,
  }) => EpisodicMemory(
    id: id ?? this.id,
    conversationId: conversationId.present
        ? conversationId.value
        : this.conversationId,
    dateKey: dateKey ?? this.dateKey,
    summary: summary ?? this.summary,
    keywords: keywords ?? this.keywords,
    entities: entities ?? this.entities,
    emotionTag: emotionTag ?? this.emotionTag,
    embeddingBytes: embeddingBytes.present
        ? embeddingBytes.value
        : this.embeddingBytes,
    embeddingDim: embeddingDim ?? this.embeddingDim,
    createdAt: createdAt ?? this.createdAt,
  );
  EpisodicMemory copyWithCompanion(EpisodicMemoriesCompanion data) {
    return EpisodicMemory(
      id: data.id.present ? data.id.value : this.id,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      summary: data.summary.present ? data.summary.value : this.summary,
      keywords: data.keywords.present ? data.keywords.value : this.keywords,
      entities: data.entities.present ? data.entities.value : this.entities,
      emotionTag: data.emotionTag.present
          ? data.emotionTag.value
          : this.emotionTag,
      embeddingBytes: data.embeddingBytes.present
          ? data.embeddingBytes.value
          : this.embeddingBytes,
      embeddingDim: data.embeddingDim.present
          ? data.embeddingDim.value
          : this.embeddingDim,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EpisodicMemory(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('dateKey: $dateKey, ')
          ..write('summary: $summary, ')
          ..write('keywords: $keywords, ')
          ..write('entities: $entities, ')
          ..write('emotionTag: $emotionTag, ')
          ..write('embeddingBytes: $embeddingBytes, ')
          ..write('embeddingDim: $embeddingDim, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    conversationId,
    dateKey,
    summary,
    keywords,
    entities,
    emotionTag,
    $driftBlobEquality.hash(embeddingBytes),
    embeddingDim,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EpisodicMemory &&
          other.id == this.id &&
          other.conversationId == this.conversationId &&
          other.dateKey == this.dateKey &&
          other.summary == this.summary &&
          other.keywords == this.keywords &&
          other.entities == this.entities &&
          other.emotionTag == this.emotionTag &&
          $driftBlobEquality.equals(
            other.embeddingBytes,
            this.embeddingBytes,
          ) &&
          other.embeddingDim == this.embeddingDim &&
          other.createdAt == this.createdAt);
}

class EpisodicMemoriesCompanion extends UpdateCompanion<EpisodicMemory> {
  final Value<String> id;
  final Value<String?> conversationId;
  final Value<String> dateKey;
  final Value<String> summary;
  final Value<String> keywords;
  final Value<String> entities;
  final Value<String> emotionTag;
  final Value<Uint8List?> embeddingBytes;
  final Value<int> embeddingDim;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const EpisodicMemoriesCompanion({
    this.id = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.summary = const Value.absent(),
    this.keywords = const Value.absent(),
    this.entities = const Value.absent(),
    this.emotionTag = const Value.absent(),
    this.embeddingBytes = const Value.absent(),
    this.embeddingDim = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EpisodicMemoriesCompanion.insert({
    required String id,
    this.conversationId = const Value.absent(),
    required String dateKey,
    required String summary,
    this.keywords = const Value.absent(),
    this.entities = const Value.absent(),
    this.emotionTag = const Value.absent(),
    this.embeddingBytes = const Value.absent(),
    this.embeddingDim = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dateKey = Value(dateKey),
       summary = Value(summary),
       createdAt = Value(createdAt);
  static Insertable<EpisodicMemory> custom({
    Expression<String>? id,
    Expression<String>? conversationId,
    Expression<String>? dateKey,
    Expression<String>? summary,
    Expression<String>? keywords,
    Expression<String>? entities,
    Expression<String>? emotionTag,
    Expression<Uint8List>? embeddingBytes,
    Expression<int>? embeddingDim,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (conversationId != null) 'conversation_id': conversationId,
      if (dateKey != null) 'date_key': dateKey,
      if (summary != null) 'summary': summary,
      if (keywords != null) 'keywords': keywords,
      if (entities != null) 'entities': entities,
      if (emotionTag != null) 'emotion_tag': emotionTag,
      if (embeddingBytes != null) 'embedding_bytes': embeddingBytes,
      if (embeddingDim != null) 'embedding_dim': embeddingDim,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EpisodicMemoriesCompanion copyWith({
    Value<String>? id,
    Value<String?>? conversationId,
    Value<String>? dateKey,
    Value<String>? summary,
    Value<String>? keywords,
    Value<String>? entities,
    Value<String>? emotionTag,
    Value<Uint8List?>? embeddingBytes,
    Value<int>? embeddingDim,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return EpisodicMemoriesCompanion(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      dateKey: dateKey ?? this.dateKey,
      summary: summary ?? this.summary,
      keywords: keywords ?? this.keywords,
      entities: entities ?? this.entities,
      emotionTag: emotionTag ?? this.emotionTag,
      embeddingBytes: embeddingBytes ?? this.embeddingBytes,
      embeddingDim: embeddingDim ?? this.embeddingDim,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<String>(conversationId.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (keywords.present) {
      map['keywords'] = Variable<String>(keywords.value);
    }
    if (entities.present) {
      map['entities'] = Variable<String>(entities.value);
    }
    if (emotionTag.present) {
      map['emotion_tag'] = Variable<String>(emotionTag.value);
    }
    if (embeddingBytes.present) {
      map['embedding_bytes'] = Variable<Uint8List>(embeddingBytes.value);
    }
    if (embeddingDim.present) {
      map['embedding_dim'] = Variable<int>(embeddingDim.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EpisodicMemoriesCompanion(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('dateKey: $dateKey, ')
          ..write('summary: $summary, ')
          ..write('keywords: $keywords, ')
          ..write('entities: $entities, ')
          ..write('emotionTag: $emotionTag, ')
          ..write('embeddingBytes: $embeddingBytes, ')
          ..write('embeddingDim: $embeddingDim, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScrapbookMomentsTable extends ScrapbookMoments
    with TableInfo<$ScrapbookMomentsTable, ScrapbookMoment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScrapbookMomentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _captionMeta = const VerificationMeta(
    'caption',
  );
  @override
  late final GeneratedColumn<String> caption = GeneratedColumn<String>(
    'caption',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quoteMeta = const VerificationMeta('quote');
  @override
  late final GeneratedColumn<String> quote = GeneratedColumn<String>(
    'quote',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _moodTagMeta = const VerificationMeta(
    'moodTag',
  );
  @override
  late final GeneratedColumn<String> moodTag = GeneratedColumn<String>(
    'mood_tag',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('微光时刻'),
  );
  static const VerificationMeta _imagePathMeta = const VerificationMeta(
    'imagePath',
  );
  @override
  late final GeneratedColumn<String> imagePath = GeneratedColumn<String>(
    'image_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _imageBase64ThumbMeta = const VerificationMeta(
    'imageBase64Thumb',
  );
  @override
  late final GeneratedColumn<String> imageBase64Thumb = GeneratedColumn<String>(
    'image_base64_thumb',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dateKey,
    caption,
    quote,
    moodTag,
    imagePath,
    imageBase64Thumb,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scrapbook_moments';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScrapbookMoment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('caption')) {
      context.handle(
        _captionMeta,
        caption.isAcceptableOrUnknown(data['caption']!, _captionMeta),
      );
    } else if (isInserting) {
      context.missing(_captionMeta);
    }
    if (data.containsKey('quote')) {
      context.handle(
        _quoteMeta,
        quote.isAcceptableOrUnknown(data['quote']!, _quoteMeta),
      );
    }
    if (data.containsKey('mood_tag')) {
      context.handle(
        _moodTagMeta,
        moodTag.isAcceptableOrUnknown(data['mood_tag']!, _moodTagMeta),
      );
    }
    if (data.containsKey('image_path')) {
      context.handle(
        _imagePathMeta,
        imagePath.isAcceptableOrUnknown(data['image_path']!, _imagePathMeta),
      );
    }
    if (data.containsKey('image_base64_thumb')) {
      context.handle(
        _imageBase64ThumbMeta,
        imageBase64Thumb.isAcceptableOrUnknown(
          data['image_base64_thumb']!,
          _imageBase64ThumbMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScrapbookMoment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScrapbookMoment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      caption: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}caption'],
      )!,
      quote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote'],
      )!,
      moodTag: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mood_tag'],
      )!,
      imagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_path'],
      ),
      imageBase64Thumb: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}image_base64_thumb'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ScrapbookMomentsTable createAlias(String alias) {
    return $ScrapbookMomentsTable(attachedDatabase, alias);
  }
}

class ScrapbookMoment extends DataClass implements Insertable<ScrapbookMoment> {
  final String id;
  final String dateKey;
  final String caption;
  final String quote;
  final String moodTag;
  final String? imagePath;
  final String? imageBase64Thumb;
  final DateTime createdAt;
  const ScrapbookMoment({
    required this.id,
    required this.dateKey,
    required this.caption,
    required this.quote,
    required this.moodTag,
    this.imagePath,
    this.imageBase64Thumb,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date_key'] = Variable<String>(dateKey);
    map['caption'] = Variable<String>(caption);
    map['quote'] = Variable<String>(quote);
    map['mood_tag'] = Variable<String>(moodTag);
    if (!nullToAbsent || imagePath != null) {
      map['image_path'] = Variable<String>(imagePath);
    }
    if (!nullToAbsent || imageBase64Thumb != null) {
      map['image_base64_thumb'] = Variable<String>(imageBase64Thumb);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ScrapbookMomentsCompanion toCompanion(bool nullToAbsent) {
    return ScrapbookMomentsCompanion(
      id: Value(id),
      dateKey: Value(dateKey),
      caption: Value(caption),
      quote: Value(quote),
      moodTag: Value(moodTag),
      imagePath: imagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(imagePath),
      imageBase64Thumb: imageBase64Thumb == null && nullToAbsent
          ? const Value.absent()
          : Value(imageBase64Thumb),
      createdAt: Value(createdAt),
    );
  }

  factory ScrapbookMoment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScrapbookMoment(
      id: serializer.fromJson<String>(json['id']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      caption: serializer.fromJson<String>(json['caption']),
      quote: serializer.fromJson<String>(json['quote']),
      moodTag: serializer.fromJson<String>(json['moodTag']),
      imagePath: serializer.fromJson<String?>(json['imagePath']),
      imageBase64Thumb: serializer.fromJson<String?>(json['imageBase64Thumb']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dateKey': serializer.toJson<String>(dateKey),
      'caption': serializer.toJson<String>(caption),
      'quote': serializer.toJson<String>(quote),
      'moodTag': serializer.toJson<String>(moodTag),
      'imagePath': serializer.toJson<String?>(imagePath),
      'imageBase64Thumb': serializer.toJson<String?>(imageBase64Thumb),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  ScrapbookMoment copyWith({
    String? id,
    String? dateKey,
    String? caption,
    String? quote,
    String? moodTag,
    Value<String?> imagePath = const Value.absent(),
    Value<String?> imageBase64Thumb = const Value.absent(),
    DateTime? createdAt,
  }) => ScrapbookMoment(
    id: id ?? this.id,
    dateKey: dateKey ?? this.dateKey,
    caption: caption ?? this.caption,
    quote: quote ?? this.quote,
    moodTag: moodTag ?? this.moodTag,
    imagePath: imagePath.present ? imagePath.value : this.imagePath,
    imageBase64Thumb: imageBase64Thumb.present
        ? imageBase64Thumb.value
        : this.imageBase64Thumb,
    createdAt: createdAt ?? this.createdAt,
  );
  ScrapbookMoment copyWithCompanion(ScrapbookMomentsCompanion data) {
    return ScrapbookMoment(
      id: data.id.present ? data.id.value : this.id,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      caption: data.caption.present ? data.caption.value : this.caption,
      quote: data.quote.present ? data.quote.value : this.quote,
      moodTag: data.moodTag.present ? data.moodTag.value : this.moodTag,
      imagePath: data.imagePath.present ? data.imagePath.value : this.imagePath,
      imageBase64Thumb: data.imageBase64Thumb.present
          ? data.imageBase64Thumb.value
          : this.imageBase64Thumb,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScrapbookMoment(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('caption: $caption, ')
          ..write('quote: $quote, ')
          ..write('moodTag: $moodTag, ')
          ..write('imagePath: $imagePath, ')
          ..write('imageBase64Thumb: $imageBase64Thumb, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dateKey,
    caption,
    quote,
    moodTag,
    imagePath,
    imageBase64Thumb,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScrapbookMoment &&
          other.id == this.id &&
          other.dateKey == this.dateKey &&
          other.caption == this.caption &&
          other.quote == this.quote &&
          other.moodTag == this.moodTag &&
          other.imagePath == this.imagePath &&
          other.imageBase64Thumb == this.imageBase64Thumb &&
          other.createdAt == this.createdAt);
}

class ScrapbookMomentsCompanion extends UpdateCompanion<ScrapbookMoment> {
  final Value<String> id;
  final Value<String> dateKey;
  final Value<String> caption;
  final Value<String> quote;
  final Value<String> moodTag;
  final Value<String?> imagePath;
  final Value<String?> imageBase64Thumb;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const ScrapbookMomentsCompanion({
    this.id = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.caption = const Value.absent(),
    this.quote = const Value.absent(),
    this.moodTag = const Value.absent(),
    this.imagePath = const Value.absent(),
    this.imageBase64Thumb = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScrapbookMomentsCompanion.insert({
    required String id,
    required String dateKey,
    required String caption,
    this.quote = const Value.absent(),
    this.moodTag = const Value.absent(),
    this.imagePath = const Value.absent(),
    this.imageBase64Thumb = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dateKey = Value(dateKey),
       caption = Value(caption),
       createdAt = Value(createdAt);
  static Insertable<ScrapbookMoment> custom({
    Expression<String>? id,
    Expression<String>? dateKey,
    Expression<String>? caption,
    Expression<String>? quote,
    Expression<String>? moodTag,
    Expression<String>? imagePath,
    Expression<String>? imageBase64Thumb,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dateKey != null) 'date_key': dateKey,
      if (caption != null) 'caption': caption,
      if (quote != null) 'quote': quote,
      if (moodTag != null) 'mood_tag': moodTag,
      if (imagePath != null) 'image_path': imagePath,
      if (imageBase64Thumb != null) 'image_base64_thumb': imageBase64Thumb,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScrapbookMomentsCompanion copyWith({
    Value<String>? id,
    Value<String>? dateKey,
    Value<String>? caption,
    Value<String>? quote,
    Value<String>? moodTag,
    Value<String?>? imagePath,
    Value<String?>? imageBase64Thumb,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return ScrapbookMomentsCompanion(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      caption: caption ?? this.caption,
      quote: quote ?? this.quote,
      moodTag: moodTag ?? this.moodTag,
      imagePath: imagePath ?? this.imagePath,
      imageBase64Thumb: imageBase64Thumb ?? this.imageBase64Thumb,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (caption.present) {
      map['caption'] = Variable<String>(caption.value);
    }
    if (quote.present) {
      map['quote'] = Variable<String>(quote.value);
    }
    if (moodTag.present) {
      map['mood_tag'] = Variable<String>(moodTag.value);
    }
    if (imagePath.present) {
      map['image_path'] = Variable<String>(imagePath.value);
    }
    if (imageBase64Thumb.present) {
      map['image_base64_thumb'] = Variable<String>(imageBase64Thumb.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScrapbookMomentsCompanion(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('caption: $caption, ')
          ..write('quote: $quote, ')
          ..write('moodTag: $moodTag, ')
          ..write('imagePath: $imagePath, ')
          ..write('imageBase64Thumb: $imageBase64Thumb, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $EnergyLogsTable extends EnergyLogs
    with TableInfo<$EnergyLogsTable, EnergyLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $EnergyLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<int> level = GeneratedColumn<int>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _moodNoteMeta = const VerificationMeta(
    'moodNote',
  );
  @override
  late final GeneratedColumn<String> moodNote = GeneratedColumn<String>(
    'mood_note',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _recordedAtMeta = const VerificationMeta(
    'recordedAt',
  );
  @override
  late final GeneratedColumn<DateTime> recordedAt = GeneratedColumn<DateTime>(
    'recorded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dateKey,
    level,
    moodNote,
    recordedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'energy_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<EnergyLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    } else if (isInserting) {
      context.missing(_levelMeta);
    }
    if (data.containsKey('mood_note')) {
      context.handle(
        _moodNoteMeta,
        moodNote.isAcceptableOrUnknown(data['mood_note']!, _moodNoteMeta),
      );
    }
    if (data.containsKey('recorded_at')) {
      context.handle(
        _recordedAtMeta,
        recordedAt.isAcceptableOrUnknown(data['recorded_at']!, _recordedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_recordedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  EnergyLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return EnergyLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}level'],
      )!,
      moodNote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mood_note'],
      )!,
      recordedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}recorded_at'],
      )!,
    );
  }

  @override
  $EnergyLogsTable createAlias(String alias) {
    return $EnergyLogsTable(attachedDatabase, alias);
  }
}

class EnergyLog extends DataClass implements Insertable<EnergyLog> {
  final String id;
  final String dateKey;
  final int level;
  final String moodNote;
  final DateTime recordedAt;
  const EnergyLog({
    required this.id,
    required this.dateKey,
    required this.level,
    required this.moodNote,
    required this.recordedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date_key'] = Variable<String>(dateKey);
    map['level'] = Variable<int>(level);
    map['mood_note'] = Variable<String>(moodNote);
    map['recorded_at'] = Variable<DateTime>(recordedAt);
    return map;
  }

  EnergyLogsCompanion toCompanion(bool nullToAbsent) {
    return EnergyLogsCompanion(
      id: Value(id),
      dateKey: Value(dateKey),
      level: Value(level),
      moodNote: Value(moodNote),
      recordedAt: Value(recordedAt),
    );
  }

  factory EnergyLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return EnergyLog(
      id: serializer.fromJson<String>(json['id']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      level: serializer.fromJson<int>(json['level']),
      moodNote: serializer.fromJson<String>(json['moodNote']),
      recordedAt: serializer.fromJson<DateTime>(json['recordedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dateKey': serializer.toJson<String>(dateKey),
      'level': serializer.toJson<int>(level),
      'moodNote': serializer.toJson<String>(moodNote),
      'recordedAt': serializer.toJson<DateTime>(recordedAt),
    };
  }

  EnergyLog copyWith({
    String? id,
    String? dateKey,
    int? level,
    String? moodNote,
    DateTime? recordedAt,
  }) => EnergyLog(
    id: id ?? this.id,
    dateKey: dateKey ?? this.dateKey,
    level: level ?? this.level,
    moodNote: moodNote ?? this.moodNote,
    recordedAt: recordedAt ?? this.recordedAt,
  );
  EnergyLog copyWithCompanion(EnergyLogsCompanion data) {
    return EnergyLog(
      id: data.id.present ? data.id.value : this.id,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      level: data.level.present ? data.level.value : this.level,
      moodNote: data.moodNote.present ? data.moodNote.value : this.moodNote,
      recordedAt: data.recordedAt.present
          ? data.recordedAt.value
          : this.recordedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('EnergyLog(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('level: $level, ')
          ..write('moodNote: $moodNote, ')
          ..write('recordedAt: $recordedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, dateKey, level, moodNote, recordedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is EnergyLog &&
          other.id == this.id &&
          other.dateKey == this.dateKey &&
          other.level == this.level &&
          other.moodNote == this.moodNote &&
          other.recordedAt == this.recordedAt);
}

class EnergyLogsCompanion extends UpdateCompanion<EnergyLog> {
  final Value<String> id;
  final Value<String> dateKey;
  final Value<int> level;
  final Value<String> moodNote;
  final Value<DateTime> recordedAt;
  final Value<int> rowid;
  const EnergyLogsCompanion({
    this.id = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.level = const Value.absent(),
    this.moodNote = const Value.absent(),
    this.recordedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  EnergyLogsCompanion.insert({
    required String id,
    required String dateKey,
    required int level,
    this.moodNote = const Value.absent(),
    required DateTime recordedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dateKey = Value(dateKey),
       level = Value(level),
       recordedAt = Value(recordedAt);
  static Insertable<EnergyLog> custom({
    Expression<String>? id,
    Expression<String>? dateKey,
    Expression<int>? level,
    Expression<String>? moodNote,
    Expression<DateTime>? recordedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dateKey != null) 'date_key': dateKey,
      if (level != null) 'level': level,
      if (moodNote != null) 'mood_note': moodNote,
      if (recordedAt != null) 'recorded_at': recordedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  EnergyLogsCompanion copyWith({
    Value<String>? id,
    Value<String>? dateKey,
    Value<int>? level,
    Value<String>? moodNote,
    Value<DateTime>? recordedAt,
    Value<int>? rowid,
  }) {
    return EnergyLogsCompanion(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      level: level ?? this.level,
      moodNote: moodNote ?? this.moodNote,
      recordedAt: recordedAt ?? this.recordedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (level.present) {
      map['level'] = Variable<int>(level.value);
    }
    if (moodNote.present) {
      map['mood_note'] = Variable<String>(moodNote.value);
    }
    if (recordedAt.present) {
      map['recorded_at'] = Variable<DateTime>(recordedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('EnergyLogsCompanion(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('level: $level, ')
          ..write('moodNote: $moodNote, ')
          ..write('recordedAt: $recordedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScheduleBlocksTable extends ScheduleBlocks
    with TableInfo<$ScheduleBlocksTable, ScheduleBlock> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScheduleBlocksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dateKeyMeta = const VerificationMeta(
    'dateKey',
  );
  @override
  late final GeneratedColumn<String> dateKey = GeneratedColumn<String>(
    'date_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _startAtMeta = const VerificationMeta(
    'startAt',
  );
  @override
  late final GeneratedColumn<DateTime> startAt = GeneratedColumn<DateTime>(
    'start_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMinMeta = const VerificationMeta(
    'durationMin',
  );
  @override
  late final GeneratedColumn<int> durationMin = GeneratedColumn<int>(
    'duration_min',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(30),
  );
  static const VerificationMeta _energyCostMeta = const VerificationMeta(
    'energyCost',
  );
  @override
  late final GeneratedColumn<String> energyCost = GeneratedColumn<String>(
    'energy_cost',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('medium'),
  );
  static const VerificationMeta _flexibilityMeta = const VerificationMeta(
    'flexibility',
  );
  @override
  late final GeneratedColumn<String> flexibility = GeneratedColumn<String>(
    'flexibility',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('flexible'),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('pending'),
  );
  static const VerificationMeta _externalCalendarEventIdMeta =
      const VerificationMeta('externalCalendarEventId');
  @override
  late final GeneratedColumn<String> externalCalendarEventId =
      GeneratedColumn<String>(
        'external_calendar_event_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    dateKey,
    title,
    notes,
    startAt,
    durationMin,
    energyCost,
    flexibility,
    status,
    externalCalendarEventId,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'schedule_blocks';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScheduleBlock> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('date_key')) {
      context.handle(
        _dateKeyMeta,
        dateKey.isAcceptableOrUnknown(data['date_key']!, _dateKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_dateKeyMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('start_at')) {
      context.handle(
        _startAtMeta,
        startAt.isAcceptableOrUnknown(data['start_at']!, _startAtMeta),
      );
    }
    if (data.containsKey('duration_min')) {
      context.handle(
        _durationMinMeta,
        durationMin.isAcceptableOrUnknown(
          data['duration_min']!,
          _durationMinMeta,
        ),
      );
    }
    if (data.containsKey('energy_cost')) {
      context.handle(
        _energyCostMeta,
        energyCost.isAcceptableOrUnknown(data['energy_cost']!, _energyCostMeta),
      );
    }
    if (data.containsKey('flexibility')) {
      context.handle(
        _flexibilityMeta,
        flexibility.isAcceptableOrUnknown(
          data['flexibility']!,
          _flexibilityMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('external_calendar_event_id')) {
      context.handle(
        _externalCalendarEventIdMeta,
        externalCalendarEventId.isAcceptableOrUnknown(
          data['external_calendar_event_id']!,
          _externalCalendarEventIdMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScheduleBlock map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScheduleBlock(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      dateKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}date_key'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      startAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}start_at'],
      ),
      durationMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_min'],
      )!,
      energyCost: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}energy_cost'],
      )!,
      flexibility: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}flexibility'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      externalCalendarEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}external_calendar_event_id'],
      ),
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ScheduleBlocksTable createAlias(String alias) {
    return $ScheduleBlocksTable(attachedDatabase, alias);
  }
}

class ScheduleBlock extends DataClass implements Insertable<ScheduleBlock> {
  final String id;
  final String dateKey;
  final String title;
  final String notes;
  final DateTime? startAt;
  final int durationMin;
  final String energyCost;
  final String flexibility;
  final String status;
  final String? externalCalendarEventId;
  final DateTime updatedAt;
  const ScheduleBlock({
    required this.id,
    required this.dateKey,
    required this.title,
    required this.notes,
    this.startAt,
    required this.durationMin,
    required this.energyCost,
    required this.flexibility,
    required this.status,
    this.externalCalendarEventId,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['date_key'] = Variable<String>(dateKey);
    map['title'] = Variable<String>(title);
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || startAt != null) {
      map['start_at'] = Variable<DateTime>(startAt);
    }
    map['duration_min'] = Variable<int>(durationMin);
    map['energy_cost'] = Variable<String>(energyCost);
    map['flexibility'] = Variable<String>(flexibility);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || externalCalendarEventId != null) {
      map['external_calendar_event_id'] = Variable<String>(
        externalCalendarEventId,
      );
    }
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ScheduleBlocksCompanion toCompanion(bool nullToAbsent) {
    return ScheduleBlocksCompanion(
      id: Value(id),
      dateKey: Value(dateKey),
      title: Value(title),
      notes: Value(notes),
      startAt: startAt == null && nullToAbsent
          ? const Value.absent()
          : Value(startAt),
      durationMin: Value(durationMin),
      energyCost: Value(energyCost),
      flexibility: Value(flexibility),
      status: Value(status),
      externalCalendarEventId: externalCalendarEventId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalCalendarEventId),
      updatedAt: Value(updatedAt),
    );
  }

  factory ScheduleBlock.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScheduleBlock(
      id: serializer.fromJson<String>(json['id']),
      dateKey: serializer.fromJson<String>(json['dateKey']),
      title: serializer.fromJson<String>(json['title']),
      notes: serializer.fromJson<String>(json['notes']),
      startAt: serializer.fromJson<DateTime?>(json['startAt']),
      durationMin: serializer.fromJson<int>(json['durationMin']),
      energyCost: serializer.fromJson<String>(json['energyCost']),
      flexibility: serializer.fromJson<String>(json['flexibility']),
      status: serializer.fromJson<String>(json['status']),
      externalCalendarEventId: serializer.fromJson<String?>(
        json['externalCalendarEventId'],
      ),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'dateKey': serializer.toJson<String>(dateKey),
      'title': serializer.toJson<String>(title),
      'notes': serializer.toJson<String>(notes),
      'startAt': serializer.toJson<DateTime?>(startAt),
      'durationMin': serializer.toJson<int>(durationMin),
      'energyCost': serializer.toJson<String>(energyCost),
      'flexibility': serializer.toJson<String>(flexibility),
      'status': serializer.toJson<String>(status),
      'externalCalendarEventId': serializer.toJson<String?>(
        externalCalendarEventId,
      ),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  ScheduleBlock copyWith({
    String? id,
    String? dateKey,
    String? title,
    String? notes,
    Value<DateTime?> startAt = const Value.absent(),
    int? durationMin,
    String? energyCost,
    String? flexibility,
    String? status,
    Value<String?> externalCalendarEventId = const Value.absent(),
    DateTime? updatedAt,
  }) => ScheduleBlock(
    id: id ?? this.id,
    dateKey: dateKey ?? this.dateKey,
    title: title ?? this.title,
    notes: notes ?? this.notes,
    startAt: startAt.present ? startAt.value : this.startAt,
    durationMin: durationMin ?? this.durationMin,
    energyCost: energyCost ?? this.energyCost,
    flexibility: flexibility ?? this.flexibility,
    status: status ?? this.status,
    externalCalendarEventId: externalCalendarEventId.present
        ? externalCalendarEventId.value
        : this.externalCalendarEventId,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  ScheduleBlock copyWithCompanion(ScheduleBlocksCompanion data) {
    return ScheduleBlock(
      id: data.id.present ? data.id.value : this.id,
      dateKey: data.dateKey.present ? data.dateKey.value : this.dateKey,
      title: data.title.present ? data.title.value : this.title,
      notes: data.notes.present ? data.notes.value : this.notes,
      startAt: data.startAt.present ? data.startAt.value : this.startAt,
      durationMin: data.durationMin.present
          ? data.durationMin.value
          : this.durationMin,
      energyCost: data.energyCost.present
          ? data.energyCost.value
          : this.energyCost,
      flexibility: data.flexibility.present
          ? data.flexibility.value
          : this.flexibility,
      status: data.status.present ? data.status.value : this.status,
      externalCalendarEventId: data.externalCalendarEventId.present
          ? data.externalCalendarEventId.value
          : this.externalCalendarEventId,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleBlock(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('startAt: $startAt, ')
          ..write('durationMin: $durationMin, ')
          ..write('energyCost: $energyCost, ')
          ..write('flexibility: $flexibility, ')
          ..write('status: $status, ')
          ..write('externalCalendarEventId: $externalCalendarEventId, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    dateKey,
    title,
    notes,
    startAt,
    durationMin,
    energyCost,
    flexibility,
    status,
    externalCalendarEventId,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScheduleBlock &&
          other.id == this.id &&
          other.dateKey == this.dateKey &&
          other.title == this.title &&
          other.notes == this.notes &&
          other.startAt == this.startAt &&
          other.durationMin == this.durationMin &&
          other.energyCost == this.energyCost &&
          other.flexibility == this.flexibility &&
          other.status == this.status &&
          other.externalCalendarEventId == this.externalCalendarEventId &&
          other.updatedAt == this.updatedAt);
}

class ScheduleBlocksCompanion extends UpdateCompanion<ScheduleBlock> {
  final Value<String> id;
  final Value<String> dateKey;
  final Value<String> title;
  final Value<String> notes;
  final Value<DateTime?> startAt;
  final Value<int> durationMin;
  final Value<String> energyCost;
  final Value<String> flexibility;
  final Value<String> status;
  final Value<String?> externalCalendarEventId;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ScheduleBlocksCompanion({
    this.id = const Value.absent(),
    this.dateKey = const Value.absent(),
    this.title = const Value.absent(),
    this.notes = const Value.absent(),
    this.startAt = const Value.absent(),
    this.durationMin = const Value.absent(),
    this.energyCost = const Value.absent(),
    this.flexibility = const Value.absent(),
    this.status = const Value.absent(),
    this.externalCalendarEventId = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScheduleBlocksCompanion.insert({
    required String id,
    required String dateKey,
    required String title,
    this.notes = const Value.absent(),
    this.startAt = const Value.absent(),
    this.durationMin = const Value.absent(),
    this.energyCost = const Value.absent(),
    this.flexibility = const Value.absent(),
    this.status = const Value.absent(),
    this.externalCalendarEventId = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       dateKey = Value(dateKey),
       title = Value(title),
       updatedAt = Value(updatedAt);
  static Insertable<ScheduleBlock> custom({
    Expression<String>? id,
    Expression<String>? dateKey,
    Expression<String>? title,
    Expression<String>? notes,
    Expression<DateTime>? startAt,
    Expression<int>? durationMin,
    Expression<String>? energyCost,
    Expression<String>? flexibility,
    Expression<String>? status,
    Expression<String>? externalCalendarEventId,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (dateKey != null) 'date_key': dateKey,
      if (title != null) 'title': title,
      if (notes != null) 'notes': notes,
      if (startAt != null) 'start_at': startAt,
      if (durationMin != null) 'duration_min': durationMin,
      if (energyCost != null) 'energy_cost': energyCost,
      if (flexibility != null) 'flexibility': flexibility,
      if (status != null) 'status': status,
      if (externalCalendarEventId != null)
        'external_calendar_event_id': externalCalendarEventId,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScheduleBlocksCompanion copyWith({
    Value<String>? id,
    Value<String>? dateKey,
    Value<String>? title,
    Value<String>? notes,
    Value<DateTime?>? startAt,
    Value<int>? durationMin,
    Value<String>? energyCost,
    Value<String>? flexibility,
    Value<String>? status,
    Value<String?>? externalCalendarEventId,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ScheduleBlocksCompanion(
      id: id ?? this.id,
      dateKey: dateKey ?? this.dateKey,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      startAt: startAt ?? this.startAt,
      durationMin: durationMin ?? this.durationMin,
      energyCost: energyCost ?? this.energyCost,
      flexibility: flexibility ?? this.flexibility,
      status: status ?? this.status,
      externalCalendarEventId:
          externalCalendarEventId ?? this.externalCalendarEventId,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (dateKey.present) {
      map['date_key'] = Variable<String>(dateKey.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (startAt.present) {
      map['start_at'] = Variable<DateTime>(startAt.value);
    }
    if (durationMin.present) {
      map['duration_min'] = Variable<int>(durationMin.value);
    }
    if (energyCost.present) {
      map['energy_cost'] = Variable<String>(energyCost.value);
    }
    if (flexibility.present) {
      map['flexibility'] = Variable<String>(flexibility.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (externalCalendarEventId.present) {
      map['external_calendar_event_id'] = Variable<String>(
        externalCalendarEventId.value,
      );
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScheduleBlocksCompanion(')
          ..write('id: $id, ')
          ..write('dateKey: $dateKey, ')
          ..write('title: $title, ')
          ..write('notes: $notes, ')
          ..write('startAt: $startAt, ')
          ..write('durationMin: $durationMin, ')
          ..write('energyCost: $energyCost, ')
          ..write('flexibility: $flexibility, ')
          ..write('status: $status, ')
          ..write('externalCalendarEventId: $externalCalendarEventId, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ConversationsTable conversations = $ConversationsTable(this);
  late final $MessagesTable messages = $MessagesTable(this);
  late final $NoteStylesTable noteStyles = $NoteStylesTable(this);
  late final $DailyNotesTable dailyNotes = $DailyNotesTable(this);
  late final $PluginStatesTable pluginStates = $PluginStatesTable(this);
  late final $PetSoulRevisionsTable petSoulRevisions = $PetSoulRevisionsTable(
    this,
  );
  late final $UserFactsTable userFacts = $UserFactsTable(this);
  late final $EpisodicMemoriesTable episodicMemories = $EpisodicMemoriesTable(
    this,
  );
  late final $ScrapbookMomentsTable scrapbookMoments = $ScrapbookMomentsTable(
    this,
  );
  late final $EnergyLogsTable energyLogs = $EnergyLogsTable(this);
  late final $ScheduleBlocksTable scheduleBlocks = $ScheduleBlocksTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    conversations,
    messages,
    noteStyles,
    dailyNotes,
    pluginStates,
    petSoulRevisions,
    userFacts,
    episodicMemories,
    scrapbookMoments,
    energyLogs,
    scheduleBlocks,
  ];
}

typedef $$ConversationsTableCreateCompanionBuilder =
    ConversationsCompanion Function({
      required String id,
      required DateTime startedAt,
      Value<DateTime?> endedAt,
      Value<String> avatarType,
      Value<int> durationSec,
      Value<int> rowid,
    });
typedef $$ConversationsTableUpdateCompanionBuilder =
    ConversationsCompanion Function({
      Value<String> id,
      Value<DateTime> startedAt,
      Value<DateTime?> endedAt,
      Value<String> avatarType,
      Value<int> durationSec,
      Value<int> rowid,
    });

final class $$ConversationsTableReferences
    extends BaseReferences<_$AppDatabase, $ConversationsTable, Conversation> {
  $$ConversationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$MessagesTable, List<Message>> _messagesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.messages,
    aliasName: 'conversations__id__messages__conversation_id',
  );

  $$MessagesTableProcessedTableManager get messagesRefs {
    final manager = $$MessagesTableTableManager(
      $_db,
      $_db.messages,
    ).filter((f) => f.conversationId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_messagesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ConversationsTableFilterComposer
    extends Composer<_$AppDatabase, $ConversationsTable> {
  $$ConversationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarType => $composableBuilder(
    column: $table.avatarType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> messagesRefs(
    Expression<bool> Function($$MessagesTableFilterComposer f) f,
  ) {
    final $$MessagesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.conversationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableFilterComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ConversationsTableOrderingComposer
    extends Composer<_$AppDatabase, $ConversationsTable> {
  $$ConversationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
    column: $table.endedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarType => $composableBuilder(
    column: $table.avatarType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ConversationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ConversationsTable> {
  $$ConversationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<String> get avatarType => $composableBuilder(
    column: $table.avatarType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  Expression<T> messagesRefs<T extends Object>(
    Expression<T> Function($$MessagesTableAnnotationComposer a) f,
  ) {
    final $$MessagesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.messages,
      getReferencedColumn: (t) => t.conversationId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MessagesTableAnnotationComposer(
            $db: $db,
            $table: $db.messages,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ConversationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ConversationsTable,
          Conversation,
          $$ConversationsTableFilterComposer,
          $$ConversationsTableOrderingComposer,
          $$ConversationsTableAnnotationComposer,
          $$ConversationsTableCreateCompanionBuilder,
          $$ConversationsTableUpdateCompanionBuilder,
          (Conversation, $$ConversationsTableReferences),
          Conversation,
          PrefetchHooks Function({bool messagesRefs})
        > {
  $$ConversationsTableTableManager(_$AppDatabase db, $ConversationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConversationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConversationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ConversationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> avatarType = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConversationsCompanion(
                id: id,
                startedAt: startedAt,
                endedAt: endedAt,
                avatarType: avatarType,
                durationSec: durationSec,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required DateTime startedAt,
                Value<DateTime?> endedAt = const Value.absent(),
                Value<String> avatarType = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ConversationsCompanion.insert(
                id: id,
                startedAt: startedAt,
                endedAt: endedAt,
                avatarType: avatarType,
                durationSec: durationSec,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ConversationsTable, Conversation>(table),
                  $$ConversationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({messagesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (messagesRefs) db.messages],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (messagesRefs)
                    await $_getPrefetchedDataByColumns<
                      Conversation,
                      $ConversationsTable,
                      Message,
                      $MessagesTable
                    >(
                      currentTable: table,
                      referencedTable: $$ConversationsTableReferences
                          ._messagesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ConversationsTableReferences(
                            db,
                            table,
                            p0,
                          ).messagesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'conversation_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ConversationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ConversationsTable,
      Conversation,
      $$ConversationsTableFilterComposer,
      $$ConversationsTableOrderingComposer,
      $$ConversationsTableAnnotationComposer,
      $$ConversationsTableCreateCompanionBuilder,
      $$ConversationsTableUpdateCompanionBuilder,
      (Conversation, $$ConversationsTableReferences),
      Conversation,
      PrefetchHooks Function({bool messagesRefs})
    >;
typedef $$MessagesTableCreateCompanionBuilder = MessagesCompanion Function({
  required String id,
  required String conversationId,
  required String role,
  required String transcript,
  Value<bool> hadCameraFrame,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$MessagesTableUpdateCompanionBuilder = MessagesCompanion Function({
  Value<String> id,
  Value<String> conversationId,
  Value<String> role,
  Value<String> transcript,
  Value<bool> hadCameraFrame,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

final class $$MessagesTableReferences
    extends BaseReferences<_$AppDatabase, $MessagesTable, Message> {
  $$MessagesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ConversationsTable _conversationIdTable(_$AppDatabase db) => db
      .conversations
      .createAlias('messages__conversation_id__conversations__id');

  $$ConversationsTableProcessedTableManager get conversationId {
    final $_column = $_itemColumn<String>('conversation_id')!;

    final manager = $$ConversationsTableTableManager(
      $_db,
      $_db.conversations,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_conversationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MessagesTableFilterComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hadCameraFrame => $composableBuilder(
    column: $table.hadCameraFrame,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  $$ConversationsTableFilterComposer get conversationId {
    final $$ConversationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableFilterComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hadCameraFrame => $composableBuilder(
    column: $table.hadCameraFrame,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$ConversationsTableOrderingComposer get conversationId {
    final $$ConversationsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableOrderingComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MessagesTable> {
  $$MessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get transcript => $composableBuilder(
    column: $table.transcript,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get hadCameraFrame => $composableBuilder(
    column: $table.hadCameraFrame,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  $$ConversationsTableAnnotationComposer get conversationId {
    final $$ConversationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.conversationId,
      referencedTable: $db.conversations,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConversationsTableAnnotationComposer(
            $db: $db,
            $table: $db.conversations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MessagesTable,
          Message,
          $$MessagesTableFilterComposer,
          $$MessagesTableOrderingComposer,
          $$MessagesTableAnnotationComposer,
          $$MessagesTableCreateCompanionBuilder,
          $$MessagesTableUpdateCompanionBuilder,
          (Message, $$MessagesTableReferences),
          Message,
          PrefetchHooks Function({bool conversationId})
        > {
  $$MessagesTableTableManager(_$AppDatabase db, $MessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> conversationId = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String> transcript = const Value.absent(),
                Value<bool> hadCameraFrame = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MessagesCompanion(
                id: id,
                conversationId: conversationId,
                role: role,
                transcript: transcript,
                hadCameraFrame: hadCameraFrame,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String conversationId,
                required String role,
                required String transcript,
                Value<bool> hadCameraFrame = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => MessagesCompanion.insert(
                id: id,
                conversationId: conversationId,
                role: role,
                transcript: transcript,
                hadCameraFrame: hadCameraFrame,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MessagesTable, Message>(table),
                  $$MessagesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({conversationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (conversationId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.conversationId,
                        referencedTable: $$MessagesTableReferences
                            ._conversationIdTable(db),
                        referencedColumn: $$MessagesTableReferences
                            ._conversationIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$MessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MessagesTable,
      Message,
      $$MessagesTableFilterComposer,
      $$MessagesTableOrderingComposer,
      $$MessagesTableAnnotationComposer,
      $$MessagesTableCreateCompanionBuilder,
      $$MessagesTableUpdateCompanionBuilder,
      (Message, $$MessagesTableReferences),
      Message,
      PrefetchHooks Function({bool conversationId})
    >;
typedef $$NoteStylesTableCreateCompanionBuilder = NoteStylesCompanion Function({
  required String id,
  required String name,
  required String systemPrompt,
  Value<bool> isBuiltin,
  Value<int> rowid,
});
typedef $$NoteStylesTableUpdateCompanionBuilder = NoteStylesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> systemPrompt,
  Value<bool> isBuiltin,
  Value<int> rowid,
});

final class $$NoteStylesTableReferences
    extends BaseReferences<_$AppDatabase, $NoteStylesTable, NoteStyle> {
  $$NoteStylesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$DailyNotesTable, List<DailyNote>>
  _dailyNotesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.dailyNotes,
    aliasName: 'note_styles__id__daily_notes__style_id',
  );

  $$DailyNotesTableProcessedTableManager get dailyNotesRefs {
    final manager = $$DailyNotesTableTableManager(
      $_db,
      $_db.dailyNotes,
    ).filter((f) => f.styleId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_dailyNotesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$NoteStylesTableFilterComposer
    extends Composer<_$AppDatabase, $NoteStylesTable> {
  $$NoteStylesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get systemPrompt => $composableBuilder(
    column: $table.systemPrompt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isBuiltin => $composableBuilder(
    column: $table.isBuiltin,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> dailyNotesRefs(
    Expression<bool> Function($$DailyNotesTableFilterComposer f) f,
  ) {
    final $$DailyNotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dailyNotes,
      getReferencedColumn: (t) => t.styleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyNotesTableFilterComposer(
            $db: $db,
            $table: $db.dailyNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NoteStylesTableOrderingComposer
    extends Composer<_$AppDatabase, $NoteStylesTable> {
  $$NoteStylesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get systemPrompt => $composableBuilder(
    column: $table.systemPrompt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isBuiltin => $composableBuilder(
    column: $table.isBuiltin,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$NoteStylesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NoteStylesTable> {
  $$NoteStylesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get systemPrompt => $composableBuilder(
    column: $table.systemPrompt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isBuiltin =>
      $composableBuilder(column: $table.isBuiltin, builder: (column) => column);

  Expression<T> dailyNotesRefs<T extends Object>(
    Expression<T> Function($$DailyNotesTableAnnotationComposer a) f,
  ) {
    final $$DailyNotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.dailyNotes,
      getReferencedColumn: (t) => t.styleId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DailyNotesTableAnnotationComposer(
            $db: $db,
            $table: $db.dailyNotes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$NoteStylesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NoteStylesTable,
          NoteStyle,
          $$NoteStylesTableFilterComposer,
          $$NoteStylesTableOrderingComposer,
          $$NoteStylesTableAnnotationComposer,
          $$NoteStylesTableCreateCompanionBuilder,
          $$NoteStylesTableUpdateCompanionBuilder,
          (NoteStyle, $$NoteStylesTableReferences),
          NoteStyle,
          PrefetchHooks Function({bool dailyNotesRefs})
        > {
  $$NoteStylesTableTableManager(_$AppDatabase db, $NoteStylesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NoteStylesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NoteStylesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NoteStylesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> systemPrompt = const Value.absent(),
                Value<bool> isBuiltin = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoteStylesCompanion(
                id: id,
                name: name,
                systemPrompt: systemPrompt,
                isBuiltin: isBuiltin,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String systemPrompt,
                Value<bool> isBuiltin = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => NoteStylesCompanion.insert(
                id: id,
                name: name,
                systemPrompt: systemPrompt,
                isBuiltin: isBuiltin,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$NoteStylesTable, NoteStyle>(table),
                  $$NoteStylesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({dailyNotesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (dailyNotesRefs) db.dailyNotes],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (dailyNotesRefs)
                    await $_getPrefetchedDataByColumns<
                      NoteStyle,
                      $NoteStylesTable,
                      DailyNote,
                      $DailyNotesTable
                    >(
                      currentTable: table,
                      referencedTable: $$NoteStylesTableReferences
                          ._dailyNotesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$NoteStylesTableReferences(
                            db,
                            table,
                            p0,
                          ).dailyNotesRefs,
                      currentColumn: 'id',
                      referencedColumn: 'style_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$NoteStylesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NoteStylesTable,
      NoteStyle,
      $$NoteStylesTableFilterComposer,
      $$NoteStylesTableOrderingComposer,
      $$NoteStylesTableAnnotationComposer,
      $$NoteStylesTableCreateCompanionBuilder,
      $$NoteStylesTableUpdateCompanionBuilder,
      (NoteStyle, $$NoteStylesTableReferences),
      NoteStyle,
      PrefetchHooks Function({bool dailyNotesRefs})
    >;
typedef $$DailyNotesTableCreateCompanionBuilder = DailyNotesCompanion Function({
  required String id,
  required String dateKey,
  required String styleId,
  Value<String> avatarType,
  required String title,
  required String contentMarkdown,
  Value<String> summaryShort,
  Value<bool> isEditedByUser,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$DailyNotesTableUpdateCompanionBuilder = DailyNotesCompanion Function({
  Value<String> id,
  Value<String> dateKey,
  Value<String> styleId,
  Value<String> avatarType,
  Value<String> title,
  Value<String> contentMarkdown,
  Value<String> summaryShort,
  Value<bool> isEditedByUser,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$DailyNotesTableReferences
    extends BaseReferences<_$AppDatabase, $DailyNotesTable, DailyNote> {
  $$DailyNotesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $NoteStylesTable _styleIdTable(_$AppDatabase db) =>
      db.noteStyles.createAlias('daily_notes__style_id__note_styles__id');

  $$NoteStylesTableProcessedTableManager get styleId {
    final $_column = $_itemColumn<String>('style_id')!;

    final manager = $$NoteStylesTableTableManager(
      $_db,
      $_db.noteStyles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_styleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DailyNotesTableFilterComposer
    extends Composer<_$AppDatabase, $DailyNotesTable> {
  $$DailyNotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarType => $composableBuilder(
    column: $table.avatarType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentMarkdown => $composableBuilder(
    column: $table.contentMarkdown,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summaryShort => $composableBuilder(
    column: $table.summaryShort,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isEditedByUser => $composableBuilder(
    column: $table.isEditedByUser,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$NoteStylesTableFilterComposer get styleId {
    final $$NoteStylesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.styleId,
      referencedTable: $db.noteStyles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NoteStylesTableFilterComposer(
            $db: $db,
            $table: $db.noteStyles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DailyNotesTableOrderingComposer
    extends Composer<_$AppDatabase, $DailyNotesTable> {
  $$DailyNotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarType => $composableBuilder(
    column: $table.avatarType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentMarkdown => $composableBuilder(
    column: $table.contentMarkdown,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summaryShort => $composableBuilder(
    column: $table.summaryShort,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isEditedByUser => $composableBuilder(
    column: $table.isEditedByUser,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$NoteStylesTableOrderingComposer get styleId {
    final $$NoteStylesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.styleId,
      referencedTable: $db.noteStyles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NoteStylesTableOrderingComposer(
            $db: $db,
            $table: $db.noteStyles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DailyNotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DailyNotesTable> {
  $$DailyNotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get avatarType => $composableBuilder(
    column: $table.avatarType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get contentMarkdown => $composableBuilder(
    column: $table.contentMarkdown,
    builder: (column) => column,
  );

  GeneratedColumn<String> get summaryShort => $composableBuilder(
    column: $table.summaryShort,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isEditedByUser => $composableBuilder(
    column: $table.isEditedByUser,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  $$NoteStylesTableAnnotationComposer get styleId {
    final $$NoteStylesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.styleId,
      referencedTable: $db.noteStyles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NoteStylesTableAnnotationComposer(
            $db: $db,
            $table: $db.noteStyles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DailyNotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DailyNotesTable,
          DailyNote,
          $$DailyNotesTableFilterComposer,
          $$DailyNotesTableOrderingComposer,
          $$DailyNotesTableAnnotationComposer,
          $$DailyNotesTableCreateCompanionBuilder,
          $$DailyNotesTableUpdateCompanionBuilder,
          (DailyNote, $$DailyNotesTableReferences),
          DailyNote,
          PrefetchHooks Function({bool styleId})
        > {
  $$DailyNotesTableTableManager(_$AppDatabase db, $DailyNotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DailyNotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DailyNotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DailyNotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> styleId = const Value.absent(),
                Value<String> avatarType = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> contentMarkdown = const Value.absent(),
                Value<String> summaryShort = const Value.absent(),
                Value<bool> isEditedByUser = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DailyNotesCompanion(
                id: id,
                dateKey: dateKey,
                styleId: styleId,
                avatarType: avatarType,
                title: title,
                contentMarkdown: contentMarkdown,
                summaryShort: summaryShort,
                isEditedByUser: isEditedByUser,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dateKey,
                required String styleId,
                Value<String> avatarType = const Value.absent(),
                required String title,
                required String contentMarkdown,
                Value<String> summaryShort = const Value.absent(),
                Value<bool> isEditedByUser = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => DailyNotesCompanion.insert(
                id: id,
                dateKey: dateKey,
                styleId: styleId,
                avatarType: avatarType,
                title: title,
                contentMarkdown: contentMarkdown,
                summaryShort: summaryShort,
                isEditedByUser: isEditedByUser,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DailyNotesTable, DailyNote>(table),
                  $$DailyNotesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({styleId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (styleId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.styleId,
                        referencedTable: $$DailyNotesTableReferences
                            ._styleIdTable(db),
                        referencedColumn: $$DailyNotesTableReferences
                            ._styleIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DailyNotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DailyNotesTable,
      DailyNote,
      $$DailyNotesTableFilterComposer,
      $$DailyNotesTableOrderingComposer,
      $$DailyNotesTableAnnotationComposer,
      $$DailyNotesTableCreateCompanionBuilder,
      $$DailyNotesTableUpdateCompanionBuilder,
      (DailyNote, $$DailyNotesTableReferences),
      DailyNote,
      PrefetchHooks Function({bool styleId})
    >;
typedef $$PluginStatesTableCreateCompanionBuilder =
    PluginStatesCompanion Function({
      required String pluginId,
      Value<bool> enabled,
      Value<String> configJson,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$PluginStatesTableUpdateCompanionBuilder =
    PluginStatesCompanion Function({
      Value<String> pluginId,
      Value<bool> enabled,
      Value<String> configJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$PluginStatesTableFilterComposer
    extends Composer<_$AppDatabase, $PluginStatesTable> {
  $$PluginStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PluginStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $PluginStatesTable> {
  $$PluginStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pluginId => $composableBuilder(
    column: $table.pluginId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PluginStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PluginStatesTable> {
  $$PluginStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pluginId =>
      $composableBuilder(column: $table.pluginId, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get configJson => $composableBuilder(
    column: $table.configJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PluginStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PluginStatesTable,
          PluginState,
          $$PluginStatesTableFilterComposer,
          $$PluginStatesTableOrderingComposer,
          $$PluginStatesTableAnnotationComposer,
          $$PluginStatesTableCreateCompanionBuilder,
          $$PluginStatesTableUpdateCompanionBuilder,
          (
            PluginState,
            BaseReferences<_$AppDatabase, $PluginStatesTable, PluginState>,
          ),
          PluginState,
          PrefetchHooks Function()
        > {
  $$PluginStatesTableTableManager(_$AppDatabase db, $PluginStatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PluginStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PluginStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PluginStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> pluginId = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PluginStatesCompanion(
                pluginId: pluginId,
                enabled: enabled,
                configJson: configJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String pluginId,
                Value<bool> enabled = const Value.absent(),
                Value<String> configJson = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PluginStatesCompanion.insert(
                pluginId: pluginId,
                enabled: enabled,
                configJson: configJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PluginStatesTable, PluginState>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PluginStatesTable,
                    PluginState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PluginStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PluginStatesTable,
      PluginState,
      $$PluginStatesTableFilterComposer,
      $$PluginStatesTableOrderingComposer,
      $$PluginStatesTableAnnotationComposer,
      $$PluginStatesTableCreateCompanionBuilder,
      $$PluginStatesTableUpdateCompanionBuilder,
      (
        PluginState,
        BaseReferences<_$AppDatabase, $PluginStatesTable, PluginState>,
      ),
      PluginState,
      PrefetchHooks Function()
    >;
typedef $$PetSoulRevisionsTableCreateCompanionBuilder =
    PetSoulRevisionsCompanion Function({
      required String id,
      required String markdownContent,
      Value<String> changeNote,
      Value<String> updatedBy,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$PetSoulRevisionsTableUpdateCompanionBuilder =
    PetSoulRevisionsCompanion Function({
      Value<String> id,
      Value<String> markdownContent,
      Value<String> changeNote,
      Value<String> updatedBy,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$PetSoulRevisionsTableFilterComposer
    extends Composer<_$AppDatabase, $PetSoulRevisionsTable> {
  $$PetSoulRevisionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get markdownContent => $composableBuilder(
    column: $table.markdownContent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get changeNote => $composableBuilder(
    column: $table.changeNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PetSoulRevisionsTableOrderingComposer
    extends Composer<_$AppDatabase, $PetSoulRevisionsTable> {
  $$PetSoulRevisionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get markdownContent => $composableBuilder(
    column: $table.markdownContent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get changeNote => $composableBuilder(
    column: $table.changeNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PetSoulRevisionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PetSoulRevisionsTable> {
  $$PetSoulRevisionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get markdownContent => $composableBuilder(
    column: $table.markdownContent,
    builder: (column) => column,
  );

  GeneratedColumn<String> get changeNote => $composableBuilder(
    column: $table.changeNote,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PetSoulRevisionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PetSoulRevisionsTable,
          PetSoulRevision,
          $$PetSoulRevisionsTableFilterComposer,
          $$PetSoulRevisionsTableOrderingComposer,
          $$PetSoulRevisionsTableAnnotationComposer,
          $$PetSoulRevisionsTableCreateCompanionBuilder,
          $$PetSoulRevisionsTableUpdateCompanionBuilder,
          (
            PetSoulRevision,
            BaseReferences<
              _$AppDatabase,
              $PetSoulRevisionsTable,
              PetSoulRevision
            >,
          ),
          PetSoulRevision,
          PrefetchHooks Function()
        > {
  $$PetSoulRevisionsTableTableManager(
    _$AppDatabase db,
    $PetSoulRevisionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PetSoulRevisionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PetSoulRevisionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PetSoulRevisionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> markdownContent = const Value.absent(),
                Value<String> changeNote = const Value.absent(),
                Value<String> updatedBy = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PetSoulRevisionsCompanion(
                id: id,
                markdownContent: markdownContent,
                changeNote: changeNote,
                updatedBy: updatedBy,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String markdownContent,
                Value<String> changeNote = const Value.absent(),
                Value<String> updatedBy = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PetSoulRevisionsCompanion.insert(
                id: id,
                markdownContent: markdownContent,
                changeNote: changeNote,
                updatedBy: updatedBy,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PetSoulRevisionsTable, PetSoulRevision>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PetSoulRevisionsTable,
                    PetSoulRevision
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PetSoulRevisionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PetSoulRevisionsTable,
      PetSoulRevision,
      $$PetSoulRevisionsTableFilterComposer,
      $$PetSoulRevisionsTableOrderingComposer,
      $$PetSoulRevisionsTableAnnotationComposer,
      $$PetSoulRevisionsTableCreateCompanionBuilder,
      $$PetSoulRevisionsTableUpdateCompanionBuilder,
      (
        PetSoulRevision,
        BaseReferences<_$AppDatabase, $PetSoulRevisionsTable, PetSoulRevision>,
      ),
      PetSoulRevision,
      PrefetchHooks Function()
    >;
typedef $$UserFactsTableCreateCompanionBuilder = UserFactsCompanion Function({
  required String id,
  required String category,
  required String factKey,
  required String factValue,
  Value<double> confidence,
  Value<String> status,
  Value<String?> supersededBy,
  Value<String?> sourceConversationId,
  Value<bool> pinned,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$UserFactsTableUpdateCompanionBuilder = UserFactsCompanion Function({
  Value<String> id,
  Value<String> category,
  Value<String> factKey,
  Value<String> factValue,
  Value<double> confidence,
  Value<String> status,
  Value<String?> supersededBy,
  Value<String?> sourceConversationId,
  Value<bool> pinned,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$UserFactsTableFilterComposer
    extends Composer<_$AppDatabase, $UserFactsTable> {
  $$UserFactsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get factKey => $composableBuilder(
    column: $table.factKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get factValue => $composableBuilder(
    column: $table.factValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get supersededBy => $composableBuilder(
    column: $table.supersededBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceConversationId => $composableBuilder(
    column: $table.sourceConversationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UserFactsTableOrderingComposer
    extends Composer<_$AppDatabase, $UserFactsTable> {
  $$UserFactsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get factKey => $composableBuilder(
    column: $table.factKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get factValue => $composableBuilder(
    column: $table.factValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get supersededBy => $composableBuilder(
    column: $table.supersededBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceConversationId => $composableBuilder(
    column: $table.sourceConversationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UserFactsTableAnnotationComposer
    extends Composer<_$AppDatabase, $UserFactsTable> {
  $$UserFactsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get factKey =>
      $composableBuilder(column: $table.factKey, builder: (column) => column);

  GeneratedColumn<String> get factValue =>
      $composableBuilder(column: $table.factValue, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
    column: $table.confidence,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get supersededBy => $composableBuilder(
    column: $table.supersededBy,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceConversationId => $composableBuilder(
    column: $table.sourceConversationId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$UserFactsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UserFactsTable,
          UserFact,
          $$UserFactsTableFilterComposer,
          $$UserFactsTableOrderingComposer,
          $$UserFactsTableAnnotationComposer,
          $$UserFactsTableCreateCompanionBuilder,
          $$UserFactsTableUpdateCompanionBuilder,
          (UserFact, BaseReferences<_$AppDatabase, $UserFactsTable, UserFact>),
          UserFact,
          PrefetchHooks Function()
        > {
  $$UserFactsTableTableManager(_$AppDatabase db, $UserFactsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UserFactsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UserFactsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UserFactsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> category = const Value.absent(),
                Value<String> factKey = const Value.absent(),
                Value<String> factValue = const Value.absent(),
                Value<double> confidence = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> supersededBy = const Value.absent(),
                Value<String?> sourceConversationId = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UserFactsCompanion(
                id: id,
                category: category,
                factKey: factKey,
                factValue: factValue,
                confidence: confidence,
                status: status,
                supersededBy: supersededBy,
                sourceConversationId: sourceConversationId,
                pinned: pinned,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String category,
                required String factKey,
                required String factValue,
                Value<double> confidence = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> supersededBy = const Value.absent(),
                Value<String?> sourceConversationId = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => UserFactsCompanion.insert(
                id: id,
                category: category,
                factKey: factKey,
                factValue: factValue,
                confidence: confidence,
                status: status,
                supersededBy: supersededBy,
                sourceConversationId: sourceConversationId,
                pinned: pinned,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UserFactsTable, UserFact>(table),
                  BaseReferences<_$AppDatabase, $UserFactsTable, UserFact>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UserFactsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UserFactsTable,
      UserFact,
      $$UserFactsTableFilterComposer,
      $$UserFactsTableOrderingComposer,
      $$UserFactsTableAnnotationComposer,
      $$UserFactsTableCreateCompanionBuilder,
      $$UserFactsTableUpdateCompanionBuilder,
      (UserFact, BaseReferences<_$AppDatabase, $UserFactsTable, UserFact>),
      UserFact,
      PrefetchHooks Function()
    >;
typedef $$EpisodicMemoriesTableCreateCompanionBuilder =
    EpisodicMemoriesCompanion Function({
      required String id,
      Value<String?> conversationId,
      required String dateKey,
      required String summary,
      Value<String> keywords,
      Value<String> entities,
      Value<String> emotionTag,
      Value<Uint8List?> embeddingBytes,
      Value<int> embeddingDim,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$EpisodicMemoriesTableUpdateCompanionBuilder =
    EpisodicMemoriesCompanion Function({
      Value<String> id,
      Value<String?> conversationId,
      Value<String> dateKey,
      Value<String> summary,
      Value<String> keywords,
      Value<String> entities,
      Value<String> emotionTag,
      Value<Uint8List?> embeddingBytes,
      Value<int> embeddingDim,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$EpisodicMemoriesTableFilterComposer
    extends Composer<_$AppDatabase, $EpisodicMemoriesTable> {
  $$EpisodicMemoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keywords => $composableBuilder(
    column: $table.keywords,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entities => $composableBuilder(
    column: $table.entities,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get emotionTag => $composableBuilder(
    column: $table.emotionTag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get embeddingBytes => $composableBuilder(
    column: $table.embeddingBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get embeddingDim => $composableBuilder(
    column: $table.embeddingDim,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EpisodicMemoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $EpisodicMemoriesTable> {
  $$EpisodicMemoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get summary => $composableBuilder(
    column: $table.summary,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keywords => $composableBuilder(
    column: $table.keywords,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entities => $composableBuilder(
    column: $table.entities,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get emotionTag => $composableBuilder(
    column: $table.emotionTag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get embeddingBytes => $composableBuilder(
    column: $table.embeddingBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get embeddingDim => $composableBuilder(
    column: $table.embeddingDim,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EpisodicMemoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $EpisodicMemoriesTable> {
  $$EpisodicMemoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get keywords =>
      $composableBuilder(column: $table.keywords, builder: (column) => column);

  GeneratedColumn<String> get entities =>
      $composableBuilder(column: $table.entities, builder: (column) => column);

  GeneratedColumn<String> get emotionTag => $composableBuilder(
    column: $table.emotionTag,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get embeddingBytes => $composableBuilder(
    column: $table.embeddingBytes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get embeddingDim => $composableBuilder(
    column: $table.embeddingDim,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$EpisodicMemoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EpisodicMemoriesTable,
          EpisodicMemory,
          $$EpisodicMemoriesTableFilterComposer,
          $$EpisodicMemoriesTableOrderingComposer,
          $$EpisodicMemoriesTableAnnotationComposer,
          $$EpisodicMemoriesTableCreateCompanionBuilder,
          $$EpisodicMemoriesTableUpdateCompanionBuilder,
          (
            EpisodicMemory,
            BaseReferences<
              _$AppDatabase,
              $EpisodicMemoriesTable,
              EpisodicMemory
            >,
          ),
          EpisodicMemory,
          PrefetchHooks Function()
        > {
  $$EpisodicMemoriesTableTableManager(
    _$AppDatabase db,
    $EpisodicMemoriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EpisodicMemoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EpisodicMemoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EpisodicMemoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> conversationId = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> summary = const Value.absent(),
                Value<String> keywords = const Value.absent(),
                Value<String> entities = const Value.absent(),
                Value<String> emotionTag = const Value.absent(),
                Value<Uint8List?> embeddingBytes = const Value.absent(),
                Value<int> embeddingDim = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EpisodicMemoriesCompanion(
                id: id,
                conversationId: conversationId,
                dateKey: dateKey,
                summary: summary,
                keywords: keywords,
                entities: entities,
                emotionTag: emotionTag,
                embeddingBytes: embeddingBytes,
                embeddingDim: embeddingDim,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> conversationId = const Value.absent(),
                required String dateKey,
                required String summary,
                Value<String> keywords = const Value.absent(),
                Value<String> entities = const Value.absent(),
                Value<String> emotionTag = const Value.absent(),
                Value<Uint8List?> embeddingBytes = const Value.absent(),
                Value<int> embeddingDim = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => EpisodicMemoriesCompanion.insert(
                id: id,
                conversationId: conversationId,
                dateKey: dateKey,
                summary: summary,
                keywords: keywords,
                entities: entities,
                emotionTag: emotionTag,
                embeddingBytes: embeddingBytes,
                embeddingDim: embeddingDim,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EpisodicMemoriesTable, EpisodicMemory>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $EpisodicMemoriesTable,
                    EpisodicMemory
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EpisodicMemoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EpisodicMemoriesTable,
      EpisodicMemory,
      $$EpisodicMemoriesTableFilterComposer,
      $$EpisodicMemoriesTableOrderingComposer,
      $$EpisodicMemoriesTableAnnotationComposer,
      $$EpisodicMemoriesTableCreateCompanionBuilder,
      $$EpisodicMemoriesTableUpdateCompanionBuilder,
      (
        EpisodicMemory,
        BaseReferences<_$AppDatabase, $EpisodicMemoriesTable, EpisodicMemory>,
      ),
      EpisodicMemory,
      PrefetchHooks Function()
    >;
typedef $$ScrapbookMomentsTableCreateCompanionBuilder =
    ScrapbookMomentsCompanion Function({
      required String id,
      required String dateKey,
      required String caption,
      Value<String> quote,
      Value<String> moodTag,
      Value<String?> imagePath,
      Value<String?> imageBase64Thumb,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$ScrapbookMomentsTableUpdateCompanionBuilder =
    ScrapbookMomentsCompanion Function({
      Value<String> id,
      Value<String> dateKey,
      Value<String> caption,
      Value<String> quote,
      Value<String> moodTag,
      Value<String?> imagePath,
      Value<String?> imageBase64Thumb,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$ScrapbookMomentsTableFilterComposer
    extends Composer<_$AppDatabase, $ScrapbookMomentsTable> {
  $$ScrapbookMomentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get caption => $composableBuilder(
    column: $table.caption,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get moodTag => $composableBuilder(
    column: $table.moodTag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imagePath => $composableBuilder(
    column: $table.imagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get imageBase64Thumb => $composableBuilder(
    column: $table.imageBase64Thumb,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScrapbookMomentsTableOrderingComposer
    extends Composer<_$AppDatabase, $ScrapbookMomentsTable> {
  $$ScrapbookMomentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get caption => $composableBuilder(
    column: $table.caption,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get moodTag => $composableBuilder(
    column: $table.moodTag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imagePath => $composableBuilder(
    column: $table.imagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get imageBase64Thumb => $composableBuilder(
    column: $table.imageBase64Thumb,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScrapbookMomentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScrapbookMomentsTable> {
  $$ScrapbookMomentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get caption =>
      $composableBuilder(column: $table.caption, builder: (column) => column);

  GeneratedColumn<String> get quote =>
      $composableBuilder(column: $table.quote, builder: (column) => column);

  GeneratedColumn<String> get moodTag =>
      $composableBuilder(column: $table.moodTag, builder: (column) => column);

  GeneratedColumn<String> get imagePath =>
      $composableBuilder(column: $table.imagePath, builder: (column) => column);

  GeneratedColumn<String> get imageBase64Thumb => $composableBuilder(
    column: $table.imageBase64Thumb,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ScrapbookMomentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScrapbookMomentsTable,
          ScrapbookMoment,
          $$ScrapbookMomentsTableFilterComposer,
          $$ScrapbookMomentsTableOrderingComposer,
          $$ScrapbookMomentsTableAnnotationComposer,
          $$ScrapbookMomentsTableCreateCompanionBuilder,
          $$ScrapbookMomentsTableUpdateCompanionBuilder,
          (
            ScrapbookMoment,
            BaseReferences<
              _$AppDatabase,
              $ScrapbookMomentsTable,
              ScrapbookMoment
            >,
          ),
          ScrapbookMoment,
          PrefetchHooks Function()
        > {
  $$ScrapbookMomentsTableTableManager(
    _$AppDatabase db,
    $ScrapbookMomentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScrapbookMomentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScrapbookMomentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScrapbookMomentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> caption = const Value.absent(),
                Value<String> quote = const Value.absent(),
                Value<String> moodTag = const Value.absent(),
                Value<String?> imagePath = const Value.absent(),
                Value<String?> imageBase64Thumb = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScrapbookMomentsCompanion(
                id: id,
                dateKey: dateKey,
                caption: caption,
                quote: quote,
                moodTag: moodTag,
                imagePath: imagePath,
                imageBase64Thumb: imageBase64Thumb,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dateKey,
                required String caption,
                Value<String> quote = const Value.absent(),
                Value<String> moodTag = const Value.absent(),
                Value<String?> imagePath = const Value.absent(),
                Value<String?> imageBase64Thumb = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ScrapbookMomentsCompanion.insert(
                id: id,
                dateKey: dateKey,
                caption: caption,
                quote: quote,
                moodTag: moodTag,
                imagePath: imagePath,
                imageBase64Thumb: imageBase64Thumb,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScrapbookMomentsTable, ScrapbookMoment>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ScrapbookMomentsTable,
                    ScrapbookMoment
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScrapbookMomentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScrapbookMomentsTable,
      ScrapbookMoment,
      $$ScrapbookMomentsTableFilterComposer,
      $$ScrapbookMomentsTableOrderingComposer,
      $$ScrapbookMomentsTableAnnotationComposer,
      $$ScrapbookMomentsTableCreateCompanionBuilder,
      $$ScrapbookMomentsTableUpdateCompanionBuilder,
      (
        ScrapbookMoment,
        BaseReferences<_$AppDatabase, $ScrapbookMomentsTable, ScrapbookMoment>,
      ),
      ScrapbookMoment,
      PrefetchHooks Function()
    >;
typedef $$EnergyLogsTableCreateCompanionBuilder = EnergyLogsCompanion Function({
  required String id,
  required String dateKey,
  required int level,
  Value<String> moodNote,
  required DateTime recordedAt,
  Value<int> rowid,
});
typedef $$EnergyLogsTableUpdateCompanionBuilder = EnergyLogsCompanion Function({
  Value<String> id,
  Value<String> dateKey,
  Value<int> level,
  Value<String> moodNote,
  Value<DateTime> recordedAt,
  Value<int> rowid,
});

class $$EnergyLogsTableFilterComposer
    extends Composer<_$AppDatabase, $EnergyLogsTable> {
  $$EnergyLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get moodNote => $composableBuilder(
    column: $table.moodNote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$EnergyLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $EnergyLogsTable> {
  $$EnergyLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get moodNote => $composableBuilder(
    column: $table.moodNote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$EnergyLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $EnergyLogsTable> {
  $$EnergyLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<int> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<String> get moodNote =>
      $composableBuilder(column: $table.moodNote, builder: (column) => column);

  GeneratedColumn<DateTime> get recordedAt => $composableBuilder(
    column: $table.recordedAt,
    builder: (column) => column,
  );
}

class $$EnergyLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $EnergyLogsTable,
          EnergyLog,
          $$EnergyLogsTableFilterComposer,
          $$EnergyLogsTableOrderingComposer,
          $$EnergyLogsTableAnnotationComposer,
          $$EnergyLogsTableCreateCompanionBuilder,
          $$EnergyLogsTableUpdateCompanionBuilder,
          (
            EnergyLog,
            BaseReferences<_$AppDatabase, $EnergyLogsTable, EnergyLog>,
          ),
          EnergyLog,
          PrefetchHooks Function()
        > {
  $$EnergyLogsTableTableManager(_$AppDatabase db, $EnergyLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$EnergyLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$EnergyLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$EnergyLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<int> level = const Value.absent(),
                Value<String> moodNote = const Value.absent(),
                Value<DateTime> recordedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => EnergyLogsCompanion(
                id: id,
                dateKey: dateKey,
                level: level,
                moodNote: moodNote,
                recordedAt: recordedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dateKey,
                required int level,
                Value<String> moodNote = const Value.absent(),
                required DateTime recordedAt,
                Value<int> rowid = const Value.absent(),
              }) => EnergyLogsCompanion.insert(
                id: id,
                dateKey: dateKey,
                level: level,
                moodNote: moodNote,
                recordedAt: recordedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$EnergyLogsTable, EnergyLog>(table),
                  BaseReferences<_$AppDatabase, $EnergyLogsTable, EnergyLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$EnergyLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $EnergyLogsTable,
      EnergyLog,
      $$EnergyLogsTableFilterComposer,
      $$EnergyLogsTableOrderingComposer,
      $$EnergyLogsTableAnnotationComposer,
      $$EnergyLogsTableCreateCompanionBuilder,
      $$EnergyLogsTableUpdateCompanionBuilder,
      (EnergyLog, BaseReferences<_$AppDatabase, $EnergyLogsTable, EnergyLog>),
      EnergyLog,
      PrefetchHooks Function()
    >;
typedef $$ScheduleBlocksTableCreateCompanionBuilder =
    ScheduleBlocksCompanion Function({
      required String id,
      required String dateKey,
      required String title,
      Value<String> notes,
      Value<DateTime?> startAt,
      Value<int> durationMin,
      Value<String> energyCost,
      Value<String> flexibility,
      Value<String> status,
      Value<String?> externalCalendarEventId,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$ScheduleBlocksTableUpdateCompanionBuilder =
    ScheduleBlocksCompanion Function({
      Value<String> id,
      Value<String> dateKey,
      Value<String> title,
      Value<String> notes,
      Value<DateTime?> startAt,
      Value<int> durationMin,
      Value<String> energyCost,
      Value<String> flexibility,
      Value<String> status,
      Value<String?> externalCalendarEventId,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$ScheduleBlocksTableFilterComposer
    extends Composer<_$AppDatabase, $ScheduleBlocksTable> {
  $$ScheduleBlocksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMin => $composableBuilder(
    column: $table.durationMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get energyCost => $composableBuilder(
    column: $table.energyCost,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get flexibility => $composableBuilder(
    column: $table.flexibility,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get externalCalendarEventId => $composableBuilder(
    column: $table.externalCalendarEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScheduleBlocksTableOrderingComposer
    extends Composer<_$AppDatabase, $ScheduleBlocksTable> {
  $$ScheduleBlocksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dateKey => $composableBuilder(
    column: $table.dateKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startAt => $composableBuilder(
    column: $table.startAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMin => $composableBuilder(
    column: $table.durationMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get energyCost => $composableBuilder(
    column: $table.energyCost,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get flexibility => $composableBuilder(
    column: $table.flexibility,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get externalCalendarEventId => $composableBuilder(
    column: $table.externalCalendarEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScheduleBlocksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScheduleBlocksTable> {
  $$ScheduleBlocksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get dateKey =>
      $composableBuilder(column: $table.dateKey, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<DateTime> get startAt =>
      $composableBuilder(column: $table.startAt, builder: (column) => column);

  GeneratedColumn<int> get durationMin => $composableBuilder(
    column: $table.durationMin,
    builder: (column) => column,
  );

  GeneratedColumn<String> get energyCost => $composableBuilder(
    column: $table.energyCost,
    builder: (column) => column,
  );

  GeneratedColumn<String> get flexibility => $composableBuilder(
    column: $table.flexibility,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get externalCalendarEventId => $composableBuilder(
    column: $table.externalCalendarEventId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ScheduleBlocksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScheduleBlocksTable,
          ScheduleBlock,
          $$ScheduleBlocksTableFilterComposer,
          $$ScheduleBlocksTableOrderingComposer,
          $$ScheduleBlocksTableAnnotationComposer,
          $$ScheduleBlocksTableCreateCompanionBuilder,
          $$ScheduleBlocksTableUpdateCompanionBuilder,
          (
            ScheduleBlock,
            BaseReferences<_$AppDatabase, $ScheduleBlocksTable, ScheduleBlock>,
          ),
          ScheduleBlock,
          PrefetchHooks Function()
        > {
  $$ScheduleBlocksTableTableManager(
    _$AppDatabase db,
    $ScheduleBlocksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScheduleBlocksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScheduleBlocksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScheduleBlocksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> dateKey = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<DateTime?> startAt = const Value.absent(),
                Value<int> durationMin = const Value.absent(),
                Value<String> energyCost = const Value.absent(),
                Value<String> flexibility = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> externalCalendarEventId = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScheduleBlocksCompanion(
                id: id,
                dateKey: dateKey,
                title: title,
                notes: notes,
                startAt: startAt,
                durationMin: durationMin,
                energyCost: energyCost,
                flexibility: flexibility,
                status: status,
                externalCalendarEventId: externalCalendarEventId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String dateKey,
                required String title,
                Value<String> notes = const Value.absent(),
                Value<DateTime?> startAt = const Value.absent(),
                Value<int> durationMin = const Value.absent(),
                Value<String> energyCost = const Value.absent(),
                Value<String> flexibility = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> externalCalendarEventId = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => ScheduleBlocksCompanion.insert(
                id: id,
                dateKey: dateKey,
                title: title,
                notes: notes,
                startAt: startAt,
                durationMin: durationMin,
                energyCost: energyCost,
                flexibility: flexibility,
                status: status,
                externalCalendarEventId: externalCalendarEventId,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScheduleBlocksTable, ScheduleBlock>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ScheduleBlocksTable,
                    ScheduleBlock
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScheduleBlocksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScheduleBlocksTable,
      ScheduleBlock,
      $$ScheduleBlocksTableFilterComposer,
      $$ScheduleBlocksTableOrderingComposer,
      $$ScheduleBlocksTableAnnotationComposer,
      $$ScheduleBlocksTableCreateCompanionBuilder,
      $$ScheduleBlocksTableUpdateCompanionBuilder,
      (
        ScheduleBlock,
        BaseReferences<_$AppDatabase, $ScheduleBlocksTable, ScheduleBlock>,
      ),
      ScheduleBlock,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ConversationsTableTableManager get conversations =>
      $$ConversationsTableTableManager(_db, _db.conversations);
  $$MessagesTableTableManager get messages =>
      $$MessagesTableTableManager(_db, _db.messages);
  $$NoteStylesTableTableManager get noteStyles =>
      $$NoteStylesTableTableManager(_db, _db.noteStyles);
  $$DailyNotesTableTableManager get dailyNotes =>
      $$DailyNotesTableTableManager(_db, _db.dailyNotes);
  $$PluginStatesTableTableManager get pluginStates =>
      $$PluginStatesTableTableManager(_db, _db.pluginStates);
  $$PetSoulRevisionsTableTableManager get petSoulRevisions =>
      $$PetSoulRevisionsTableTableManager(_db, _db.petSoulRevisions);
  $$UserFactsTableTableManager get userFacts =>
      $$UserFactsTableTableManager(_db, _db.userFacts);
  $$EpisodicMemoriesTableTableManager get episodicMemories =>
      $$EpisodicMemoriesTableTableManager(_db, _db.episodicMemories);
  $$ScrapbookMomentsTableTableManager get scrapbookMoments =>
      $$ScrapbookMomentsTableTableManager(_db, _db.scrapbookMoments);
  $$EnergyLogsTableTableManager get energyLogs =>
      $$EnergyLogsTableTableManager(_db, _db.energyLogs);
  $$ScheduleBlocksTableTableManager get scheduleBlocks =>
      $$ScheduleBlocksTableTableManager(_db, _db.scheduleBlocks);
}
