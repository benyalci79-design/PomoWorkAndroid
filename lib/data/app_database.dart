import 'dart:async';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase({DatabaseFactory? factory, this.customPath})
    : factory = factory ?? databaseFactory;

  final DatabaseFactory factory;
  final String? customPath;
  Database? _database;
  Completer<Database>? _opening;

  Future<Database> get database {
    final existing = _database;
    if (existing != null) return Future.value(existing);
    final opening = _opening;
    if (opening != null) return opening.future;
    final completer = Completer<Database>();
    _opening = completer;
    _open()
        .then((db) {
          _database = db;
          _opening = null;
          completer.complete(db);
        })
        .catchError((Object error, StackTrace stackTrace) {
          _opening = null;
          completer.completeError(error, stackTrace);
        });
    return completer.future;
  }

  Future<Database> _open() async {
    final dbPath =
        customPath ?? p.join(await getDatabasesPath(), 'pomowork.db');
    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 2,
        onConfigure: (db) async {
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await _createSchema(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE sessions ADD COLUMN backgrounded_at INTEGER',
            );
          }
        },
      ),
    );
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  Future<void> _createSchema(Database db) async {
    final batch = db.batch();
    batch.execute('''
      CREATE TABLE settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        display_name TEXT NOT NULL DEFAULT '',
        chess_rating INTEGER,
        chess_rating_set_at INTEGER,
        theme_mode TEXT NOT NULL DEFAULT 'system',
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE plans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        mode TEXT NOT NULL DEFAULT 'standard',
        work_minutes INTEGER NOT NULL DEFAULT 25,
        short_break_minutes INTEGER NOT NULL DEFAULT 5,
        long_break_minutes INTEGER NOT NULL DEFAULT 15,
        long_break_every INTEGER NOT NULL DEFAULT 4,
        total_sets INTEGER NOT NULL DEFAULT 4,
        auto_advance INTEGER NOT NULL DEFAULT 1,
        is_default INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE TABLE plan_steps (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER NOT NULL REFERENCES plans(id) ON DELETE CASCADE,
        step_index INTEGER NOT NULL,
        step_type TEXT NOT NULL,
        duration_minutes INTEGER NOT NULL,
        UNIQUE(plan_id, step_index)
      )
    ''');
    batch.execute('''
      CREATE TABLE sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plan_id INTEGER REFERENCES plans(id) ON DELETE SET NULL,
        plan_name TEXT NOT NULL,
        subject TEXT,
        note TEXT,
        status TEXT NOT NULL DEFAULT 'active',
        auto_advance INTEGER NOT NULL DEFAULT 1,
        current_step_index INTEGER NOT NULL DEFAULT 0,
        started_at INTEGER NOT NULL,
        ended_at INTEGER,
        last_seen_at INTEGER NOT NULL,
        backgrounded_at INTEGER,
        total_work_seconds INTEGER NOT NULL DEFAULT 0,
        total_break_seconds INTEGER NOT NULL DEFAULT 0,
        total_pause_seconds INTEGER NOT NULL DEFAULT 0,
        open_marker INTEGER,
        close_reason TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE UNIQUE INDEX uq_sessions_open
      ON sessions(open_marker) WHERE open_marker = 1
    ''');
    batch.execute('''
      CREATE INDEX idx_sessions_started ON sessions(started_at)
    ''');
    batch.execute('''
      CREATE TABLE session_steps (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
        step_index INTEGER NOT NULL,
        step_type TEXT NOT NULL,
        planned_seconds INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending',
        started_at INTEGER,
        ended_at INTEGER,
        elapsed_ms INTEGER NOT NULL DEFAULT 0,
        resumed_at INTEGER,
        actual_seconds INTEGER NOT NULL DEFAULT 0,
        chess_declined_at INTEGER,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        UNIQUE(session_id, step_index)
      )
    ''');
    batch.execute('''
      CREATE INDEX idx_session_steps_status
      ON session_steps(session_id, status)
    ''');
    batch.execute('''
      CREATE INDEX idx_session_steps_started
      ON session_steps(started_at)
    ''');
    batch.execute('''
      CREATE TABLE session_pauses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
        step_id INTEGER REFERENCES session_steps(id) ON DELETE SET NULL,
        started_at INTEGER NOT NULL,
        ended_at INTEGER,
        duration_seconds INTEGER NOT NULL DEFAULT 0,
        reason TEXT NOT NULL DEFAULT 'manual'
      )
    ''');
    batch.execute('''
      CREATE INDEX idx_session_pauses_session
      ON session_pauses(session_id, started_at)
    ''');
    batch.execute('''
      CREATE TABLE chess_entries (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        session_id INTEGER REFERENCES sessions(id) ON DELETE CASCADE,
        session_step_id INTEGER REFERENCES session_steps(id) ON DELETE CASCADE,
        result TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT 'break',
        mode_minutes INTEGER NOT NULL,
        rating_before INTEGER NOT NULL,
        rating_delta INTEGER NOT NULL,
        rating_after INTEGER NOT NULL,
        created_at INTEGER NOT NULL
      )
    ''');
    batch.execute('''
      CREATE UNIQUE INDEX uq_chess_entries_step
      ON chess_entries(session_step_id) WHERE session_step_id IS NOT NULL
    ''');
    batch.execute('''
      CREATE INDEX idx_chess_entries_created
      ON chess_entries(created_at)
    ''');
    batch.insert('settings', {
      'id': 1,
      'display_name': '',
      'theme_mode': 'system',
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await batch.commit(noResult: true);
  }
}
