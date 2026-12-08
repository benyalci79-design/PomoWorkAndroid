import 'package:flutter_test/flutter_test.dart';
import 'package:pomowork_mobile/data/app_database.dart';
import 'package:pomowork_mobile/data/models.dart';
import 'package:pomowork_mobile/data/pomodoro_repository.dart';
import 'package:pomowork_mobile/services/csv_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  late AppDatabase database;
  late PomodoroRepository repository;
  late DateTime now;

  setUp(() async {
    now = DateTime(2026, 12, 8, 10);
    database = AppDatabase(
      factory: databaseFactoryFfi,
      customPath: inMemoryDatabasePath,
    );
    repository = PomodoroRepository(database, clock: () => now);
    await repository.initialize();
  });

  tearDown(() async {
    await database.close();
  });

  test('varsayılan plan ve ayarlar oluşturulur', () async {
    final settings = await repository.getSettings();
    final plans = await repository.getPlans();
    expect(settings.displayName, isEmpty);
    expect(settings.chessRating, isNull);
    expect(plans, hasLength(1));
    expect(plans.first.name, 'Klasik 25/5');
    expect(plans.first.isDefault, isTrue);
    expect(plans.first.steps, hasLength(8));
    expect(plans.first.steps.first.durationMinutes, 25);
    expect(plans.first.steps.last.type, StepType.longBreak);
    expect(plans.first.steps.last.durationMinutes, 15);
  });

  test('oturum başlatma, duraklatma ve devam etme süreyi korur', () async {
    final plan = (await repository.getPlans()).first;
    var snapshot = await repository.startSession(
      planId: plan.id!,
      subject: 'Matematik',
    );
    expect(snapshot.session, isNotNull);
    expect(snapshot.session!.status, SessionStatus.active);
    expect(snapshot.currentStep!.type, StepType.work);
    expect(snapshot.remainingMs, 25 * 60 * 1000);

    now = now.add(const Duration(minutes: 5));
    snapshot = await repository.sync();
    expect(snapshot.remainingMs, 20 * 60 * 1000);

    snapshot = await repository.pauseSession();
    expect(snapshot.session!.status, SessionStatus.paused);
    expect(snapshot.currentStep!.status, SessionStepStatus.paused);
    final pausedRemaining = snapshot.remainingMs;

    now = now.add(const Duration(minutes: 10));
    snapshot = await repository.sync();
    expect(snapshot.session!.status, SessionStatus.paused);
    expect(snapshot.remainingMs, pausedRemaining);

    snapshot = await repository.resumeSession();
    expect(snapshot.session!.status, SessionStatus.active);
    expect(snapshot.remainingMs, pausedRemaining);

    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 20));
    snapshot = await repository.sync();
    expect(snapshot.session!.currentStepIndex, 1);
    expect(snapshot.currentStep!.type, StepType.shortBreak);
    expect(snapshot.session!.steps.first.status, SessionStepStatus.completed);
  });

  test('otomatik geçiş adımları sırayla ilerletir', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 25));
    var snapshot = await repository.sync();
    expect(snapshot.session!.currentStepIndex, 1);
    expect(snapshot.currentStep!.type, StepType.shortBreak);
    now = now.add(const Duration(minutes: 5));
    snapshot = await repository.sync();
    expect(snapshot.session!.currentStepIndex, 2);
    expect(snapshot.currentStep!.type, StepType.work);
    expect(snapshot.chess.pendingBreaks, hasLength(1));
    expect(
      snapshot.chess.pendingBreaks.first.stepId,
      snapshot.session!.steps[1].id,
    );
  });

  test('hareketsizlik oturumu son görülme anında duraklatır', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    now = now.add(const Duration(minutes: 10));
    final snapshot = await repository.sync();
    expect(snapshot.session!.status, SessionStatus.paused);
    expect(snapshot.currentStep!.status, SessionStepStatus.paused);
    expect(snapshot.remainingMs, 25 * 60 * 1000);
    final pauses = snapshot.session!.pauses;
    expect(pauses, hasLength(1));
    expect(pauses.first.reason, 'inactivity');
  });

  test('arka plana alınan uygulamada süre akışı devam eder', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 30));
    final snapshot = await repository.sync();
    expect(snapshot.session, isNotNull);
    expect(snapshot.session!.status, SessionStatus.active);
    expect(snapshot.session!.currentStepIndex, 2);
    expect(snapshot.currentStep!.type, StepType.work);
    expect(snapshot.session!.pauses, isEmpty);
    expect(snapshot.chess.pendingBreaks, hasLength(1));
  });

  test('12 saatten uzun sessizlik oturumu yarıda bırakır', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    now = now.add(const Duration(hours: 13));
    final snapshot = await repository.sync();
    expect(snapshot.session, isNull);
    expect(snapshot.lastSession, isNotNull);
    expect(snapshot.lastSession!.status, SessionStatus.abandoned);
  });

  test('otomatik geçiş kapalıysa adım sonunda bekler', () async {
    final manual = await repository.savePlan(
      WorkPlan(
        name: 'Manuel 10/5',
        mode: 'standard',
        autoAdvance: false,
        isDefault: false,
        workMinutes: 10,
        shortBreakMinutes: 5,
        longBreakMinutes: 10,
        longBreakEvery: 2,
        totalSets: 2,
        steps: const [],
      ),
    );
    await repository.startSession(planId: manual.id!);
    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 10));
    final snapshot = await repository.sync();
    expect(snapshot.session!.status, SessionStatus.paused);
    expect(snapshot.session!.currentStepIndex, 1);
    expect(snapshot.currentStep!.status, SessionStepStatus.pending);
    expect(snapshot.session!.pauses.single.reason, 'step_end');
  });

  test('erken bitirme kısmi süreyi kaydeder', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    now = now.add(const Duration(minutes: 3));
    final snapshot = await repository.finishSession();
    expect(snapshot.session, isNull);
    expect(snapshot.lastSession!.status, SessionStatus.completed);
    expect(snapshot.lastSession!.closeReason, 'manual');
    expect(snapshot.lastSession!.totalWorkSeconds, 180);
    expect(snapshot.lastSession!.steps.first.status, SessionStepStatus.partial);
  });

  test('tam oturum toplamları ve istatistikleri hesaplar', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!, subject: 'Fizik');
    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 130));
    final snapshot = await repository.sync();
    expect(snapshot.session, isNull);
    expect(snapshot.lastSession!.status, SessionStatus.completed);
    expect(snapshot.lastSession!.totalWorkSeconds, 100 * 60);
    expect(snapshot.lastSession!.totalBreakSeconds, 30 * 60);
    expect(snapshot.lastSession!.completedSteps, 8);

    final stats = await repository.stats();
    expect(stats.today.workSeconds, 100 * 60);
    expect(stats.today.breakSeconds, 30 * 60);
    expect(stats.today.sessions, 1);
    expect(stats.streakDays, 1);
    expect(stats.daily.last.workSeconds, 100 * 60);
    expect(stats.labels.single.label, 'Fizik');
    expect(stats.labels.single.sessions, 1);
  });

  test('satranç reytingi mola kaydı ve manuel maçla güncellenir', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 30));
    var snapshot = await repository.sync();
    expect(snapshot.chess.pendingBreaks, hasLength(1));
    final stepId = snapshot.chess.pendingBreaks.first.stepId;

    var overview = await repository.setInitialChessRating(1500);
    expect(overview.rating, 1500);
    expect(overview.initialRatingLocked, isFalse);

    overview = await repository.logBreakChess(
      stepId: stepId,
      result: 'win',
      modeMinutes: 5,
      delta: 8,
    );
    expect(overview.rating, 1508);
    expect(overview.pendingBreaks, isEmpty);
    expect(overview.stats.total, 1);
    expect(overview.stats.wins, 1);
    expect(overview.initialRatingLocked, isTrue);

    overview = await repository.logManualChess(
      result: 'loss',
      modeMinutes: 10,
      delta: -5,
    );
    expect(overview.rating, 1503);
    expect(overview.entries, hasLength(2));
    expect(overview.entries.first.source, 'manual');
    expect(overview.stats.total, 2);

    await expectLater(
      repository.setInitialChessRating(1600),
      throwsA(isA<AppException>()),
    );
  });

  test('mola satranç kaydı reddedilebilir ve bir kez kaydedilir', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!);
    await repository.markBackgrounded();
    now = now.add(const Duration(minutes: 30));
    final snapshot = await repository.sync();
    final stepId = snapshot.chess.pendingBreaks.first.stepId;
    await repository.setInitialChessRating(1200);
    await repository.declineChessBreak(stepId);
    final summary = await repository.chessSummary();
    expect(summary.pendingBreaks, isEmpty);
    await expectLater(
      repository.logBreakChess(
        stepId: stepId,
        result: 'win',
        modeMinutes: 5,
        delta: 5,
      ),
      throwsA(isA<AppException>()),
    );
  });

  test('plan doğrulama ve varsayılan plan davranışı', () async {
    await expectLater(
      repository.savePlan(
        WorkPlan(
          name: ' ',
          mode: 'standard',
          autoAdvance: true,
          isDefault: false,
          workMinutes: 25,
          shortBreakMinutes: 5,
          longBreakMinutes: 15,
          longBreakEvery: 4,
          totalSets: 4,
          steps: const [],
        ),
      ),
      throwsA(isA<AppException>()),
    );

    final plan = await repository.savePlan(
      WorkPlan(
        name: 'Özel plan',
        mode: 'custom',
        autoAdvance: true,
        isDefault: true,
        workMinutes: 30,
        shortBreakMinutes: 5,
        longBreakMinutes: 15,
        longBreakEvery: 2,
        totalSets: 2,
        steps: const [
          PlanStep(
            planId: 0,
            index: 0,
            type: StepType.work,
            durationMinutes: 30,
          ),
          PlanStep(
            planId: 0,
            index: 1,
            type: StepType.shortBreak,
            durationMinutes: 5,
          ),
        ],
      ),
    );
    expect(plan.isDefault, isTrue);
    expect(plan.isCustom, isTrue);
    expect(plan.steps, hasLength(2));
    expect(plan.longBreakEvery, 2);
    final plans = await repository.getPlans();
    expect(plans.where((item) => item.isDefault), hasLength(1));
  });

  test('geçmiş filtresi ve CSV çıktısı', () async {
    final plan = (await repository.getPlans()).first;
    await repository.startSession(planId: plan.id!, subject: 'Matematik');
    now = now.add(const Duration(minutes: 3));
    await repository.finishSession();
    final history = await repository.history(const HistoryFilter(label: 'mat'));
    expect(history, hasLength(1));
    expect(history.first.subject, 'Matematik');
    final empty = await repository.history(const HistoryFilter(label: 'fizik'));
    expect(empty, isEmpty);
    final csv = CsvService().build(history);
    expect(csv, contains('Oturum No'));
    expect(csv, contains('Matematik'));
    expect(csv, contains('Çalışma'));
  });

  test('ad ve tema ayarları kaydedilir', () async {
    await repository.saveDisplayName('Bayram');
    await repository.saveThemeMode('dark');
    final settings = await repository.getSettings();
    expect(settings.displayName, 'Bayram');
    expect(settings.themeMode, 'dark');
    await expectLater(
      repository.saveDisplayName('A'),
      throwsA(isA<AppException>()),
    );
  });
}
