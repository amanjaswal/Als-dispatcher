// import 'dart:convert';

// import 'package:path/path.dart' as p;
// import 'package:sqflite/sqflite.dart';

// import '../Model/chat_record.dart';
// import '../Model/data_elements.dart';
// import '../Messaging/dispatch_message_packet.dart';
// import '../Messaging/message_type.dart';
// import '../Messaging/meta_data_elements.dart';

// /// Local store of DECRYPTED messages (a sender cannot decrypt his own sent packet,
// /// so the plain copy must be kept).
// ///
// /// Version 5:
// ///  - messages.sent_by_guid, messages.server_id (numeric server id, as text)
// ///  - media_files   : mediaId -> local file path
// ///  - media_meta    : mediaId -> file name + size
// ///  - message_media : messageId -> list of files of that message (json per file)
// /// The upgrade checks every column first, so it is safe whatever version
// /// the phone had before.
// class MessageDbHelper {
//   MessageDbHelper._();
//   static final MessageDbHelper instance = MessageDbHelper._();

//   Database? _db;
//   String? _openFor;

//   Future<Database> get _database async {
//     if (_db == null) {
//       throw StateError('MessageDbHelper.openFor(userGuid) not called');
//     }
//     return _db!;
//   }

//   static const _messagesTable = '''
//     CREATE TABLE messages (
//       message_id        TEXT PRIMARY KEY,
//       conversation_guid TEXT NOT NULL,
//       sender_guid       TEXT NOT NULL,
//       receiver_guid     TEXT NOT NULL,
//       trip_id           TEXT,
//       trip_number       TEXT,
//       parent_message_id TEXT,
//       message_type      INTEGER NOT NULL,
//       utc_timestamp     INTEGER NOT NULL,
//       message_text      TEXT,
//       media_id          TEXT,
//       media_type        TEXT,
//       thumbnail         TEXT,
//       meta_key          TEXT NOT NULL,
//       meta_json         TEXT NOT NULL,
//       data_json         TEXT NOT NULL,
//       signature         TEXT,
//       is_outgoing       INTEGER NOT NULL,
//       status            INTEGER NOT NULL,
//       messageType       TEXT,
//       senderName        TEXT,
//       sent_by_guid      TEXT,
//       server_id         TEXT
//     )''';

//   static Future<void> _createExtraTables(Database db) async {
//     await db.execute('''
//       CREATE TABLE IF NOT EXISTS media_files (
//         media_id   TEXT PRIMARY KEY,
//         local_path TEXT NOT NULL,
//         file_name  TEXT,
//         saved_at   INTEGER NOT NULL
//       )''');
//     await db.execute('''
//       CREATE TABLE IF NOT EXISTS media_meta (
//         media_id  TEXT PRIMARY KEY,
//         file_name TEXT,
//         size      INTEGER
//       )''');
//     await db.execute('''
//       CREATE TABLE IF NOT EXISTS message_media (
//         message_id TEXT NOT NULL,
//         pos        INTEGER NOT NULL,
//         json       TEXT NOT NULL,
//         PRIMARY KEY (message_id, pos)
//       )''');
//   }

//   static Future<void> _ensureColumn(
//     Database db,
//     String table,
//     String column,
//     String type,
//   ) async {
//     final cols = await db.rawQuery('PRAGMA table_info($table)');
//     final has = cols.any((c) => c['name'] == column);
//     if (!has) await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
//   }

//   Future<void> openFor(String userGuid) async {
//     final id = userGuid.toLowerCase();
//     if (_db != null && _openFor == id) return;
//     await close();
//     final path = p.join(await getDatabasesPath(), 'dispatch_chat_$id.db');

//     _db = await openDatabase(
//       path,
//       version: 5,

//       onCreate: (db, version) async {
//         await db.execute(_messagesTable);

//         await db.execute('''
//       CREATE INDEX IF NOT EXISTS idx_conv
//       ON messages(conversation_guid, utc_timestamp)
//     ''');

//         await db.execute('''
//       CREATE INDEX IF NOT EXISTS idx_trip
//       ON messages(trip_id)
//     ''');

//         await _createExtraTables(db);
//       },

//       onUpgrade: (db, oldV, newV) async {
//         // Ensure columns introduced in newer versions exist.
//         await _ensureColumn(
//           db,
//           'messages',
//           'sender_guid',
//           "TEXT NOT NULL DEFAULT ''",
//         );

//         await _ensureColumn(
//           db,
//           'messages',
//           'receiver_guid',
//           "TEXT NOT NULL DEFAULT ''",
//         );

//         await _ensureColumn(db, 'messages', 'sent_by_guid', 'TEXT');

//         await _ensureColumn(db, 'messages', 'server_id', 'TEXT');

//         // Create media tables without deleting existing messages.
//         await _createExtraTables(db);

//         // Ensure indexes exist for older databases too.
//         await db.execute('''
//       CREATE INDEX IF NOT EXISTS idx_conv
//       ON messages(conversation_guid, utc_timestamp)
//     ''');

//         await db.execute('''
//       CREATE INDEX IF NOT EXISTS idx_trip
//       ON messages(trip_id)
//     ''');
//       },

//       onOpen: (db) async {
//         // Safety check on every database open.
//         await _createExtraTables(db);
//       },
//     );

//     _openFor = id;
//     // _db = await openDatabase(
//     //   path,
//     //   version: 5,
//     //   // Safety net: runs on EVERY open. All tables use IF NOT EXISTS, so this
//     //   // fixes phones whose DB is already version 5 but has no message_media.
//     //   onOpen: (db) async {
//     //     await _createExtraTables(db);
//     //   },
//     //   onCreate: (db, _) async {
//     //     await db.execute(_messagesTable);
//     //     await db.execute(
//     //       'CREATE INDEX idx_conv ON messages(conversation_guid, utc_timestamp)',
//     //     );
//     //     await db.execute('CREATE INDEX idx_trip ON messages(trip_id)');
//     //     await _createExtraTables(db);
//     //   },
//     //   onUpgrade: (db, oldV, newV) async {
//     //     if (oldV < 4) {
//     //       // Columns missing from your old version 1 database.
//     //       await _ensureColumn(
//     //         db,
//     //         'messages',
//     //         'sender_guid',
//     //         "TEXT NOT NULL DEFAULT ''",
//     //       );
//     //       await _ensureColumn(
//     //         db,
//     //         'messages',
//     //         'receiver_guid',
//     //         "TEXT NOT NULL DEFAULT ''",
//     //       );

//     //       // Columns introduced in version 4.
//     //       await _ensureColumn(db, 'messages', 'sent_by_guid', 'TEXT');
//     //       await _ensureColumn(db, 'messages', 'server_id', 'TEXT');
//     //     }

//     //     // Version 5: message_media (all tables use IF NOT EXISTS).
//     //     if (oldV < 5) {
//     //       await _createExtraTables(db);
//     //     }
//     //   },
//     // );
//     _openFor = id;
//   }

//   Future<void> close() async {
//     await _db?.close();
//     _db = null;
//     _openFor = null;
//   }

//   Future<bool> insert(ChatRecord r) async {
//     final db = await _database;
//     final id = await db.insert(
//       'messages',
//       _toRow(r),
//       conflictAlgorithm: ConflictAlgorithm.ignore,
//     );
//     return id != 0;
//   }

//   Future<bool> exists(String messageId) async {
//     final db = await _database;
//     final rows = await db.query(
//       'messages',
//       columns: ['message_id'],
//       where: 'message_id = ?',
//       whereArgs: [messageId],
//       limit: 1,
//     );
//     return rows.isNotEmpty;
//   }

//   Future<void> updateStatus(String messageId, MessageStatus status) async {
//     final db = await _database;
//     await db.update(
//       'messages',
//       {'status': status.value},
//       where: 'message_id = ?',
//       whereArgs: [messageId],
//     );
//   }

//   /// After encryption: store the keys/signature that were actually sent.
//   Future<void> updateEnvelope(
//     String messageId, {
//     required String metaKey,
//     required String metaJson,
//     String? signature,
//   }) async {
//     final db = await _database;
//     await db.update(
//       'messages',
//       {'meta_key': metaKey, 'meta_json': metaJson, 'signature': signature},
//       where: 'message_id = ?',
//       whereArgs: [messageId],
//     );
//   }

//   // ------------------------------------------------------------ server id
//   Future<void> setServerId(String messageId, int serverId) async {
//     final db = await _database;
//     await db.update(
//       'messages',
//       {'server_id': serverId.toString()},
//       where: 'lower(message_id) = ?',
//       whereArgs: [messageId.toLowerCase()],
//     );
//   }

//   Future<int?> getServerId(String messageId) async {
//     final db = await _database;
//     final rows = await db.query(
//       'messages',
//       columns: ['server_id'],
//       where: 'lower(message_id) = ?',
//       whereArgs: [messageId.toLowerCase()],
//       limit: 1,
//     );
//     if (rows.isEmpty) return null;
//     return int.tryParse((rows.first['server_id'] ?? '').toString());
//   }

//   Future<void> deleteCurrent() async {
//     final id = _openFor;
//     await close();
//     if (id == null) return;
//     final path = p.join(await getDatabasesPath(), 'dispatch_chat_$id.db');
//     await deleteDatabase(path);
//   }

//   Future<void> deleteDbFile(String userGuid) async {
//     await close();
//     final path = p.join(
//       await getDatabasesPath(),
//       'dispatch_chat_${userGuid.toLowerCase()}.db',
//     );
//     await deleteDatabase(path);
//   }

//   /// Newest first. Pass [before] to load older messages.
//   Future<List<ChatRecord>> getConversation(
//     String otherGuid, {
//     int limit = 50,
//     DateTime? before,
//   }) async {
//     final db = await _database;
//     final guid = otherGuid.toLowerCase();
//     final rows = await db.query(
//       'messages',
//       where: before == null
//           ? 'conversation_guid = ?'
//           : 'conversation_guid = ? AND utc_timestamp < ?',
//       whereArgs: before == null
//           ? [guid]
//           : [guid, before.toUtc().millisecondsSinceEpoch],
//       orderBy: 'utc_timestamp DESC',
//       limit: limit,
//     );
//     return rows.map(_fromRow).toList();
//   }

//   Future<List<ChatRecord>> getTripMessages(String tripId) async {
//     final db = await _database;
//     final rows = await db.query(
//       'messages',
//       where: 'trip_id = ?',
//       whereArgs: [tripId],
//       orderBy: 'utc_timestamp ASC',
//     );
//     return rows.map(_fromRow).toList();
//   }

//   Future<List<ChatRecord>> search(String text, {String? otherGuid}) async {
//     final db = await _database;
//     final rows = await db.query(
//       'messages',
//       where: otherGuid == null
//           ? 'message_text LIKE ?'
//           : 'message_text LIKE ? AND conversation_guid = ?',
//       whereArgs: otherGuid == null
//           ? ['%$text%']
//           : ['%$text%', otherGuid.toLowerCase()],
//       orderBy: 'utc_timestamp DESC',
//       limit: 100,
//     );
//     return rows.map(_fromRow).toList();
//   }

//   /// Outgoing messages still to be (re)sent.
//   Future<List<ChatRecord>> getUnsent() async {
//     final db = await _database;
//     final rows = await db.query(
//       'messages',
//       where: 'is_outgoing = 1 AND status IN (?, ?)',
//       whereArgs: [MessageStatus.pending.value, MessageStatus.failed.value],
//       orderBy: 'utc_timestamp ASC',
//     );
//     return rows.map(_fromRow).toList();
//   }

//   /// Deletes all messages and media info but keeps the DB file open.
//   Future<void> clearAll() async {
//     final db = await _database;
//     await db.delete('messages');
//     await db.delete('media_files');
//     await db.delete('media_meta');
//     await db.delete('message_media');
//   }

//   /// Deletes only one conversation.
//   Future<void> clearConversation(String otherGuid) async {
//     final db = await _database;
//     final guid = otherGuid.toLowerCase();
//     await db.rawDelete(
//       'DELETE FROM message_media WHERE lower(message_id) IN '
//       '(SELECT lower(message_id) FROM messages WHERE conversation_guid = ?)',
//       [guid],
//     );
//     await db.delete(
//       'messages',
//       where: 'conversation_guid = ?',
//       whereArgs: [guid],
//     );
//   }

//   /// Newest message of every conversation: { conversationGuid(lowercase): ChatRecord }
//   Future<Map<String, ChatRecord>> getLastMessages() async {
//     final db = await _database;
//     final rows = await db.rawQuery('''
//     SELECT m.* FROM messages m
//     JOIN (
//       SELECT conversation_guid, MAX(utc_timestamp) AS ts
//       FROM messages GROUP BY conversation_guid
//     ) x ON m.conversation_guid = x.conversation_guid
//        AND m.utc_timestamp = x.ts
//   ''');
//     return {
//       for (final r in rows) (r['conversation_guid'] as String): _fromRow(r),
//     };
//   }

//   /// Same direction, same text, timestamp within a few seconds.
//   Future<bool> existsSimilar({
//     required String conversationGuid,
//     required bool isOutgoing,
//     required String? text,
//     required DateTime utc,
//     int toleranceMs = 5000,
//   }) async {
//     final db = await _database;
//     final ms = utc.toUtc().millisecondsSinceEpoch;
//     final rows = await db.query(
//       'messages',
//       columns: ['message_id'],
//       where:
//           "conversation_guid = ? AND is_outgoing = ? "
//           "AND IFNULL(message_text, '') = ? "
//           "AND utc_timestamp BETWEEN ? AND ?",
//       whereArgs: [
//         conversationGuid,
//         isOutgoing ? 1 : 0,
//         text ?? '',
//         ms - toleranceMs,
//         ms + toleranceMs,
//       ],
//       limit: 1,
//     );
//     return rows.isNotEmpty;
//   }

//   // ------------------------------------------------------------ MEDIA FILES
//   Future<void> saveMediaPath(
//     String mediaId,
//     String path, {
//     String? fileName,
//   }) async {
//     final db = await _database;
//     await db.insert('media_files', {
//       'media_id': mediaId,
//       'local_path': path,
//       'file_name': fileName,
//       'saved_at': DateTime.now().millisecondsSinceEpoch,
//     }, conflictAlgorithm: ConflictAlgorithm.replace);
//   }

//   /// { mediaId: localPath }
//   Future<Map<String, String>> getAllMediaPaths() async {
//     final db = await _database;
//     final rows = await db.query('media_files');
//     return {
//       for (final r in rows) r['media_id'] as String: r['local_path'] as String,
//     };
//   }

//   // ------------------------------------------------------------ MEDIA META
//   Future<void> saveMediaMeta(String mediaId, String name, int? size) async {
//     final db = await _database;
//     await db.insert('media_meta', {
//       'media_id': mediaId,
//       'file_name': name,
//       'size': size,
//     }, conflictAlgorithm: ConflictAlgorithm.replace);
//   }

//   Future<List<Map<String, Object?>>> getAllMediaMeta() async {
//     final db = await _database;
//     return db.query('media_meta');
//   }

//   // --------------------------------------------------------- MESSAGE MEDIA
//   /// Saves the list of files of one message (replaces the old list).
//   /// [jsons] = one json string per file, in display order.
//   Future<void> saveMessageMedia(String messageId, List<String> jsons) async {
//     final db = await _database;
//     final key = messageId.toLowerCase();
//     await db.transaction((t) async {
//       await t.delete(
//         'message_media',
//         where: 'message_id = ?',
//         whereArgs: [key],
//       );
//       for (var i = 0; i < jsons.length; i++) {
//         await t.insert('message_media', {
//           'message_id': key,
//           'pos': i,
//           'json': jsons[i],
//         });
//       }
//     });
//   }

//   /// All rows, ordered so that files of one message stay in order.
//   Future<List<Map<String, Object?>>> getAllMessageMedia() async {
//     final db = await _database;
//     return db.query('message_media', orderBy: 'message_id, pos');
//   }

//   // ---- mapping ----
//   Map<String, Object?> _toRow(ChatRecord r) {
//     final m = r.packet.metaData;
//     final d = r.packet.data;
//     return {
//       'message_id': m.messageId,
//       'conversation_guid': r.conversationGuid,
//       'trip_id': m.tripId,
//       'trip_number': m.tripNumber,
//       'parent_message_id': m.parentMessageId,
//       'message_type': r.packet.messageType.value,
//       'utc_timestamp': m.utcTimestamp.toUtc().millisecondsSinceEpoch,
//       'message_text': d.Message,
//       'media_id': d.mediaId,
//       'media_type': d.mediaType,
//       'thumbnail': d.thumbnail,
//       'meta_key': r.packet.metaKey,
//       'sender_guid': m.senderGuid,
//       'receiver_guid': m.receiverGuid,
//       'meta_json': jsonEncode(m.toJson()),
//       'data_json': jsonEncode(d.toJson()),
//       'signature': r.packet.signature,
//       'is_outgoing': r.isOutgoing ? 1 : 0,
//       'status': r.status.value,
//       'messageType': d.messageType,
//       'senderName': r.senderName.isNotEmpty
//           ? r.senderName
//           : (d.senderName ?? ''),
//       'sent_by_guid': r.sentByGuid,
//       'server_id': r.serverId,
//     };
//   }

//   ChatRecord _fromRow(Map<String, Object?> row) {
//     final sid = (row['server_id'] ?? '').toString();
//     return ChatRecord(
//       packet: DispatchMessagePacket(
//         metaKey: row['meta_key'] as String,
//         metaData: MetaDataElements.fromJson(
//           jsonDecode(row['meta_json'] as String) as Map<String, dynamic>,
//         ),
//         data: DataElements.fromJson(
//           jsonDecode(row['data_json'] as String) as Map<String, dynamic>,
//         ),
//         messageType: MessageType.fromValue(row['message_type']),
//         signature: row['signature'] as String?,
//       ),
//       isOutgoing: (row['is_outgoing'] as int) == 1,
//       status: MessageStatus.fromValue(row['status'] as int),
//       senderName: (row['senderName'] ?? '').toString(),
//       sentByGuid: (row['sent_by_guid'] ?? '').toString(),
//       serverId: (sid.isEmpty || sid == 'null') ? null : sid,
//     );
//   }

//   Future<bool> existsByServerId(int serverId) async {
//     final db = await _database;

//     final result = await db.query(
//       'messages',
//       columns: ['message_id'],
//       where: 'server_id = ?',
//       whereArgs: [serverId.toString()],
//       limit: 1,
//     );

//     return result.isNotEmpty;
//   }
// }

import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../Model/chat_record.dart';
import '../Model/data_elements.dart';
import '../Messaging/dispatch_message_packet.dart';
import '../Messaging/message_type.dart';
import '../Messaging/meta_data_elements.dart';

/// Local store of DECRYPTED messages (a sender cannot decrypt his own sent packet,
/// so the plain copy must be kept).
///
/// Version 5:
///  - messages.sent_by_guid, messages.server_id (numeric server id, as text)
///  - media_files   : mediaId -> local file path
///  - media_meta    : mediaId -> file name + size
///  - message_media : messageId -> list of files of that message (json per file)
///
/// The upgrade checks every column first, so it is safe whatever version
/// the phone had before. Old messages are never deleted or rewritten.
///
/// message_id rule: NEW rows are stored in lowercase, and EVERY lookup
/// compares lower(message_id). Old rows (any case) are still found.
/// The original-case id is still inside meta_json, so ChatRecord is unchanged.
class MessageDbHelper {
  MessageDbHelper._();
  static final MessageDbHelper instance = MessageDbHelper._();

  Database? _db;
  String? _openFor;

  // ------------------------------------------------------------ LOCK
  // open / close / delete run one after another, never at the same time.
  Future<void> _lock = Future.value();

  Future<T> _serial<T>(Future<T> Function() action) {
    final run = _lock.then((_) => action());
    _lock = run.then<void>((_) {}, onError: (_) {});
    return run;
  }

  Future<Database> get _database async {
    await _lock; // wait if open/close is running
    final db = _db;
    if (db == null) {
      throw StateError('MessageDbHelper.openFor(userGuid) not called');
    }
    return db;
  }

  static const _messagesTable = '''
    CREATE TABLE messages (
      message_id        TEXT PRIMARY KEY,
      conversation_guid TEXT NOT NULL,
      sender_guid       TEXT NOT NULL,
      receiver_guid     TEXT NOT NULL,
      trip_id           TEXT,
      trip_number       TEXT,
      parent_message_id TEXT,
      message_type      INTEGER NOT NULL,
      utc_timestamp     INTEGER NOT NULL,
      message_text      TEXT,
      media_id          TEXT,
      media_type        TEXT,
      thumbnail         TEXT,
      meta_key          TEXT NOT NULL,
      meta_json         TEXT NOT NULL,
      data_json         TEXT NOT NULL,
      signature         TEXT,
      is_outgoing       INTEGER NOT NULL,
      status            INTEGER NOT NULL,
      messageType       TEXT,
      senderName        TEXT,
      sent_by_guid      TEXT,
      server_id         TEXT
    )''';

  static Future<void> _createExtraTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS media_files (
        media_id   TEXT PRIMARY KEY,
        local_path TEXT NOT NULL,
        file_name  TEXT,
        saved_at   INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS media_meta (
        media_id  TEXT PRIMARY KEY,
        file_name TEXT,
        size      INTEGER
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS message_media (
        message_id TEXT NOT NULL,
        pos        INTEGER NOT NULL,
        json       TEXT NOT NULL,
        PRIMARY KEY (message_id, pos)
      )''');
  }

  static Future<void> _createIndexes(Database db) async {
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_conv
      ON messages(conversation_guid, utc_timestamp)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_trip
      ON messages(trip_id)
    ''');
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_server
      ON messages(server_id)
    ''');
    // Speeds up lower(message_id) lookups. Expression indexes need
    // SQLite 3.9+. On a very old phone this fails, which is fine:
    // the queries still work, just without the index.
    try {
      await db.execute('''
        CREATE INDEX IF NOT EXISTS idx_msg_lower
        ON messages(lower(message_id))
      ''');
    } catch (_) {}
  }

  static Future<void> _ensureColumn(
    Database db,
    String table,
    String column,
    String type,
  ) async {
    final cols = await db.rawQuery('PRAGMA table_info($table)');
    final has = cols.any((c) => c['name'] == column);
    if (!has) await db.execute('ALTER TABLE $table ADD COLUMN $column $type');
  }

  // ------------------------------------------------------------ OPEN / CLOSE
  Future<void> openFor(String userGuid) =>
      _serial(() => _openForInternal(userGuid));

  Future<void> close() => _serial(_closeInternal);

  Future<void> _closeInternal() async {
    await _db?.close();
    _db = null;
    _openFor = null;
  }

  Future<void> _openForInternal(String userGuid) async {
    final id = userGuid.toLowerCase();
    if (_db != null && _openFor == id) return;
    await _closeInternal();
    final path = p.join(await getDatabasesPath(), 'dispatch_chat_$id.db');

    _db = await openDatabase(
      path,
      version: 5,
      onCreate: (db, version) async {
        await db.execute(_messagesTable);
        await _createIndexes(db);
        await _createExtraTables(db);
      },
      onUpgrade: (db, oldV, newV) async {
        // Ensure columns introduced in newer versions exist.
        await _ensureColumn(
          db,
          'messages',
          'sender_guid',
          "TEXT NOT NULL DEFAULT ''",
        );
        await _ensureColumn(
          db,
          'messages',
          'receiver_guid',
          "TEXT NOT NULL DEFAULT ''",
        );
        await _ensureColumn(db, 'messages', 'sent_by_guid', 'TEXT');
        await _ensureColumn(db, 'messages', 'server_id', 'TEXT');

        // Create media tables without deleting existing messages.
        await _createExtraTables(db);
        await _createIndexes(db);
      },
      onOpen: (db) async {
        // Safety check on every database open.
        await _createExtraTables(db);
      },
    );

    _openFor = id;
  }

  Future<void> deleteCurrent() => _serial(() async {
    final id = _openFor;
    await _closeInternal();
    if (id == null) return;
    final path = p.join(await getDatabasesPath(), 'dispatch_chat_$id.db');
    await deleteDatabase(path);
  });

  Future<void> deleteDbFile(String userGuid) => _serial(() async {
    await _closeInternal();
    final path = p.join(
      await getDatabasesPath(),
      'dispatch_chat_${userGuid.toLowerCase()}.db',
    );
    await deleteDatabase(path);
  });

  // ------------------------------------------------------------ INSERT
  /// Returns true only when a NEW row was added.
  /// If the message already exists (any id case) nothing is duplicated,
  /// and a missing server_id on the old row is filled in (backfill).
  Future<bool> insert(ChatRecord r) async {
    final db = await _database;
    final row = _toRow(r);
    final id = row['message_id'] as String; // already lowercase
    final newSid = (r.serverId ?? '').toString();
    final hasNewSid = newSid.isNotEmpty && newSid != 'null';

    return db.transaction<bool>((t) async {
      final existing = await t.query(
        'messages',
        columns: ['message_id', 'server_id'],
        where: 'lower(message_id) = ?',
        whereArgs: [id],
        limit: 1,
      );

      if (existing.isNotEmpty) {
        final oldSid = (existing.first['server_id'] ?? '').toString();
        if (hasNewSid && (oldSid.isEmpty || oldSid == 'null')) {
          await t.update(
            'messages',
            {'server_id': newSid},
            where: 'lower(message_id) = ?',
            whereArgs: [id],
          );
        }
        return false;
      }

      final rid = await t.insert(
        'messages',
        row,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      return rid != 0;
    });
  }

  Future<bool> exists(String messageId) async {
    final db = await _database;
    final rows = await db.query(
      'messages',
      columns: ['message_id'],
      where: 'lower(message_id) = ?',
      whereArgs: [messageId.toLowerCase()],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  Future<void> updateStatus(String messageId, MessageStatus status) async {
    final db = await _database;
    await db.update(
      'messages',
      {'status': status.value},
      where: 'lower(message_id) = ?',
      whereArgs: [messageId.toLowerCase()],
    );
  }

  /// After encryption: store the keys/signature that were actually sent.
  Future<void> updateEnvelope(
    String messageId, {
    required String metaKey,
    required String metaJson,
    String? signature,
  }) async {
    final db = await _database;
    await db.update(
      'messages',
      {'meta_key': metaKey, 'meta_json': metaJson, 'signature': signature},
      where: 'lower(message_id) = ?',
      whereArgs: [messageId.toLowerCase()],
    );
  }

  // ------------------------------------------------------------ server id
  Future<void> setServerId(String messageId, int serverId) async {
    final db = await _database;
    await db.update(
      'messages',
      {'server_id': serverId.toString()},
      where: 'lower(message_id) = ?',
      whereArgs: [messageId.toLowerCase()],
    );
  }

  Future<int?> getServerId(String messageId) async {
    final db = await _database;
    final rows = await db.query(
      'messages',
      columns: ['server_id'],
      where: 'lower(message_id) = ?',
      whereArgs: [messageId.toLowerCase()],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return int.tryParse((rows.first['server_id'] ?? '').toString());
  }

  Future<bool> existsByServerId(int serverId) async {
    final db = await _database;
    final result = await db.query(
      'messages',
      columns: ['message_id'],
      where: 'server_id = ?',
      whereArgs: [serverId.toString()],
      limit: 1,
    );
    return result.isNotEmpty;
  }

  // ------------------------------------------------------------ QUERIES
  /// Newest first. Pass [before] to load older messages.
  Future<List<ChatRecord>> getConversation(
    String otherGuid, {
    int limit = 50,
    DateTime? before,
  }) async {
    final db = await _database;
    final guid = otherGuid.toLowerCase();
    final rows = await db.query(
      'messages',
      where: before == null
          ? 'conversation_guid = ?'
          : 'conversation_guid = ? AND utc_timestamp < ?',
      whereArgs: before == null
          ? [guid]
          : [guid, before.toUtc().millisecondsSinceEpoch],
      orderBy: 'utc_timestamp DESC',
      limit: limit,
    );
    return rows.map(_fromRow).toList();
  }

  Future<List<ChatRecord>> getTripMessages(String tripId) async {
    final db = await _database;
    final rows = await db.query(
      'messages',
      where: 'trip_id = ?',
      whereArgs: [tripId],
      orderBy: 'utc_timestamp ASC',
    );
    return rows.map(_fromRow).toList();
  }

  Future<List<ChatRecord>> search(String text, {String? otherGuid}) async {
    final db = await _database;
    final rows = await db.query(
      'messages',
      where: otherGuid == null
          ? 'message_text LIKE ?'
          : 'message_text LIKE ? AND conversation_guid = ?',
      whereArgs: otherGuid == null
          ? ['%$text%']
          : ['%$text%', otherGuid.toLowerCase()],
      orderBy: 'utc_timestamp DESC',
      limit: 100,
    );
    return rows.map(_fromRow).toList();
  }

  /// Outgoing messages still to be (re)sent.
  Future<List<ChatRecord>> getUnsent() async {
    final db = await _database;
    final rows = await db.query(
      'messages',
      where: 'is_outgoing = 1 AND status IN (?, ?)',
      whereArgs: [MessageStatus.pending.value, MessageStatus.failed.value],
      orderBy: 'utc_timestamp ASC',
    );
    return rows.map(_fromRow).toList();
  }

  /// Deletes all messages and media info but keeps the DB file open.
  Future<void> clearAll() async {
    final db = await _database;
    await db.delete('messages');
    await db.delete('media_files');
    await db.delete('media_meta');
    await db.delete('message_media');
  }

  /// Deletes only one conversation.
  Future<void> clearConversation(String otherGuid) async {
    final db = await _database;
    final guid = otherGuid.toLowerCase();
    await db.rawDelete(
      'DELETE FROM message_media WHERE lower(message_id) IN '
      '(SELECT lower(message_id) FROM messages WHERE conversation_guid = ?)',
      [guid],
    );
    await db.delete(
      'messages',
      where: 'conversation_guid = ?',
      whereArgs: [guid],
    );
  }

  /// Newest message of every conversation: { conversationGuid(lowercase): ChatRecord }
  Future<Map<String, ChatRecord>> getLastMessages() async {
    final db = await _database;
    final rows = await db.rawQuery('''
    SELECT m.* FROM messages m
    JOIN (
      SELECT conversation_guid, MAX(utc_timestamp) AS ts
      FROM messages GROUP BY conversation_guid
    ) x ON m.conversation_guid = x.conversation_guid
       AND m.utc_timestamp = x.ts
  ''');
    return {
      for (final r in rows) (r['conversation_guid'] as String): _fromRow(r),
    };
  }

  /// Same direction, same text, timestamp within a few seconds.
  Future<bool> existsSimilar({
    required String conversationGuid,
    required bool isOutgoing,
    required String? text,
    required DateTime utc,
    int toleranceMs = 5000,
  }) async {
    final db = await _database;
    final ms = utc.toUtc().millisecondsSinceEpoch;
    final rows = await db.query(
      'messages',
      columns: ['message_id'],
      where:
          "conversation_guid = ? AND is_outgoing = ? "
          "AND IFNULL(message_text, '') = ? "
          "AND utc_timestamp BETWEEN ? AND ?",
      whereArgs: [
        conversationGuid.toLowerCase(),
        isOutgoing ? 1 : 0,
        text ?? '',
        ms - toleranceMs,
        ms + toleranceMs,
      ],
      limit: 1,
    );
    return rows.isNotEmpty;
  }

  // ------------------------------------------------------------ MEDIA FILES
  Future<void> saveMediaPath(
    String mediaId,
    String path, {
    String? fileName,
  }) async {
    final db = await _database;
    await db.insert('media_files', {
      'media_id': mediaId,
      'local_path': path,
      'file_name': fileName,
      'saved_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// { mediaId: localPath }
  Future<Map<String, String>> getAllMediaPaths() async {
    final db = await _database;
    final rows = await db.query('media_files');
    return {
      for (final r in rows) r['media_id'] as String: r['local_path'] as String,
    };
  }

  /// Local path of one media, or null if it was never saved
  /// (always the case for messages made by the old v1 app).
  Future<String?> getMediaPath(String mediaId) async {
    final db = await _database;
    final rows = await db.query(
      'media_files',
      columns: ['local_path'],
      where: 'media_id = ?',
      whereArgs: [mediaId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['local_path'] as String?;
  }

  /// Use when the file is gone from the phone: the UI then shows "download".
  Future<void> removeMediaPath(String mediaId) async {
    final db = await _database;
    await db.delete('media_files', where: 'media_id = ?', whereArgs: [mediaId]);
  }

  /// Messages that have a media_id but no saved file path.
  /// These are the old v1 messages (or failed downloads) that need a
  /// re-download. Newest first.
  Future<List<ChatRecord>> getMessagesMissingMedia({int limit = 200}) async {
    final db = await _database;
    final rows = await db.rawQuery(
      '''
      SELECT * FROM messages
      WHERE media_id IS NOT NULL AND media_id != ''
        AND media_id NOT IN (SELECT media_id FROM media_files)
      ORDER BY utc_timestamp DESC
      LIMIT ?
      ''',
      [limit],
    );
    return rows.map(_fromRow).toList();
  }

  // ------------------------------------------------------------ MEDIA META
  Future<void> saveMediaMeta(String mediaId, String name, int? size) async {
    final db = await _database;
    await db.insert('media_meta', {
      'media_id': mediaId,
      'file_name': name,
      'size': size,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> getAllMediaMeta() async {
    final db = await _database;
    return db.query('media_meta');
  }

  // --------------------------------------------------------- MESSAGE MEDIA
  /// Saves the list of files of one message (replaces the old list).
  /// [jsons] = one json string per file, in display order.
  /// Keys are lowercase, so match with messageId.toLowerCase().
  Future<void> saveMessageMedia(String messageId, List<String> jsons) async {
    final db = await _database;
    final key = messageId.toLowerCase();
    await db.transaction((t) async {
      await t.delete(
        'message_media',
        where: 'message_id = ?',
        whereArgs: [key],
      );
      for (var i = 0; i < jsons.length; i++) {
        await t.insert('message_media', {
          'message_id': key,
          'pos': i,
          'json': jsons[i],
        });
      }
    });
  }

  /// All rows, ordered so that files of one message stay in order.
  Future<List<Map<String, Object?>>> getAllMessageMedia() async {
    final db = await _database;
    return db.query('message_media', orderBy: 'message_id, pos');
  }

  // ---- mapping ----
  Map<String, Object?> _toRow(ChatRecord r) {
    final m = r.packet.metaData;
    final d = r.packet.data;
    return {
      'message_id': m.messageId.toLowerCase(),
      'conversation_guid': r.conversationGuid,
      'trip_id': m.tripId,
      'trip_number': m.tripNumber,
      'parent_message_id': m.parentMessageId,
      'message_type': r.packet.messageType.value,
      'utc_timestamp': m.utcTimestamp.toUtc().millisecondsSinceEpoch,
      'message_text': d.Message,
      'media_id': d.mediaId,
      'media_type': d.mediaType,
      'thumbnail': d.thumbnail,
      'meta_key': r.packet.metaKey,
      'sender_guid': m.senderGuid,
      'receiver_guid': m.receiverGuid,
      'meta_json': jsonEncode(m.toJson()),
      'data_json': jsonEncode(d.toJson()),
      'signature': r.packet.signature,
      'is_outgoing': r.isOutgoing ? 1 : 0,
      'status': r.status.value,
      'messageType': d.messageType,
      'senderName': r.senderName.isNotEmpty
          ? r.senderName
          : (d.senderName ?? ''),
      'sent_by_guid': r.sentByGuid,
      'server_id': r.serverId,
    };
  }

  ChatRecord _fromRow(Map<String, Object?> row) {
    final sid = (row['server_id'] ?? '').toString();
    return ChatRecord(
      packet: DispatchMessagePacket(
        metaKey: row['meta_key'] as String,
        metaData: MetaDataElements.fromJson(
          jsonDecode(row['meta_json'] as String) as Map<String, dynamic>,
        ),
        data: DataElements.fromJson(
          jsonDecode(row['data_json'] as String) as Map<String, dynamic>,
        ),
        messageType: MessageType.fromValue(row['message_type']),
        signature: row['signature'] as String?,
      ),
      isOutgoing: (row['is_outgoing'] as int) == 1,
      status: MessageStatus.fromValue(row['status'] as int),
      senderName: (row['senderName'] ?? '').toString(),
      sentByGuid: (row['sent_by_guid'] ?? '').toString(),
      serverId: (sid.isEmpty || sid == 'null') ? null : sid,
    );
  }
}
