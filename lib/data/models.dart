import 'dart:math' as math;

DateTime? dateTimeFromMs(int? milliseconds) {
  if (milliseconds == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(
    milliseconds,
    isUtc: true,
  ).toLocal();
}

int? dateTimeToMs(DateTime? dateTime) {
  return dateTime?.toUtc().millisecondsSinceEpoch;
}

class AppException implements Exception {
  AppException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

class AppSettings {
  const AppSettings({
    required this.id,
    required this.displayName,
    required this.chessRating,
    required this.chessRatingSetAt,
    required this.themeMode,
    required this.createdAt,
  });

  final int id;
  final String displayName;
  final int? chessRating;
  final DateTime? chessRatingSetAt;
  final String themeMode;
  final DateTime createdAt;

  bool get needsProfile => displayName.trim().isEmpty;
  bool get hasChessRating => chessRating != null;

  AppSettings copyWith({
    String? displayName,
    int? chessRating,
    DateTime? chessRatingSetAt,
    String? themeMode,
  }) {
    return AppSettings(
      id: id,
      displayName: displayName ?? this.displayName,
      chessRating: chessRating ?? this.chessRating,
      chessRatingSetAt: chessRatingSetAt ?? this.chessRatingSetAt,
      themeMode: themeMode ?? this.themeMode,
      createdAt: createdAt,
    );
  }

  factory AppSettings.fromRow(Map<String, Object?> row) {
    return AppSettings(
      id: row['id'] as int,
      displayName: (row['display_name'] as String?) ?? '',
      chessRating: row['chess_rating'] as int?,
      chessRatingSetAt: dateTimeFromMs(row['chess_rating_set_at'] as int?),
      themeMode: (row['theme_mode'] as String?) ?? 'system',
      createdAt: dateTimeFromMs(row['created_at'] as int?) ?? DateTime.now(),
    );
  }
}

class PlanStep {
  const PlanStep({
    this.id,
    required this.planId,
    required this.index,
    required this.type,
    required this.durationMinutes,
  });

  final int? id;
  final int planId;
  final int index;
  final String type;
  final int durationMinutes;

  bool get isWork => type == StepType.work;
  bool get isBreak => isWork == false;
  int get plannedSeconds => durationMinutes * 60;

  String get label => switch (type) {
    StepType.work => 'Çalışma',
    StepType.shortBreak => 'Kısa ara',
    StepType.longBreak => 'Uzun ara',
    _ => type,
  };

  String get shortLabel => switch (type) {
    StepType.work => 'çalışma',
    StepType.shortBreak => 'ara',
    StepType.longBreak => 'uzun ara',
    _ => type,
  };

  PlanStep copyWith({int? planId, int? index}) {
    return PlanStep(
      id: id,
      planId: planId ?? this.planId,
      index: index ?? this.index,
      type: type,
      durationMinutes: durationMinutes,
    );
  }

  factory PlanStep.fromRow(Map<String, Object?> row) {
    return PlanStep(
      id: row['id'] as int?,
      planId: row['plan_id'] as int,
      index: row['step_index'] as int,
      type: row['step_type'] as String,
      durationMinutes: row['duration_minutes'] as int,
    );
  }
}

class WorkPlan {
  const WorkPlan({
    this.id,
    required this.name,
    required this.mode,
    required this.autoAdvance,
    required this.isDefault,
    required this.workMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.longBreakEvery,
    required this.totalSets,
    required this.steps,
  });

  final int? id;
  final String name;
  final String mode;
  final bool autoAdvance;
  final bool isDefault;
  final int workMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int longBreakEvery;
  final int totalSets;
  final List<PlanStep> steps;

  bool get isCustom => mode == 'custom';
  int get setCount => steps.where((step) => step.isWork).length;
  int get totalMinutes =>
      steps.fold(0, (sum, step) => sum + step.durationMinutes);

  String get summary {
    if (isCustom) {
      return steps
          .map((step) => '${step.durationMinutes} dk ${step.shortLabel}')
          .join(' · ');
    }
    final hasShort = steps.any((step) => step.type == StepType.shortBreak);
    final hasLong = steps.any((step) => step.type == StepType.longBreak);
    final parts = <String>['$setCount set', '$workMinutes dk çalışma'];
    if (hasShort) parts.add('$shortBreakMinutes dk kısa ara');
    if (hasLong) {
      var longPart = '$longBreakMinutes dk uzun ara';
      if (hasShort) longPart += ' (her $longBreakEvery sette uzun)';
      parts.add(longPart);
    }
    return parts.join(' · ');
  }

  WorkPlan copyWith({
    int? id,
    String? name,
    String? mode,
    bool? autoAdvance,
    bool? isDefault,
    int? workMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? longBreakEvery,
    int? totalSets,
    List<PlanStep>? steps,
  }) {
    return WorkPlan(
      id: id ?? this.id,
      name: name ?? this.name,
      mode: mode ?? this.mode,
      autoAdvance: autoAdvance ?? this.autoAdvance,
      isDefault: isDefault ?? this.isDefault,
      workMinutes: workMinutes ?? this.workMinutes,
      shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
      longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
      longBreakEvery: longBreakEvery ?? this.longBreakEvery,
      totalSets: totalSets ?? this.totalSets,
      steps: steps ?? this.steps,
    );
  }
}

class StepType {
  static const work = 'work';
  static const shortBreak = 'short_break';
  static const longBreak = 'long_break';
}

class SessionStatus {
  static const active = 'active';
  static const paused = 'paused';
  static const completed = 'completed';
  static const abandoned = 'abandoned';
}

class SessionStepStatus {
  static const pending = 'pending';
  static const active = 'active';
  static const paused = 'paused';
  static const completed = 'completed';
  static const skipped = 'skipped';
  static const partial = 'partial';
}

class ChessEntry {
  const ChessEntry({
    required this.id,
    required this.sessionId,
    required this.stepId,
    required this.result,
    required this.source,
    required this.modeMinutes,
    required this.ratingBefore,
    required this.ratingDelta,
    required this.ratingAfter,
    required this.playedAt,
    this.planName,
    this.subject,
    this.stepType,
  });

  final int id;
  final int? sessionId;
  final int? stepId;
  final String result;
  final String source;
  final int modeMinutes;
  final int ratingBefore;
  final int ratingDelta;
  final int ratingAfter;
  final DateTime playedAt;
  final String? planName;
  final String? subject;
  final String? stepType;

  bool get isManual => source == 'manual';
  bool get isWin => result == 'win';
  bool get isLoss => result == 'loss';
  bool get isDraw => result == 'draw';

  String get resultLabel => switch (result) {
    'win' => 'Kazandı',
    'loss' => 'Kaybetti',
    _ => 'Beraberlik',
  };

  String get resultSymbol => switch (result) {
    'win' => '✓',
    'loss' => '✕',
    _ => '=',
  };
}

class SessionStep {
  const SessionStep({
    required this.id,
    required this.sessionId,
    required this.index,
    required this.type,
    required this.plannedSeconds,
    required this.status,
    required this.startedAt,
    required this.endedAt,
    required this.elapsedMs,
    required this.resumedAt,
    required this.actualSeconds,
    required this.chessDeclinedAt,
    this.chess,
  });

  final int id;
  final int sessionId;
  final int index;
  final String type;
  final int plannedSeconds;
  final String status;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int elapsedMs;
  final DateTime? resumedAt;
  final int actualSeconds;
  final DateTime? chessDeclinedAt;
  final ChessEntry? chess;

  bool get isWork => type == StepType.work;
  bool get isBreak => isWork == false;
  bool get isTerminal =>
      status == SessionStepStatus.completed ||
      status == SessionStepStatus.skipped ||
      status == SessionStepStatus.partial;

  String get label => switch (type) {
    StepType.work => 'Çalışma',
    StepType.shortBreak => 'Kısa ara',
    StepType.longBreak => 'Uzun ara',
    _ => type,
  };

  String get shortLabel => switch (type) {
    StepType.work => 'çalışma',
    StepType.shortBreak => 'ara',
    StepType.longBreak => 'uzun ara',
    _ => type,
  };

  String get statusLabel => switch (status) {
    SessionStepStatus.pending => 'Bekliyor',
    SessionStepStatus.active => 'Şimdi',
    SessionStepStatus.paused => 'Duraklatıldı',
    SessionStepStatus.completed => 'Tamamlandı',
    SessionStepStatus.skipped => 'Atlandı',
    SessionStepStatus.partial => 'Yarım kaldı',
    _ => status,
  };

  int elapsedAt(DateTime now) {
    if (status == SessionStepStatus.active && resumedAt != null) {
      final segment = math.max(0, now.difference(resumedAt!).inMilliseconds);
      return elapsedMs + segment;
    }
    return elapsedMs;
  }

  int actualSecondsAt(DateTime now) {
    final elapsed = elapsedAt(now);
    return math.min(plannedSeconds, elapsed ~/ 1000);
  }

  int remainingMsAt(DateTime now) {
    return math.max(0, plannedSeconds * 1000 - elapsedAt(now));
  }

  DateTime? deadlineAt(DateTime now) {
    if (status != SessionStepStatus.active || resumedAt == null) return null;
    final remaining = math.max(0, plannedSeconds * 1000 - elapsedMs);
    return resumedAt!.add(Duration(milliseconds: remaining));
  }

  SessionStep copyWith({
    String? status,
    DateTime? startedAt,
    DateTime? endedAt,
    int? elapsedMs,
    DateTime? resumedAt,
    int? actualSeconds,
    DateTime? chessDeclinedAt,
    ChessEntry? chess,
    bool clearChess = false,
  }) {
    return SessionStep(
      id: id,
      sessionId: sessionId,
      index: index,
      type: type,
      plannedSeconds: plannedSeconds,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      elapsedMs: elapsedMs ?? this.elapsedMs,
      resumedAt: resumedAt ?? this.resumedAt,
      actualSeconds: actualSeconds ?? this.actualSeconds,
      chessDeclinedAt: chessDeclinedAt ?? this.chessDeclinedAt,
      chess: clearChess ? null : (chess ?? this.chess),
    );
  }

  factory SessionStep.fromRow(Map<String, Object?> row, {ChessEntry? chess}) {
    return SessionStep(
      id: row['id'] as int,
      sessionId: row['session_id'] as int,
      index: row['step_index'] as int,
      type: row['step_type'] as String,
      plannedSeconds: row['planned_seconds'] as int,
      status: row['status'] as String,
      startedAt: dateTimeFromMs(row['started_at'] as int?),
      endedAt: dateTimeFromMs(row['ended_at'] as int?),
      elapsedMs: (row['elapsed_ms'] as int?) ?? 0,
      resumedAt: dateTimeFromMs(row['resumed_at'] as int?),
      actualSeconds: (row['actual_seconds'] as int?) ?? 0,
      chessDeclinedAt: dateTimeFromMs(row['chess_declined_at'] as int?),
      chess: chess,
    );
  }
}

class PauseRecord {
  const PauseRecord({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.durationSeconds,
    required this.reason,
  });

  final int id;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int durationSeconds;
  final String reason;

  factory PauseRecord.fromRow(Map<String, Object?> row) {
    return PauseRecord(
      id: row['id'] as int,
      startedAt: dateTimeFromMs(row['started_at'] as int?) ?? DateTime.now(),
      endedAt: dateTimeFromMs(row['ended_at'] as int?),
      durationSeconds: (row['duration_seconds'] as int?) ?? 0,
      reason: (row['reason'] as String?) ?? 'manual',
    );
  }
}

class WorkSession {
  const WorkSession({
    required this.id,
    required this.planId,
    required this.planName,
    required this.subject,
    required this.note,
    required this.status,
    required this.autoAdvance,
    required this.currentStepIndex,
    required this.startedAt,
    required this.endedAt,
    required this.lastSeenAt,
    required this.totalWorkSeconds,
    required this.totalBreakSeconds,
    required this.totalPauseSeconds,
    required this.closeReason,
    required this.steps,
    required this.pauses,
  });

  final int id;
  final int? planId;
  final String planName;
  final String? subject;
  final String? note;
  final String status;
  final bool autoAdvance;
  final int currentStepIndex;
  final DateTime startedAt;
  final DateTime? endedAt;
  final DateTime lastSeenAt;
  final int totalWorkSeconds;
  final int totalBreakSeconds;
  final int totalPauseSeconds;
  final String? closeReason;
  final List<SessionStep> steps;
  final List<PauseRecord> pauses;

  bool get isOpen =>
      status == SessionStatus.active || status == SessionStatus.paused;
  bool get isCompleted => status == SessionStatus.completed;
  bool get isAbandoned => status == SessionStatus.abandoned;

  SessionStep? get currentStep {
    for (final step in steps) {
      if (step.index == currentStepIndex) return step;
    }
    return null;
  }

  SessionStep? get nextStep {
    for (final step in steps) {
      if (step.index == currentStepIndex + 1) return step;
    }
    return null;
  }

  int get completedSteps => steps.where((step) => step.isTerminal).length;
  int get totalSteps => steps.length;
  int get totalWorkSteps => steps.where((step) => step.isWork).length;

  int get currentSetNumber {
    var count = 0;
    for (final step in steps) {
      if (step.index > currentStepIndex) break;
      if (step.isWork) count++;
    }
    return count == 0 ? 1 : count;
  }

  int liveWorkSeconds(DateTime now) {
    var total = 0;
    for (final step in steps) {
      if (!step.isWork) continue;
      if (step.status == SessionStepStatus.active ||
          step.status == SessionStepStatus.paused) {
        total += step.actualSecondsAt(now);
      } else if (step.isTerminal) {
        total += step.actualSeconds;
      }
    }
    return total;
  }

  int liveBreakSeconds(DateTime now) {
    var total = 0;
    for (final step in steps) {
      if (step.isWork) continue;
      if (step.status == SessionStepStatus.active ||
          step.status == SessionStepStatus.paused) {
        total += step.actualSecondsAt(now);
      } else if (step.isTerminal) {
        total += step.actualSeconds;
      }
    }
    return total;
  }

  String get statusLabel => switch (status) {
    SessionStatus.active => 'Devam ediyor',
    SessionStatus.paused => 'Duraklatıldı',
    SessionStatus.completed => 'Tamamlandı',
    SessionStatus.abandoned => 'Yarıda kaldı',
    _ => status,
  };

  String get displayStatus {
    if (status == SessionStatus.abandoned) return 'Yarıda kaldı';
    final pending = steps
        .where((step) => step.status == SessionStepStatus.pending)
        .length;
    if (status == SessionStatus.completed &&
        closeReason == 'manual' &&
        pending > 0) {
      return 'Erken bitirildi';
    }
    return statusLabel;
  }

  factory WorkSession.fromRow(
    Map<String, Object?> row, {
    required List<SessionStep> steps,
    required List<PauseRecord> pauses,
  }) {
    return WorkSession(
      id: row['id'] as int,
      planId: row['plan_id'] as int?,
      planName: row['plan_name'] as String,
      subject: row['subject'] as String?,
      note: row['note'] as String?,
      status: row['status'] as String,
      autoAdvance: (row['auto_advance'] as int? ?? 1) == 1,
      currentStepIndex: row['current_step_index'] as int? ?? 0,
      startedAt: dateTimeFromMs(row['started_at'] as int?) ?? DateTime.now(),
      endedAt: dateTimeFromMs(row['ended_at'] as int?),
      lastSeenAt: dateTimeFromMs(row['last_seen_at'] as int?) ?? DateTime.now(),
      totalWorkSeconds: (row['total_work_seconds'] as int?) ?? 0,
      totalBreakSeconds: (row['total_break_seconds'] as int?) ?? 0,
      totalPauseSeconds: (row['total_pause_seconds'] as int?) ?? 0,
      closeReason: row['close_reason'] as String?,
      steps: steps,
      pauses: pauses,
    );
  }
}

class PendingChessBreak {
  const PendingChessBreak({
    required this.stepId,
    required this.sessionId,
    required this.type,
    required this.durationSeconds,
    required this.endedAt,
    required this.planName,
    this.subject,
  });

  final int stepId;
  final int sessionId;
  final String type;
  final int durationSeconds;
  final DateTime endedAt;
  final String planName;
  final String? subject;

  String get typeLabel => switch (type) {
    StepType.shortBreak => 'Kısa ara',
    StepType.longBreak => 'Uzun ara',
    _ => type,
  };
}

class ChessStats {
  const ChessStats({
    required this.total,
    required this.wins,
    required this.losses,
    required this.draws,
    required this.netDelta,
  });

  final int total;
  final int wins;
  final int losses;
  final int draws;
  final int netDelta;
}

class ChessSummary {
  const ChessSummary({
    required this.rating,
    required this.ratingSetAt,
    required this.pendingBreaks,
    required this.entries,
    required this.stats,
    required this.initialRatingLocked,
  });

  final int? rating;
  final DateTime? ratingSetAt;
  final List<PendingChessBreak> pendingBreaks;
  final List<ChessEntry> entries;
  final ChessStats stats;
  final bool initialRatingLocked;

  bool get initialized => rating != null;
  int get pendingCount => pendingBreaks.length;

  ChessSummary copyWith({
    int? rating,
    DateTime? ratingSetAt,
    List<PendingChessBreak>? pendingBreaks,
    List<ChessEntry>? entries,
    ChessStats? stats,
    bool? initialRatingLocked,
  }) {
    return ChessSummary(
      rating: rating ?? this.rating,
      ratingSetAt: ratingSetAt ?? this.ratingSetAt,
      pendingBreaks: pendingBreaks ?? this.pendingBreaks,
      entries: entries ?? this.entries,
      stats: stats ?? this.stats,
      initialRatingLocked: initialRatingLocked ?? this.initialRatingLocked,
    );
  }
}

class SessionSnapshot {
  const SessionSnapshot({
    required this.session,
    required this.lastSession,
    required this.chess,
    required this.now,
  });

  final WorkSession? session;
  final WorkSession? lastSession;
  final ChessSummary chess;
  final DateTime now;

  SessionStep? get currentStep => session?.currentStep;

  int get remainingMs {
    final step = currentStep;
    if (step == null) return 0;
    return step.remainingMsAt(now);
  }
}

class PeriodTotals {
  const PeriodTotals({
    required this.workSeconds,
    required this.breakSeconds,
    required this.sessions,
  });

  final int workSeconds;
  final int breakSeconds;
  final int sessions;

  static const zero = PeriodTotals(
    workSeconds: 0,
    breakSeconds: 0,
    sessions: 0,
  );
}

class DailyStat {
  const DailyStat({
    required this.date,
    required this.workSeconds,
    required this.breakSeconds,
  });

  final DateTime date;
  final int workSeconds;
  final int breakSeconds;
}

class HourlyStat {
  const HourlyStat({required this.hour, required this.workSeconds});

  final int hour;
  final int workSeconds;
}

class LabelStat {
  const LabelStat({
    required this.label,
    required this.workSeconds,
    required this.sessions,
  });

  final String label;
  final int workSeconds;
  final int sessions;
}

class StatsOverview {
  const StatsOverview({
    required this.today,
    required this.week,
    required this.month,
    required this.allTime,
    required this.daily,
    required this.hourly,
    required this.labels,
    required this.streakDays,
    required this.longestStreak,
    required this.activeDays,
  });

  final PeriodTotals today;
  final PeriodTotals week;
  final PeriodTotals month;
  final PeriodTotals allTime;
  final List<DailyStat> daily;
  final List<HourlyStat> hourly;
  final List<LabelStat> labels;
  final int streakDays;
  final int longestStreak;
  final int activeDays;
}

class HistoryFilter {
  const HistoryFilter({this.from, this.to, this.label = ''});

  final DateTime? from;
  final DateTime? to;
  final String label;

  bool get isEmpty => from == null && to == null && label.trim().isEmpty;
}
