import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/pomodoro_repository.dart';
import '../services/audio_service.dart';
import '../services/csv_service.dart';
import '../services/notification_service.dart';

class PomodoroController extends ChangeNotifier {
  PomodoroController({
    required this.repository,
    required this.notifications,
    required this.audio,
    CsvService? csv,
  }) : csv = csv ?? CsvService();

  final PomodoroRepository repository;
  final NotificationService notifications;
  final AudioService audio;
  final CsvService csv;

  AppSettings? settings;
  List<WorkPlan> plans = [];
  SessionSnapshot? snapshot;
  ChessSummary? chess;
  StatsOverview? stats;
  List<WorkSession> history = [];
  PendingChessBreak? chessPrompt;
  DateTime now = DateTime.now();
  bool loading = true;
  bool _syncing = false;
  bool _foreground = true;
  bool _hasSnapshot = false;
  Timer? _timer;
  DateTime? _lastSyncAt;
  final Set<int> _knownChessPending = <int>{};

  bool get needsOnboarding => settings?.needsProfile ?? true;
  bool get isActive =>
      snapshot?.session?.status == SessionStatus.active ||
      snapshot?.session?.status == SessionStatus.paused;
  SessionStep? get currentStep => snapshot?.session?.currentStep;
  WorkSession? get activeSession => snapshot?.session;

  int get remainingMs {
    final step = currentStep;
    if (step == null) return 0;
    return step.remainingMsAt(now);
  }

  DateTime? get currentDeadline {
    final step = currentStep;
    return step?.deadlineAt(now);
  }

  Future<void> initialize() async {
    await repository.initialize();
    await notifications.initialize();
    settings = await repository.getSettings();
    plans = await repository.getPlans();
    now = DateTime.now();
    final loaded = await repository.sync();
    snapshot = loaded;
    chess = loaded.chess;
    _knownChessPending.addAll(
      loaded.chess.pendingBreaks.map((item) => item.stepId),
    );
    _hasSnapshot = true;
    loading = false;
    _startTimer();
    notifyListeners();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  Future<void> _tick() async {
    now = DateTime.now();
    final session = snapshot?.session;
    if (session != null && session.isOpen) {
      final step = session.currentStep;
      if (_foreground &&
          step != null &&
          step.status == SessionStepStatus.active) {
        if (remainingMs <= 0 && !_syncing) {
          await _syncQuiet();
        } else if (_lastSyncAt == null ||
            now.difference(_lastSyncAt!).inSeconds >= 10) {
          await _syncQuiet();
        }
      }
      notifyListeners();
    } else if (session != null) {
      notifyListeners();
    }
  }

  Future<void> _syncQuiet() async {
    if (_syncing) return;
    _syncing = true;
    try {
      final previous = snapshot;
      final next = await repository.sync();
      now = next.now;
      snapshot = next;
      chess = next.chess;
      _lastSyncAt = now;
      _handleSnapshotChange(previous, next);
      notifyListeners();
    } catch (error) {
      debugPrint('Senkronizasyon hatası: $error');
    } finally {
      _syncing = false;
    }
  }

  void _handleSnapshotChange(SessionSnapshot? previous, SessionSnapshot next) {
    if (_hasSnapshot && previous != null) {
      final previousSession = previous.session;
      final current = next.session;
      if (previousSession != null) {
        if (current == null && previousSession.isOpen) {
          audio.playChime();
        } else if (current != null &&
            current.id == previousSession.id &&
            current.currentStepIndex != previousSession.currentStepIndex) {
          audio.playChime();
        }
      }
    }
    _hasSnapshot = true;

    final pending = next.chess.pendingBreaks;
    final newPending = pending
        .where((item) => !_knownChessPending.contains(item.stepId))
        .toList();
    _knownChessPending.addAll(pending.map((item) => item.stepId));
    if (newPending.isNotEmpty && _foreground && chessPrompt == null) {
      chessPrompt = newPending.first;
    }
  }

  Future<void> sync() async {
    if (_syncing) return;
    _syncing = true;
    try {
      final previous = snapshot;
      final next = await repository.sync();
      now = next.now;
      snapshot = next;
      chess = next.chess;
      _lastSyncAt = now;
      _handleSnapshotChange(previous, next);
      settings = await repository.getSettings();
      notifyListeners();
    } finally {
      _syncing = false;
    }
  }

  Future<void> startSession({
    required int planId,
    String? subject,
    String? note,
  }) async {
    final previous = snapshot;
    final next = await repository.startSession(
      planId: planId,
      subject: subject,
      note: note,
    );
    snapshot = next;
    chess = next.chess;
    now = next.now;
    _handleSnapshotChange(previous, next);
    if (!_foreground) {
      await _scheduleNotification();
    }
    notifyListeners();
    // İzin isteği oturumu bekletmesin; kullanıcı reddetse de sayaç çalışır.
    unawaited(notifications.requestPermissions());
  }

  Future<void> pauseSession() async {
    final previous = snapshot;
    final next = await repository.pauseSession();
    snapshot = next;
    chess = next.chess;
    now = next.now;
    _handleSnapshotChange(previous, next);
    await notifications.cancel();
    notifyListeners();
  }

  Future<void> resumeSession() async {
    final previous = snapshot;
    final next = await repository.resumeSession();
    snapshot = next;
    chess = next.chess;
    now = next.now;
    _handleSnapshotChange(previous, next);
    notifyListeners();
  }

  Future<void> skipStep() async {
    final previous = snapshot;
    final next = await repository.skipStep();
    snapshot = next;
    chess = next.chess;
    now = next.now;
    _handleSnapshotChange(previous, next);
    await notifications.cancel();
    notifyListeners();
  }

  Future<void> finishSession() async {
    final previous = snapshot;
    final next = await repository.finishSession();
    snapshot = next;
    chess = next.chess;
    now = next.now;
    _handleSnapshotChange(previous, next);
    await notifications.cancel();
    await loadStats();
    notifyListeners();
  }

  Future<void> updateSessionMeta({String? subject, String? note}) async {
    final session = snapshot?.session;
    if (session == null) return;
    final next = await repository.updateSessionMeta(
      session.id,
      subject: subject,
      note: note,
    );
    snapshot = next;
    now = next.now;
    await sync();
  }

  Future<void> updateHistoryMeta(
    int sessionId, {
    required String? subject,
    required String? note,
  }) async {
    await repository.updateSessionMeta(sessionId, subject: subject, note: note);
    snapshot = await repository.sync();
    notifyListeners();
  }

  Future<void> onAppPaused() async {
    _foreground = false;
    if (snapshot?.session?.isOpen == true) {
      try {
        await repository.markBackgrounded();
        await _scheduleNotification();
      } catch (error) {
        debugPrint('Arka plan geçişi hazırlanamadı: $error');
      }
    }
  }

  Future<void> onAppResumed() async {
    _foreground = true;
    await notifications.cancel();
    try {
      await sync();
    } catch (error) {
      debugPrint('Uygulama dönüş senkronizasyonu başarısız: $error');
    }
  }

  Future<void> _scheduleNotification() async {
    final session = snapshot?.session;
    final step = session?.currentStep;
    if (session == null || !session.isOpen || step == null) {
      await notifications.cancel();
      return;
    }
    final deadline = step.deadlineAt(now);
    if (deadline == null) {
      await notifications.cancel();
      return;
    }
    final next = session.nextStep;
    final title = step.isWork ? 'Çalışma süresi bitti' : 'Mola bitti';
    final body = next == null
        ? 'Oturum tamamlandı. Pomowork\'u açıp özetini görebilirsin.'
        : 'Sıradaki: ${next.label} · ${next.plannedSeconds ~/ 60} dk';
    await notifications.scheduleStep(
      deadline: deadline,
      title: title,
      body: body,
    );
  }

  Future<void> saveName(String name) async {
    await repository.saveDisplayName(name);
    settings = await repository.getSettings();
    notifyListeners();
  }

  Future<void> finishOnboarding(String name, int? initialRating) async {
    await repository.saveDisplayName(name);
    if (initialRating != null) {
      await repository.setInitialChessRating(initialRating);
    }
    settings = await repository.getSettings();
    plans = await repository.getPlans();
    final next = await repository.sync();
    snapshot = next;
    chess = next.chess;
    _knownChessPending.addAll(
      next.chess.pendingBreaks.map((item) => item.stepId),
    );
    notifyListeners();
  }

  Future<void> saveTheme(String mode) async {
    await repository.saveThemeMode(mode);
    settings = await repository.getSettings();
    notifyListeners();
  }

  Future<void> savePlan(WorkPlan plan) async {
    await repository.savePlan(plan);
    plans = await repository.getPlans();
    notifyListeners();
  }

  Future<void> deletePlan(int planId) async {
    await repository.deletePlan(planId);
    plans = await repository.getPlans();
    notifyListeners();
  }

  Future<void> makePlanDefault(int planId) async {
    await repository.setDefaultPlan(planId);
    plans = await repository.getPlans();
    notifyListeners();
  }

  Future<void> loadHistory(HistoryFilter filter) async {
    history = await repository.history(filter);
    notifyListeners();
  }

  Future<void> deleteHistorySession(int sessionId) async {
    await repository.deleteSession(sessionId);
    snapshot = await repository.sync();
    await loadStats();
    notifyListeners();
  }

  Future<void> loadStats() async {
    stats = await repository.stats();
    notifyListeners();
  }

  Future<void> shareCsv(HistoryFilter filter) async {
    final sessions = await repository.history(filter);
    await csv.share(sessions);
  }

  Future<ChessSummary> loadChessOverview() async {
    final overview = await repository.chessOverview();
    chess = overview;
    notifyListeners();
    return overview;
  }

  Future<void> setInitialChessRating(int rating) async {
    final overview = await repository.setInitialChessRating(rating);
    chess = overview;
    settings = await repository.getSettings();
    notifyListeners();
  }

  Future<void> logBreakChess({
    required int stepId,
    required String result,
    required int modeMinutes,
    required int delta,
  }) async {
    final overview = await repository.logBreakChess(
      stepId: stepId,
      result: result,
      modeMinutes: modeMinutes,
      delta: delta,
    );
    chess = overview;
    chessPrompt = null;
    _knownChessPending.addAll(
      overview.pendingBreaks.map((item) => item.stepId),
    );
    settings = await repository.getSettings();
    notifyListeners();
  }

  Future<void> logManualChess({
    required String result,
    required int modeMinutes,
    required int delta,
  }) async {
    final overview = await repository.logManualChess(
      result: result,
      modeMinutes: modeMinutes,
      delta: delta,
    );
    chess = overview;
    settings = await repository.getSettings();
    notifyListeners();
  }

  Future<void> declineChessBreak(int stepId) async {
    final summary = await repository.declineChessBreak(stepId);
    chess = summary;
    chessPrompt = null;
    _knownChessPending.add(stepId);
    notifyListeners();
  }

  void dismissChessPrompt() {
    final pending = chessPrompt;
    if (pending != null) {
      _knownChessPending.add(pending.stepId);
    }
    chessPrompt = null;
    notifyListeners();
  }

  Future<void> clearAllData() async {
    await notifications.cancel();
    await repository.clearAllData();
    settings = await repository.getSettings();
    plans = await repository.getPlans();
    snapshot = await repository.sync();
    chess = snapshot?.chess;
    stats = null;
    history = [];
    chessPrompt = null;
    _knownChessPending.clear();
    _hasSnapshot = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    audio.dispose();
    super.dispose();
  }
}
