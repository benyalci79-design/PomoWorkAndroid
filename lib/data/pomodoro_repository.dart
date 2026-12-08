import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

import 'app_database.dart';
import 'models.dart';

class PomodoroRepository {
  PomodoroRepository(this.appDatabase, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final AppDatabase appDatabase;
  final DateTime Function() _clock;

  DateTime get _now => _clock();

  Future<Database> get _db => appDatabase.database;

  Future<void> initialize() async {
    await _db;
    await _ensureSeed();
  }

  Future<void> _ensureSeed() async {
    final db = await _db;
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM plans'),
        ) ??
        0;
    if (count == 0) {
      await _insertDefaultPlan(db);
    }
  }

  Future<void> _insertDefaultPlan(DatabaseExecutor db) async {
    final now = dateTimeToMs(_now)!;
    final planId = await db.insert('plans', {
      'name': 'Klasik 25/5',
      'mode': 'standard',
      'work_minutes': 25,
      'short_break_minutes': 5,
      'long_break_minutes': 15,
      'long_break_every': 4,
      'total_sets': 4,
      'auto_advance': 1,
      'is_default': 1,
      'created_at': now,
      'updated_at': now,
    });
    final steps = _standardSteps(25, 5, 15, 4, 4);
    for (final step in steps) {
      await db.insert('plan_steps', {
        'plan_id': planId,
        'step_index': step.index,
        'step_type': step.type,
        'duration_minutes': step.durationMinutes,
      });
    }
  }

  List<PlanStep> _standardSteps(
    int work,
    int shortBreak,
    int longBreak,
    int every,
    int sets,
  ) {
    final steps = <PlanStep>[];
    var index = 0;
    for (var set = 1; set <= sets; set++) {
      steps.add(
        PlanStep(
          planId: 0,
          index: index++,
          type: StepType.work,
          durationMinutes: work,
        ),
      );
      final isLong = set % every == 0 || set == sets;
      steps.add(
        PlanStep(
          planId: 0,
          index: index++,
          type: isLong ? StepType.longBreak : StepType.shortBreak,
          durationMinutes: isLong ? longBreak : shortBreak,
        ),
      );
    }
    return steps;
  }

  Future<AppSettings> getSettings() async {
    final db = await _db;
    final rows = await db.query('settings', where: 'id = 1', limit: 1);
    if (rows.isEmpty) {
      throw AppException('Ayarlar bulunamadı.');
    }
    return AppSettings.fromRow(rows.first);
  }

  Future<void> saveDisplayName(String name) async {
    final value = name.trim();
    if (value.length < 2 || value.length > 80) {
      throw AppException('Ad en az 2, en fazla 80 karakter olmalıdır.');
    }
    final db = await _db;
    await db.update('settings', {'display_name': value}, where: 'id = 1');
  }

  Future<void> saveThemeMode(String mode) async {
    if (!['system', 'light', 'dark'].contains(mode)) {
      throw AppException('Geçersiz tema seçimi.');
    }
    final db = await _db;
    await db.update('settings', {'theme_mode': mode}, where: 'id = 1');
  }

  Future<List<WorkPlan>> getPlans() async {
    final db = await _db;
    final planRows = await db.query(
      'plans',
      orderBy: 'is_default DESC, updated_at DESC, id DESC',
    );
    if (planRows.isEmpty) return [];
    final ids = planRows.map((row) => row['id'] as int).toList();
    final placeholders = List.filled(ids.length, '?').join(',');
    final stepRows = await db.query(
      'plan_steps',
      where: 'plan_id IN ($placeholders)',
      whereArgs: ids,
      orderBy: 'plan_id ASC, step_index ASC',
    );
    final stepsByPlan = <int, List<PlanStep>>{};
    for (final row in stepRows) {
      final step = PlanStep.fromRow(row);
      stepsByPlan.putIfAbsent(step.planId, () => []).add(step);
    }
    return planRows.map((row) {
      final id = row['id'] as int;
      return WorkPlan(
        id: id,
        name: row['name'] as String,
        mode: row['mode'] as String,
        autoAdvance: (row['auto_advance'] as int? ?? 1) == 1,
        isDefault: (row['is_default'] as int? ?? 0) == 1,
        workMinutes: row['work_minutes'] as int? ?? 25,
        shortBreakMinutes: row['short_break_minutes'] as int? ?? 5,
        longBreakMinutes: row['long_break_minutes'] as int? ?? 15,
        longBreakEvery: row['long_break_every'] as int? ?? 4,
        totalSets: row['total_sets'] as int? ?? 4,
        steps: stepsByPlan[id] ?? [],
      );
    }).toList();
  }

  Future<WorkPlan> savePlan(WorkPlan input) async {
    final name = input.name.trim();
    if (name.length < 2 || name.length > 100) {
      throw AppException('Plan adı en az 2, en fazla 100 karakter olmalıdır.');
    }
    var steps = input.steps;
    if (input.mode == 'standard') {
      steps = _standardSteps(
        input.workMinutes,
        input.shortBreakMinutes,
        input.longBreakMinutes,
        input.longBreakEvery,
        input.totalSets,
      );
    }
    if (input.longBreakEvery < 1 || input.longBreakEvery > 20) {
      throw AppException('Uzun ara sıklığı 1-20 set arasında olmalıdır.');
    }
    if (input.mode == 'standard') {
      if (input.workMinutes < 1 ||
          input.workMinutes > 180 ||
          input.shortBreakMinutes < 1 ||
          input.shortBreakMinutes > 120 ||
          input.longBreakMinutes < 1 ||
          input.longBreakMinutes > 120 ||
          input.totalSets < 1 ||
          input.totalSets > 20) {
        throw AppException('Standart plan süreleri geçersiz.');
      }
    }
    if (steps.isEmpty) {
      throw AppException('Planda en az bir adım olmalıdır.');
    }
    if (steps.length > 40) {
      throw AppException('En fazla 40 adım tanımlanabilir.');
    }
    var workCount = 0;
    final normalized = <PlanStep>[];
    for (var i = 0; i < steps.length; i++) {
      final step = steps[i];
      if (![
        StepType.work,
        StepType.shortBreak,
        StepType.longBreak,
      ].contains(step.type)) {
        throw AppException('${i + 1}. adımın türü geçersiz.');
      }
      final max = step.isWork ? 180 : 120;
      if (step.durationMinutes < 1 || step.durationMinutes > max) {
        throw AppException('${i + 1}. adımın süresi 1-$max dakika olmalıdır.');
      }
      if (step.isWork) workCount++;
      normalized.add(
        PlanStep(
          planId: input.id ?? 0,
          index: i,
          type: step.type,
          durationMinutes: step.durationMinutes,
        ),
      );
    }
    if (workCount == 0) {
      throw AppException('Planda en az bir çalışma adımı olmalıdır.');
    }

    final db = await _db;
    final now = dateTimeToMs(_now)!;
    final planId = await db.transaction<int>((txn) async {
      final duplicate = await txn.query(
        'plans',
        columns: ['id'],
        where: input.id == null ? 'name = ?' : 'name = ? AND id <> ?',
        whereArgs: input.id == null ? [name] : [name, input.id],
        limit: 1,
      );
      if (duplicate.isNotEmpty) {
        throw AppException('Bu isimde bir plan zaten var.');
      }
      final count =
          Sqflite.firstIntValue(
            await txn.rawQuery('SELECT COUNT(*) FROM plans'),
          ) ??
          0;
      if (input.id == null && count >= 50) {
        throw AppException('En fazla 50 plan kaydedebilirsiniz.');
      }
      var makeDefault = input.isDefault;
      if (count == 0) makeDefault = true;

      final firstWork = normalized.firstWhere((step) => step.isWork);
      final shortBreaks = normalized
          .where((step) => step.type == StepType.shortBreak)
          .toList();
      final longBreaks = normalized
          .where((step) => step.type == StepType.longBreak)
          .toList();
      final fields = <String, Object?>{
        'name': name,
        'mode': input.mode,
        'work_minutes': firstWork.durationMinutes,
        'short_break_minutes': input.mode == 'standard'
            ? input.shortBreakMinutes
            : (shortBreaks.isEmpty ? 5 : shortBreaks.first.durationMinutes),
        'long_break_minutes': input.mode == 'standard'
            ? input.longBreakMinutes
            : (longBreaks.isEmpty ? 15 : longBreaks.first.durationMinutes),
        'long_break_every': input.longBreakEvery,
        'total_sets': workCount,
        'auto_advance': input.autoAdvance ? 1 : 0,
        'is_default': makeDefault ? 1 : 0,
        'updated_at': now,
      };
      int savedId;
      if (input.id == null) {
        fields['created_at'] = now;
        savedId = await txn.insert('plans', fields);
      } else {
        savedId = input.id!;
        final updated = await txn.update(
          'plans',
          fields,
          where: 'id = ?',
          whereArgs: [savedId],
        );
        if (updated == 0) throw AppException('Plan bulunamadı.');
        await txn.delete(
          'plan_steps',
          where: 'plan_id = ?',
          whereArgs: [savedId],
        );
      }
      for (var i = 0; i < normalized.length; i++) {
        await txn.insert('plan_steps', {
          'plan_id': savedId,
          'step_index': i,
          'step_type': normalized[i].type,
          'duration_minutes': normalized[i].durationMinutes,
        });
      }
      if (makeDefault) {
        await txn.update('plans', {'is_default': 0});
        await txn.update(
          'plans',
          {'is_default': 1},
          where: 'id = ?',
          whereArgs: [savedId],
        );
      } else {
        final defaults =
            Sqflite.firstIntValue(
              await txn.rawQuery(
                'SELECT COUNT(*) FROM plans WHERE is_default = 1',
              ),
            ) ??
            0;
        if (defaults == 0) {
          await txn.update(
            'plans',
            {'is_default': 1},
            where: 'id = ?',
            whereArgs: [savedId],
          );
        }
      }
      return savedId;
    });

    final plans = await getPlans();
    return plans.firstWhere((plan) => plan.id == planId);
  }

  Future<void> deletePlan(int planId) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('plans', where: 'id = ?', whereArgs: [planId]);
      final defaults =
          Sqflite.firstIntValue(
            await txn.rawQuery(
              'SELECT COUNT(*) FROM plans WHERE is_default = 1',
            ),
          ) ??
          0;
      if (defaults == 0) {
        final latest = await txn.query(
          'plans',
          orderBy: 'updated_at DESC',
          limit: 1,
        );
        if (latest.isNotEmpty) {
          await txn.update(
            'plans',
            {'is_default': 1},
            where: 'id = ?',
            whereArgs: [latest.first['id']],
          );
        }
      }
    });
  }

  Future<void> setDefaultPlan(int planId) async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.update('plans', {'is_default': 0});
      final updated = await txn.update(
        'plans',
        {'is_default': 1},
        where: 'id = ?',
        whereArgs: [planId],
      );
      if (updated == 0) throw AppException('Plan bulunamadı.');
    });
  }

  Future<SessionSnapshot> sync() async {
    final now = _now;
    final db = await _db;
    await db.transaction((txn) async {
      final row = await _openSessionRow(txn);
      if (row == null) return;
      await _reconcile(txn, row, now);
      final fresh = await _openSessionRow(txn);
      if (fresh != null) {
        await txn.update(
          'sessions',
          {
            'last_seen_at': dateTimeToMs(now),
            'backgrounded_at': null,
            'updated_at': dateTimeToMs(now),
          },
          where: 'id = ?',
          whereArgs: [fresh['id']],
        );
      }
    });
    return _snapshot(now);
  }

  Future<void> markBackgrounded() async {
    final db = await _db;
    final nowMs = dateTimeToMs(_now);
    final row = await _openSessionRow(db);
    if (row == null) return;
    await db.update(
      'sessions',
      {'backgrounded_at': nowMs, 'last_seen_at': nowMs, 'updated_at': nowMs},
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  Future<SessionSnapshot> startSession({
    required int planId,
    String? subject,
    String? note,
  }) async {
    final plans = await getPlans();
    WorkPlan? plan;
    for (final item in plans) {
      if (item.id == planId) {
        plan = item;
        break;
      }
    }
    if (plan == null) throw AppException('Plan bulunamadı.');
    final selectedPlan = plan;
    if (selectedPlan.steps.isEmpty) {
      throw AppException('Planda adım bulunmuyor.');
    }
    final now = _now;
    final nowMs = dateTimeToMs(now)!;
    final db = await _db;
    await db.transaction((txn) async {
      final open = await _openSessionRow(txn);
      if (open != null) {
        throw AppException('Zaten devam eden bir oturumunuz var.');
      }
      final sessionId = await txn.insert('sessions', {
        'plan_id': planId,
        'plan_name': selectedPlan.name,
        'subject': _normalizeOptional(subject, 100),
        'note': _normalizeOptional(note, 2000),
        'status': SessionStatus.active,
        'auto_advance': selectedPlan.autoAdvance ? 1 : 0,
        'current_step_index': 0,
        'started_at': nowMs,
        'last_seen_at': nowMs,
        'open_marker': 1,
        'created_at': nowMs,
        'updated_at': nowMs,
      });
      for (var i = 0; i < selectedPlan.steps.length; i++) {
        final step = selectedPlan.steps[i];
        await txn.insert('session_steps', {
          'session_id': sessionId,
          'step_index': i,
          'step_type': step.type,
          'planned_seconds': step.durationMinutes * 60,
          'status': SessionStepStatus.pending,
          'created_at': nowMs,
          'updated_at': nowMs,
        });
      }
      await _startStepAt(txn, sessionId, 0, now);
    });
    return _snapshot(now);
  }

  Future<SessionSnapshot> pauseSession() async {
    final now = _now;
    final db = await _db;
    await db.transaction((txn) async {
      final row = await _openSessionRow(txn);
      if (row == null) throw AppException('Devam eden oturum yok.');
      await _reconcile(txn, row, now);
      final fresh = await _openSessionRow(txn);
      if (fresh != null && fresh['status'] == SessionStatus.active) {
        await _pauseAt(txn, fresh, now, 'manual');
        await txn.update(
          'sessions',
          {'last_seen_at': dateTimeToMs(now)},
          where: 'id = ?',
          whereArgs: [fresh['id']],
        );
      }
    });
    return _snapshot(now);
  }

  Future<SessionSnapshot> resumeSession() async {
    final now = _now;
    final db = await _db;
    await db.transaction((txn) async {
      final row = await _openSessionRow(txn);
      if (row == null) throw AppException('Devam eden oturum yok.');
      if (row['status'] != SessionStatus.paused) return;
      await _closeOpenPause(txn, row['id'] as int, now);
      final current = await _currentStepRow(txn, row);
      if (current == null) {
        await _advanceToNext(txn, row, now);
      } else if (current['status'] == SessionStepStatus.paused) {
        await txn.update(
          'session_steps',
          {
            'status': SessionStepStatus.active,
            'resumed_at': dateTimeToMs(now),
            'updated_at': dateTimeToMs(now),
          },
          where: 'id = ?',
          whereArgs: [current['id']],
        );
        await txn.update(
          'sessions',
          {'status': SessionStatus.active, 'last_seen_at': dateTimeToMs(now)},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      } else if (current['status'] == SessionStepStatus.pending) {
        await _startStepAt(
          txn,
          row['id'] as int,
          current['step_index'] as int,
          now,
        );
        await txn.update(
          'sessions',
          {'last_seen_at': dateTimeToMs(now)},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      } else {
        await _advanceToNext(txn, row, now);
      }
    });
    return _snapshot(now);
  }

  Future<SessionSnapshot> skipStep() async {
    final now = _now;
    final db = await _db;
    await db.transaction((txn) async {
      final row = await _openSessionRow(txn);
      if (row == null) throw AppException('Devam eden oturum yok.');
      await _reconcile(txn, row, now);
      final fresh = await _openSessionRow(txn);
      if (fresh == null) return;
      await _closeOpenPause(txn, fresh['id'] as int, now);
      final current = await _currentStepRow(txn, fresh);
      if (current != null) {
        if (current['status'] == SessionStepStatus.active) {
          await _completeStepAt(txn, current, now, skipped: true);
        } else if (current['status'] == SessionStepStatus.paused) {
          await _finalizePausedStep(txn, current, now, skipped: true);
        } else if (current['status'] == SessionStepStatus.pending) {
          await txn.update(
            'session_steps',
            {
              'status': SessionStepStatus.skipped,
              'ended_at': dateTimeToMs(now),
              'actual_seconds': 0,
              'updated_at': dateTimeToMs(now),
            },
            where: 'id = ?',
            whereArgs: [current['id']],
          );
        }
        await _advanceToNext(txn, fresh, now);
        await txn.update(
          'sessions',
          {'last_seen_at': dateTimeToMs(now)},
          where: 'id = ?',
          whereArgs: [fresh['id']],
        );
      }
    });
    return _snapshot(now);
  }

  Future<SessionSnapshot> finishSession() async {
    final now = _now;
    final db = await _db;
    await db.transaction((txn) async {
      final row = await _openSessionRow(txn);
      if (row == null) throw AppException('Devam eden oturum yok.');
      await _reconcile(txn, row, now);
      final fresh = await _openSessionRow(txn);
      if (fresh == null) return;
      await _closeOpenPause(txn, fresh['id'] as int, now);
      final current = await _currentStepRow(txn, fresh);
      if (current != null) {
        if (current['status'] == SessionStepStatus.active) {
          await _completeStepAt(txn, current, now, partial: true);
        } else if (current['status'] == SessionStepStatus.paused) {
          await _finalizePausedStep(txn, current, now, partial: true);
        }
      }
      await txn.update(
        'sessions',
        {
          'status': SessionStatus.completed,
          'ended_at': dateTimeToMs(now),
          'last_seen_at': dateTimeToMs(now),
          'open_marker': null,
          'close_reason': 'manual',
          'updated_at': dateTimeToMs(now),
        },
        where: 'id = ?',
        whereArgs: [fresh['id']],
      );
      await _updateTotals(txn, fresh['id'] as int);
    });
    return _snapshot(now);
  }

  Future<SessionSnapshot> updateSessionMeta(
    int sessionId, {
    required String? subject,
    required String? note,
  }) async {
    final db = await _db;
    await db.update(
      'sessions',
      {
        'subject': _normalizeOptional(subject, 100),
        'note': _normalizeOptional(note, 2000),
        'updated_at': dateTimeToMs(_now),
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
    return _snapshot(_now);
  }

  Future<void> deleteSession(int sessionId) async {
    final db = await _db;
    final rows = await db.query(
      'sessions',
      columns: ['open_marker'],
      where: 'id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );
    if (rows.isEmpty) throw AppException('Oturum bulunamadı.');
    if (rows.first['open_marker'] != null) {
      throw AppException('Devam eden oturum silinemez.');
    }
    await db.delete('sessions', where: 'id = ?', whereArgs: [sessionId]);
  }

  Future<SessionSnapshot> _snapshot(DateTime now) async {
    final db = await _db;
    final openRow = await _openSessionRow(db);
    WorkSession? open;
    WorkSession? last;
    if (openRow != null) {
      open = await _hydrateSession(db, openRow);
    } else {
      final rows = await db.query(
        'sessions',
        where: "open_marker IS NULL AND status IN ('completed','abandoned')",
        orderBy: 'ended_at DESC, id DESC',
        limit: 1,
      );
      if (rows.isNotEmpty) {
        last = await _hydrateSession(db, rows.first);
      }
    }
    final chess = await chessSummary();
    return SessionSnapshot(
      session: open,
      lastSession: last,
      chess: chess,
      now: now,
    );
  }

  Future<Map<String, Object?>?> _openSessionRow(DatabaseExecutor db) async {
    final rows = await db.query('sessions', where: 'open_marker = 1', limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<WorkSession> _hydrateSession(
    DatabaseExecutor db,
    Map<String, Object?> row,
  ) async {
    final sessionId = row['id'] as int;
    final stepRows = await db.query(
      'session_steps',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'step_index ASC',
    );
    final chessRows = await db.query(
      'chess_entries',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'created_at DESC',
    );
    final chessByStep = <int, ChessEntry>{};
    for (final chessRow in chessRows) {
      final entry = _chessEntryFromRow(chessRow);
      if (entry.stepId != null) chessByStep[entry.stepId!] = entry;
    }
    final steps = stepRows
        .map(
          (stepRow) => SessionStep.fromRow(
            stepRow,
            chess: chessByStep[stepRow['id'] as int],
          ),
        )
        .toList();
    final pauseRows = await db.query(
      'session_pauses',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'started_at ASC',
    );
    return WorkSession.fromRow(
      row,
      steps: steps,
      pauses: pauseRows.map(PauseRecord.fromRow).toList(),
    );
  }

  Future<Map<String, Object?>?> _currentStepRow(
    DatabaseExecutor db,
    Map<String, Object?> session,
  ) async {
    final rows = await db.query(
      'session_steps',
      where: 'session_id = ? AND step_index = ?',
      whereArgs: [session['id'], session['current_step_index']],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> _reconcile(
    DatabaseExecutor txn,
    Map<String, Object?> session,
    DateTime now,
  ) async {
    if (session['status'] != SessionStatus.active) return;
    final lastSeen = dateTimeFromMs(session['last_seen_at'] as int?) ?? now;
    final backgrounded = session['backgrounded_at'] != null;
    final silence = now.difference(lastSeen).inMilliseconds;
    const inactivityMs = 5 * 60 * 1000;
    const abandonMs = 12 * 60 * 60 * 1000;
    if (silence > abandonMs) {
      await _advanceDue(txn, session, lastSeen);
      final fresh = await _sessionById(txn, session['id'] as int);
      if (fresh != null && fresh['status'] == SessionStatus.active) {
        await _abandonAt(txn, fresh, lastSeen, 'inactivity');
      }
      return;
    }
    // Uygulama arka plana alındıysa süre akışı devam eder; yalnızca
    // gerçekten terk edilmiş/askıda kalmış ön plan oturumları duraklatılır.
    if (!backgrounded && silence > inactivityMs) {
      await _advanceDue(txn, session, lastSeen);
      final fresh = await _sessionById(txn, session['id'] as int);
      if (fresh != null && fresh['status'] == SessionStatus.active) {
        await _pauseAt(txn, fresh, lastSeen, 'inactivity');
      }
      return;
    }
    await _advanceDue(txn, session, now);
  }

  Future<Map<String, Object?>?> _sessionById(
    DatabaseExecutor db,
    int id,
  ) async {
    final rows = await db.query(
      'sessions',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  DateTime? _stepDeadline(Map<String, Object?> step) {
    if (step['status'] != SessionStepStatus.active) return null;
    final resumed = dateTimeFromMs(step['resumed_at'] as int?);
    if (resumed == null) return null;
    final remaining = math.max(
      0,
      (step['planned_seconds'] as int) * 1000 -
          (step['elapsed_ms'] as int? ?? 0),
    );
    return resumed.add(Duration(milliseconds: remaining));
  }

  int _segmentMs(Map<String, Object?> step, DateTime at) {
    final resumed = dateTimeFromMs(step['resumed_at'] as int?);
    if (resumed == null) return 0;
    return math.max(0, at.difference(resumed).inMilliseconds);
  }

  Future<void> _advanceDue(
    DatabaseExecutor txn,
    Map<String, Object?> session,
    DateTime until,
  ) async {
    final total =
        Sqflite.firstIntValue(
          await txn.rawQuery(
            'SELECT COUNT(*) FROM session_steps WHERE session_id = ?',
            [session['id']],
          ),
        ) ??
        0;
    var guard = 0;
    var currentIndex = session['current_step_index'] as int;
    var autoAdvance = (session['auto_advance'] as int? ?? 1) == 1;
    while (guard++ < 250) {
      final fresh = await _sessionById(txn, session['id'] as int);
      if (fresh == null || fresh['status'] != SessionStatus.active) return;
      final current = await _currentStepRow(txn, fresh);
      if (current == null || current['status'] != SessionStepStatus.active) {
        return;
      }
      final deadline = _stepDeadline(current);
      if (deadline == null || deadline.isAfter(until)) return;
      await _completeStepAt(txn, current, deadline);
      final nextIndex = currentIndex + 1;
      if (nextIndex >= total) {
        await _completeSessionAt(txn, fresh, deadline, 'finished');
        return;
      }
      currentIndex = nextIndex;
      await txn.update(
        'sessions',
        {'current_step_index': nextIndex, 'updated_at': dateTimeToMs(until)},
        where: 'id = ?',
        whereArgs: [session['id']],
      );
      if (autoAdvance) {
        await _startStepAt(txn, session['id'] as int, nextIndex, deadline);
        continue;
      }
      await txn.update(
        'sessions',
        {
          'status': SessionStatus.paused,
          'current_step_index': nextIndex,
          'updated_at': dateTimeToMs(until),
        },
        where: 'id = ?',
        whereArgs: [session['id']],
      );
      await txn.insert('session_pauses', {
        'session_id': session['id'],
        'step_id': null,
        'started_at': dateTimeToMs(deadline),
        'reason': 'step_end',
      });
      return;
    }
  }

  Future<void> _completeStepAt(
    DatabaseExecutor txn,
    Map<String, Object?> step,
    DateTime at, {
    bool skipped = false,
    bool partial = false,
  }) async {
    final plannedMs = (step['planned_seconds'] as int) * 1000;
    final elapsed = math.min(
      ((step['elapsed_ms'] as int? ?? 0) + _segmentMs(step, at)),
      plannedMs,
    );
    final status = skipped
        ? SessionStepStatus.skipped
        : (partial ? SessionStepStatus.partial : SessionStepStatus.completed);
    final actual = status == SessionStepStatus.completed
        ? step['planned_seconds'] as int
        : math.min(step['planned_seconds'] as int, elapsed ~/ 1000);
    await txn.update(
      'session_steps',
      {
        'status': status,
        'ended_at': dateTimeToMs(at),
        'elapsed_ms': elapsed,
        'resumed_at': null,
        'actual_seconds': actual,
        'updated_at': dateTimeToMs(at),
      },
      where: 'id = ?',
      whereArgs: [step['id']],
    );
  }

  Future<void> _finalizePausedStep(
    DatabaseExecutor txn,
    Map<String, Object?> step,
    DateTime at, {
    bool skipped = false,
    bool partial = false,
  }) async {
    final plannedSeconds = step['planned_seconds'] as int;
    final elapsed = math.min(
      (step['elapsed_ms'] as int? ?? 0),
      plannedSeconds * 1000,
    );
    final status = skipped
        ? SessionStepStatus.skipped
        : (partial ? SessionStepStatus.partial : SessionStepStatus.completed);
    final actual = math.min(plannedSeconds, elapsed ~/ 1000);
    await txn.update(
      'session_steps',
      {
        'status': status,
        'ended_at': dateTimeToMs(at),
        'elapsed_ms': elapsed,
        'resumed_at': null,
        'actual_seconds': actual,
        'updated_at': dateTimeToMs(at),
      },
      where: 'id = ?',
      whereArgs: [step['id']],
    );
  }

  Future<void> _startStepAt(
    DatabaseExecutor txn,
    int sessionId,
    int index,
    DateTime at,
  ) async {
    await txn.update(
      'session_steps',
      {
        'status': SessionStepStatus.active,
        'started_at': dateTimeToMs(at),
        'ended_at': null,
        'elapsed_ms': 0,
        'resumed_at': dateTimeToMs(at),
        'actual_seconds': 0,
        'updated_at': dateTimeToMs(at),
      },
      where: 'session_id = ? AND step_index = ?',
      whereArgs: [sessionId, index],
    );
    await txn.update(
      'sessions',
      {
        'status': SessionStatus.active,
        'current_step_index': index,
        'updated_at': dateTimeToMs(at),
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<void> _advanceToNext(
    DatabaseExecutor txn,
    Map<String, Object?> session,
    DateTime at,
  ) async {
    final total =
        Sqflite.firstIntValue(
          await txn.rawQuery(
            'SELECT COUNT(*) FROM session_steps WHERE session_id = ?',
            [session['id']],
          ),
        ) ??
        0;
    final next = (session['current_step_index'] as int) + 1;
    if (next >= total) {
      await _completeSessionAt(txn, session, at, 'finished');
      return;
    }
    await txn.update(
      'sessions',
      {'current_step_index': next, 'updated_at': dateTimeToMs(at)},
      where: 'id = ?',
      whereArgs: [session['id']],
    );
    await _startStepAt(txn, session['id'] as int, next, at);
  }

  Future<void> _pauseAt(
    DatabaseExecutor txn,
    Map<String, Object?> session,
    DateTime at,
    String reason,
  ) async {
    final step = await _currentStepRow(txn, session);
    if (step != null && step['status'] == SessionStepStatus.active) {
      final plannedMs = (step['planned_seconds'] as int) * 1000;
      final elapsed = math.min(
        ((step['elapsed_ms'] as int? ?? 0) + _segmentMs(step, at)),
        plannedMs,
      );
      await txn.update(
        'session_steps',
        {
          'status': SessionStepStatus.paused,
          'elapsed_ms': elapsed,
          'resumed_at': null,
          'actual_seconds': math.min(
            step['planned_seconds'] as int,
            elapsed ~/ 1000,
          ),
          'updated_at': dateTimeToMs(at),
        },
        where: 'id = ?',
        whereArgs: [step['id']],
      );
    }
    await _closeOpenPause(txn, session['id'] as int, at);
    await txn.insert('session_pauses', {
      'session_id': session['id'],
      'step_id': step?['id'],
      'started_at': dateTimeToMs(at),
      'reason': reason,
    });
    await txn.update(
      'sessions',
      {'status': SessionStatus.paused, 'updated_at': dateTimeToMs(at)},
      where: 'id = ?',
      whereArgs: [session['id']],
    );
  }

  Future<void> _closeOpenPause(
    DatabaseExecutor txn,
    int sessionId,
    DateTime at,
  ) async {
    final rows = await txn.query(
      'session_pauses',
      where: 'session_id = ? AND ended_at IS NULL',
      whereArgs: [sessionId],
      orderBy: 'id DESC',
      limit: 1,
    );
    if (rows.isEmpty) return;
    final row = rows.first;
    final started = dateTimeFromMs(row['started_at'] as int?) ?? at;
    final seconds = math.max(0, at.difference(started).inSeconds);
    await txn.update(
      'session_pauses',
      {'ended_at': dateTimeToMs(at), 'duration_seconds': seconds},
      where: 'id = ?',
      whereArgs: [row['id']],
    );
  }

  Future<void> _completeSessionAt(
    DatabaseExecutor txn,
    Map<String, Object?> session,
    DateTime at,
    String reason,
  ) async {
    await _closeOpenPause(txn, session['id'] as int, at);
    await txn.update(
      'sessions',
      {
        'status': SessionStatus.completed,
        'ended_at': dateTimeToMs(at),
        'last_seen_at': dateTimeToMs(at),
        'open_marker': null,
        'close_reason': reason,
        'updated_at': dateTimeToMs(at),
      },
      where: 'id = ?',
      whereArgs: [session['id']],
    );
    await _updateTotals(txn, session['id'] as int);
  }

  Future<void> _abandonAt(
    DatabaseExecutor txn,
    Map<String, Object?> session,
    DateTime at,
    String reason,
  ) async {
    final current = await _currentStepRow(txn, session);
    if (current != null && current['status'] == SessionStepStatus.active) {
      await _completeStepAt(txn, current, at, partial: true);
    } else if (current != null &&
        current['status'] == SessionStepStatus.paused) {
      await _finalizePausedStep(txn, current, at, partial: true);
    }
    await _closeOpenPause(txn, session['id'] as int, at);
    await txn.update(
      'sessions',
      {
        'status': SessionStatus.abandoned,
        'ended_at': dateTimeToMs(at),
        'last_seen_at': dateTimeToMs(at),
        'open_marker': null,
        'close_reason': reason,
        'updated_at': dateTimeToMs(at),
      },
      where: 'id = ?',
      whereArgs: [session['id']],
    );
    await _updateTotals(txn, session['id'] as int);
  }

  Future<void> _updateTotals(DatabaseExecutor txn, int sessionId) async {
    final work =
        Sqflite.firstIntValue(
          await txn.rawQuery(
            "SELECT COALESCE(SUM(actual_seconds),0) FROM session_steps WHERE session_id = ? AND step_type = 'work'",
            [sessionId],
          ),
        ) ??
        0;
    final rest =
        Sqflite.firstIntValue(
          await txn.rawQuery(
            "SELECT COALESCE(SUM(actual_seconds),0) FROM session_steps WHERE session_id = ? AND step_type <> 'work'",
            [sessionId],
          ),
        ) ??
        0;
    final pause =
        Sqflite.firstIntValue(
          await txn.rawQuery(
            'SELECT COALESCE(SUM(duration_seconds),0) FROM session_pauses WHERE session_id = ?',
            [sessionId],
          ),
        ) ??
        0;
    await txn.update(
      'sessions',
      {
        'total_work_seconds': work,
        'total_break_seconds': rest,
        'total_pause_seconds': pause,
      },
      where: 'id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<ChessSummary> chessSummary() async {
    final db = await _db;
    final settings = await getSettings();
    final pending = await _pendingChessBreaks(db);
    final count =
        Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM chess_entries'),
        ) ??
        0;
    return ChessSummary(
      rating: settings.chessRating,
      ratingSetAt: settings.chessRatingSetAt,
      pendingBreaks: pending,
      entries: const [],
      stats: const ChessStats(
        total: 0,
        wins: 0,
        losses: 0,
        draws: 0,
        netDelta: 0,
      ),
      initialRatingLocked: count > 0,
    );
  }

  Future<List<PendingChessBreak>> _pendingChessBreaks(
    DatabaseExecutor db,
  ) async {
    final since = dateTimeToMs(_now.subtract(const Duration(days: 7)))!;
    final rows = await db.rawQuery(
      '''
      SELECT ss.id AS step_id, ss.session_id, ss.step_type, ss.planned_seconds,
             ss.ended_at, s.plan_name, s.subject
      FROM session_steps ss
      INNER JOIN sessions s ON s.id = ss.session_id
      WHERE ss.step_type IN (?, ?)
        AND ss.status = ?
        AND ss.ended_at IS NOT NULL
        AND ss.chess_declined_at IS NULL
        AND ss.ended_at >= ?
        AND NOT EXISTS (
          SELECT 1 FROM chess_entries ce WHERE ce.session_step_id = ss.id
        )
      ORDER BY ss.ended_at DESC, ss.id DESC
      LIMIT 20
    ''',
      [
        StepType.shortBreak,
        StepType.longBreak,
        SessionStepStatus.completed,
        since,
      ],
    );
    return rows
        .map(
          (row) => PendingChessBreak(
            stepId: row['step_id'] as int,
            sessionId: row['session_id'] as int,
            type: row['step_type'] as String,
            durationSeconds: row['planned_seconds'] as int,
            endedAt: dateTimeFromMs(row['ended_at'] as int?) ?? _now,
            planName: row['plan_name'] as String,
            subject: row['subject'] as String?,
          ),
        )
        .toList();
  }

  Future<ChessSummary> chessOverview() async {
    final db = await _db;
    final settings = await getSettings();
    final pending = await _pendingChessBreaks(db);
    final rows = await db.rawQuery('''
      SELECT ce.*, s.plan_name, s.subject, ss.step_type, ss.planned_seconds
      FROM chess_entries ce
      LEFT JOIN sessions s ON s.id = ce.session_id
      LEFT JOIN session_steps ss ON ss.id = ce.session_step_id
      ORDER BY ce.created_at DESC, ce.id DESC
      LIMIT 30
    ''');
    final entries = rows.map(_chessEntryFromRow).toList();
    final statsRow = (await db.rawQuery('''
      SELECT COUNT(*) AS total,
             COALESCE(SUM(CASE WHEN result = 'win' THEN 1 ELSE 0 END),0) AS wins,
             COALESCE(SUM(CASE WHEN result = 'loss' THEN 1 ELSE 0 END),0) AS losses,
             COALESCE(SUM(CASE WHEN result = 'draw' THEN 1 ELSE 0 END),0) AS draws,
             COALESCE(SUM(rating_delta),0) AS net_delta
      FROM chess_entries
    ''')).first;
    final stats = ChessStats(
      total: (statsRow['total'] as int?) ?? 0,
      wins: (statsRow['wins'] as int?) ?? 0,
      losses: (statsRow['losses'] as int?) ?? 0,
      draws: (statsRow['draws'] as int?) ?? 0,
      netDelta: (statsRow['net_delta'] as int?) ?? 0,
    );
    return ChessSummary(
      rating: settings.chessRating,
      ratingSetAt: settings.chessRatingSetAt,
      pendingBreaks: pending,
      entries: entries,
      stats: stats,
      initialRatingLocked: stats.total > 0,
    );
  }

  ChessEntry _chessEntryFromRow(Map<String, Object?> row) {
    return ChessEntry(
      id: row['id'] as int,
      sessionId: row['session_id'] as int?,
      stepId: row['session_step_id'] as int?,
      result: row['result'] as String,
      source: row['source'] as String? ?? 'break',
      modeMinutes: row['mode_minutes'] as int,
      ratingBefore: row['rating_before'] as int,
      ratingDelta: row['rating_delta'] as int,
      ratingAfter: row['rating_after'] as int,
      playedAt: dateTimeFromMs(row['created_at'] as int?) ?? _now,
      planName: row['plan_name'] as String?,
      subject: row['subject'] as String?,
      stepType: row['step_type'] as String?,
    );
  }

  Future<ChessSummary> setInitialChessRating(int rating) async {
    if (rating < 100 || rating > 4000) {
      throw AppException('Reyting 100 ile 4000 arasında olmalıdır.');
    }
    final db = await _db;
    await db.transaction((txn) async {
      final total =
          Sqflite.firstIntValue(
            await txn.rawQuery('SELECT COUNT(*) FROM chess_entries'),
          ) ??
          0;
      if (total > 0) {
        throw AppException(
          'İlk maç kaydından sonra başlangıç reytingi değiştirilemez.',
        );
      }
      await txn.update('settings', {
        'chess_rating': rating,
        'chess_rating_set_at': dateTimeToMs(_now),
      }, where: 'id = 1');
    });
    return chessOverview();
  }

  Future<ChessSummary> logBreakChess({
    required int stepId,
    required String result,
    required int modeMinutes,
    required int delta,
  }) async {
    _validateChessPayload(result, modeMinutes, delta);
    final db = await _db;
    await db.transaction((txn) async {
      final stepRows = await txn.query(
        'session_steps',
        where: 'id = ?',
        whereArgs: [stepId],
        limit: 1,
      );
      if (stepRows.isEmpty) throw AppException('Mola kaydı bulunamadı.');
      final step = stepRows.first;
      if (![
        StepType.shortBreak,
        StepType.longBreak,
      ].contains(step['step_type'])) {
        throw AppException('Satranç kaydı yalnızca mola için yapılabilir.');
      }
      if (step['status'] != SessionStepStatus.completed) {
        throw AppException('Mola tamamlanmadan satranç kaydı yapılamaz.');
      }
      final existing = await txn.query(
        'chess_entries',
        columns: ['id'],
        where: 'session_step_id = ?',
        whereArgs: [stepId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw AppException('Bu mola için kayıt zaten var.');
      }
      if (step['chess_declined_at'] != null) {
        throw AppException('Bu mola için satranç kaydı kapatılmış.');
      }
      final settingsRows = await txn.query(
        'settings',
        where: 'id = 1',
        limit: 1,
      );
      if (settingsRows.isEmpty) throw AppException('Ayarlar bulunamadı.');
      final settings = AppSettings.fromRow(settingsRows.first);
      if (settings.chessRating == null) {
        throw AppException(
          'Önce mevcut satranç reytinginizi girin.',
          code: 'rating_required',
        );
      }
      _validateChessSign(result, delta);
      final before = settings.chessRating!;
      final after = before + delta;
      if (after < 0) throw AppException('Reyting 0’ın altına düşemez.');
      await txn.insert('chess_entries', {
        'session_id': step['session_id'],
        'session_step_id': stepId,
        'result': result,
        'source': 'break',
        'mode_minutes': modeMinutes,
        'rating_before': before,
        'rating_delta': delta,
        'rating_after': after,
        'created_at': dateTimeToMs(_now),
      });
      await txn.update('settings', {'chess_rating': after}, where: 'id = 1');
      await txn.update(
        'session_steps',
        {'chess_declined_at': null},
        where: 'id = ?',
        whereArgs: [stepId],
      );
    });
    return chessOverview();
  }

  Future<ChessSummary> logManualChess({
    required String result,
    required int modeMinutes,
    required int delta,
  }) async {
    _validateChessPayload(result, modeMinutes, delta);
    final db = await _db;
    await db.transaction((txn) async {
      final settingsRows = await txn.query(
        'settings',
        where: 'id = 1',
        limit: 1,
      );
      if (settingsRows.isEmpty) throw AppException('Ayarlar bulunamadı.');
      final settings = AppSettings.fromRow(settingsRows.first);
      if (settings.chessRating == null) {
        throw AppException(
          'Önce mevcut satranç reytinginizi girin.',
          code: 'rating_required',
        );
      }
      _validateChessSign(result, delta);
      final before = settings.chessRating!;
      final after = before + delta;
      if (after < 0) throw AppException('Reyting 0’ın altına düşemez.');
      await txn.insert('chess_entries', {
        'session_id': null,
        'session_step_id': null,
        'result': result,
        'source': 'manual',
        'mode_minutes': modeMinutes,
        'rating_before': before,
        'rating_delta': delta,
        'rating_after': after,
        'created_at': dateTimeToMs(_now),
      });
      await txn.update('settings', {'chess_rating': after}, where: 'id = 1');
    });
    return chessOverview();
  }

  Future<ChessSummary> declineChessBreak(int stepId) async {
    final db = await _db;
    await db.transaction((txn) async {
      final stepRows = await txn.query(
        'session_steps',
        where: 'id = ?',
        whereArgs: [stepId],
        limit: 1,
      );
      if (stepRows.isEmpty) throw AppException('Mola kaydı bulunamadı.');
      final step = stepRows.first;
      if (![
            StepType.shortBreak,
            StepType.longBreak,
          ].contains(step['step_type']) ||
          step['status'] != SessionStepStatus.completed) {
        throw AppException('Yalnızca tamamlanmış mola kapatılabilir.');
      }
      final existing = await txn.query(
        'chess_entries',
        columns: ['id'],
        where: 'session_step_id = ?',
        whereArgs: [stepId],
        limit: 1,
      );
      if (existing.isNotEmpty) {
        throw AppException('Bu mola için kayıt zaten var.');
      }
      await txn.update(
        'session_steps',
        {'chess_declined_at': dateTimeToMs(_now)},
        where: 'id = ?',
        whereArgs: [stepId],
      );
    });
    return chessSummary();
  }

  void _validateChessPayload(String result, int mode, int delta) {
    if (!['win', 'loss', 'draw'].contains(result)) {
      throw AppException('Maç sonucu geçersiz.');
    }
    if (![1, 3, 5, 10].contains(mode)) {
      throw AppException('Oyun modu 1, 3, 5 veya 10 dakika olmalıdır.');
    }
    if (delta < -500 || delta > 500) {
      throw AppException('Reyting değişimi -500 ile +500 arasında olmalıdır.');
    }
  }

  void _validateChessSign(String result, int delta) {
    if (result == 'win' && delta < 0) {
      throw AppException('Kazanılan maçta reyting değişimi negatif olamaz.');
    }
    if (result == 'loss' && delta > 0) {
      throw AppException('Kaybedilen maçta reyting değişimi pozitif olamaz.');
    }
  }

  Future<List<WorkSession>> history(HistoryFilter filter) async {
    final db = await _db;
    final where = <String>[
      "open_marker IS NULL",
      "status IN ('completed','abandoned')",
    ];
    final args = <Object?>[];
    if (filter.from != null) {
      final from = DateTime(
        filter.from!.year,
        filter.from!.month,
        filter.from!.day,
      );
      where.add('started_at >= ?');
      args.add(dateTimeToMs(from));
    }
    if (filter.to != null) {
      final to = DateTime(
        filter.to!.year,
        filter.to!.month,
        filter.to!.day,
      ).add(const Duration(days: 1));
      where.add('started_at < ?');
      args.add(dateTimeToMs(to));
    }
    final rows = await db.query(
      'sessions',
      where: where.join(' AND '),
      whereArgs: args,
      orderBy: 'started_at DESC, id DESC',
    );
    final label = filter.label.trim().toLowerCase();
    final result = <WorkSession>[];
    for (final row in rows) {
      final session = await _hydrateSession(db, row);
      if (label.isNotEmpty) {
        final subject = (session.subject ?? '').toLowerCase();
        if (!subject.contains(label)) continue;
      }
      result.add(session);
    }
    return result;
  }

  Future<StatsOverview> stats() async {
    final db = await _db;
    final rows = await db.rawQuery('''
      SELECT ss.step_type, ss.started_at, ss.actual_seconds, s.subject, s.id AS session_id
      FROM session_steps ss
      INNER JOIN sessions s ON s.id = ss.session_id
      WHERE s.open_marker IS NULL
        AND s.status IN ('completed','abandoned')
        AND ss.actual_seconds > 0
        AND ss.started_at IS NOT NULL
    ''');
    final now = _now;
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final weekEnd = weekStart.add(const Duration(days: 7));
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1);
    final dailyStart = today.subtract(const Duration(days: 13));
    final recentStart = today.subtract(const Duration(days: 29));

    final work = <_StatStep>[];
    for (final row in rows) {
      final started = dateTimeFromMs(row['started_at'] as int?);
      if (started == null) continue;
      work.add(
        _StatStep(
          type: row['step_type'] as String,
          startedAt: started,
          seconds: row['actual_seconds'] as int,
          subject: row['subject'] as String?,
          sessionId: row['session_id'] as int,
        ),
      );
    }

    PeriodTotals totalsBetween(DateTime start, DateTime end) {
      var workSeconds = 0;
      var breakSeconds = 0;
      final sessions = <int>{};
      for (final step in work) {
        if (step.startedAt.isBefore(start) || !step.startedAt.isBefore(end)) {
          continue;
        }
        if (step.type == StepType.work) {
          workSeconds += step.seconds;
        } else {
          breakSeconds += step.seconds;
        }
        sessions.add(step.sessionId);
      }
      return PeriodTotals(
        workSeconds: workSeconds,
        breakSeconds: breakSeconds,
        sessions: sessions.length,
      );
    }

    final dailyMap = <String, List<int>>{};
    final hourly = List<int>.filled(24, 0);
    final labelMap = <String, List<int>>{};
    final labelSessions = <String, Set<int>>{};
    final activeDates = <String>{};
    for (final step in work) {
      final local = step.startedAt;
      if (!local.isBefore(dailyStart) && local.isBefore(tomorrow)) {
        final key = _dayKey(local);
        final values = dailyMap.putIfAbsent(key, () => [0, 0]);
        if (step.type == StepType.work) {
          values[0] += step.seconds;
        } else {
          values[1] += step.seconds;
        }
      }
      if (step.type == StepType.work &&
          !local.isBefore(recentStart) &&
          local.isBefore(tomorrow)) {
        hourly[local.hour] += step.seconds;
        final label = (step.subject == null || step.subject!.trim().isEmpty)
            ? 'Etiketsiz'
            : step.subject!.trim();
        final values = labelMap.putIfAbsent(label, () => [0, 0]);
        values[0] += step.seconds;
        labelSessions.putIfAbsent(label, () => <int>{}).add(step.sessionId);
      }
      if (step.type == StepType.work) {
        activeDates.add(_dayKey(local));
      }
    }

    final daily = <DailyStat>[];
    for (var i = 0; i < 14; i++) {
      final day = dailyStart.add(Duration(days: i));
      final values = dailyMap[_dayKey(day)] ?? [0, 0];
      daily.add(
        DailyStat(date: day, workSeconds: values[0], breakSeconds: values[1]),
      );
    }
    final labels =
        labelMap.entries
            .map(
              (entry) => LabelStat(
                label: entry.key,
                workSeconds: entry.value[0],
                sessions: labelSessions[entry.key]?.length ?? 0,
              ),
            )
            .toList()
          ..sort((a, b) => b.workSeconds.compareTo(a.workSeconds));

    final currentStreak = _currentStreak(activeDates, today);
    final longestStreak = _longestStreak(activeDates);

    return StatsOverview(
      today: totalsBetween(today, tomorrow),
      week: totalsBetween(weekStart, weekEnd),
      month: totalsBetween(monthStart, monthEnd),
      allTime: totalsBetween(DateTime(1970), DateTime(2100)),
      daily: daily,
      hourly: List.generate(
        24,
        (hour) => HourlyStat(hour: hour, workSeconds: hourly[hour]),
      ),
      labels: labels,
      streakDays: currentStreak,
      longestStreak: longestStreak,
      activeDays: activeDates.length,
    );
  }

  String _dayKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  int _currentStreak(Set<String> activeDates, DateTime today) {
    var cursor = activeDates.contains(_dayKey(today))
        ? today
        : today.subtract(const Duration(days: 1));
    var count = 0;
    while (activeDates.contains(_dayKey(cursor))) {
      count++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return count;
  }

  int _longestStreak(Set<String> activeDates) {
    final sorted = activeDates.toList()..sort();
    var longest = 0;
    var run = 0;
    DateTime? previous;
    for (final key in sorted) {
      final parts = key.split('-').map(int.parse).toList();
      final day = DateTime(parts[0], parts[1], parts[2]);
      if (previous != null && previous.add(const Duration(days: 1)) == day) {
        run++;
      } else {
        run = 1;
      }
      longest = math.max(longest, run);
      previous = day;
    }
    return longest;
  }

  Future<void> clearAllData() async {
    final db = await _db;
    await db.transaction((txn) async {
      await txn.delete('chess_entries');
      await txn.delete('session_pauses');
      await txn.delete('session_steps');
      await txn.delete('sessions');
      await txn.delete('plan_steps');
      await txn.delete('plans');
      await txn.update('settings', {
        'display_name': '',
        'chess_rating': null,
        'chess_rating_set_at': null,
      }, where: 'id = 1');
      await _insertDefaultPlan(txn);
    });
  }

  String? _normalizeOptional(String? value, int maxLength) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.length > maxLength) {
      throw AppException('Metin en fazla $maxLength karakter olabilir.');
    }
    return trimmed;
  }
}

class _StatStep {
  const _StatStep({
    required this.type,
    required this.startedAt,
    required this.seconds,
    required this.subject,
    required this.sessionId,
  });

  final String type;
  final DateTime startedAt;
  final int seconds;
  final String? subject;
  final int sessionId;
}
