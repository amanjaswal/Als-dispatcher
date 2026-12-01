import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../Model/contactList.dart';

class ContactDbHelper {
  static final ContactDbHelper instance = ContactDbHelper._();
  ContactDbHelper._();

  Database? _db;

  Future<Database> get database async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'chat.db');
    return openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE contacts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            userId TEXT NOT NULL UNIQUE,
            name TEXT,
            guid TEXT,
            appName TEXT,
            contactType TEXT,
            currentpublickey TEXT,
            lastMessage TEXT,
            lastMessageUtcTime TEXT
          )
        ''');
      },
    );
  }

  Future<void> insertContact(Map<String, dynamic> contact) async {
    final db = await database;
    await db.insert(
      'contacts',
      contact,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertContacts(List<ContactListModelItem> list) async {
    final db = await database;
    final batch = db.batch();
    for (final c in list) {
      batch.insert(
        'contacts',
        c.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore, // or replace
      );
    }
    await batch.commit(noResult: true);
  }

  Future<List<ContactListModelItem>> getContacts() async {
    final db = await database;
    final rows = await db.query('contacts', orderBy: 'name COLLATE NOCASE');
    return rows.map(ContactListModelItem.fromMap).toList();
  }

  Future<void> clearContacts() async {
    final db = await database;
    await db.delete('contacts');
  }

  // Future<void> replaceAll(List<ContactListModelItem> contacts) async {
  //   final db = await database;
  //   await db.transaction((txn) async {
  //     await txn.delete('contacts');
  //     final batch = txn.batch();
  //     for (final c in contacts) {
  //       batch.insert(
  //         'contacts',
  //         c.toMap(),
  //         conflictAlgorithm: ConflictAlgorithm.replace,
  //       );
  //     }
  //     await batch.commit(noResult: true);
  //   });
  // }

  // contact_list.dart  ->  class ContactDbHelper

  Future<void> updateLastMessages(Map<String, String> texts) async {
    final db = await database;
    final batch = db.batch();
    texts.forEach((guid, text) {
      batch.update(
        'contacts',
        {'lastMessage': text},
        where: 'lower(guid) = ?',
        whereArgs: [guid.toLowerCase()],
      );
    });
    await batch.commit(noResult: true);
  }

  Future<Map<String, String>> getLastMessageMap() async {
    final db = await database;
    final rows = await db.query('contacts', columns: ['guid', 'lastMessage']);
    return {
      for (final r in rows)
        if ((r['lastMessage'] as String?)?.isNotEmpty ?? false)
          (r['guid'] as String).toLowerCase(): r['lastMessage'] as String,
    };
  }

  Future<void> replaceAll(List<ContactListModelItem> contacts) async {
    final db = await database;
    final old = await getLastMessageMap(); // keep last messages across login
    await db.transaction((txn) async {
      await txn.delete('contacts');
      final batch = txn.batch();
      for (final c in contacts) {
        final row = Map<String, dynamic>.from(c.toMap());
        final last = (row['lastMessage'] as String?) ?? '';
        if (last.isEmpty) {
          row['lastMessage'] =
              old[(row['guid'] ?? '').toString().toLowerCase()];
        }
        batch.insert(
          'contacts',
          row,
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    });
  }
}
