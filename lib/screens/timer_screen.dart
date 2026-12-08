import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatting.dart';
import '../data/models.dart';
import '../state/pomodoro_controller.dart';
import '../widgets/chess_overview_sheet.dart';
import '../widgets/timer_ring.dart';

class TimerScreen extends StatefulWidget {
  const TimerScreen({super.key, required this.onOpenPlans});

  final VoidCallback onOpenPlans;

  @override
  State<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends State<TimerScreen> {
  final _subjectController = TextEditingController();
  final _noteController = TextEditingController();
  int? _selectedPlanId;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final plans = context.read<PomodoroController>().plans;
    _selectedPlanId = _defaultPlanId(plans);
  }

  int? _defaultPlanId(List<WorkPlan> plans) {
    if (plans.isEmpty) return null;
    for (final plan in plans) {
      if (plan.isDefault) return plan.id;
    }
    return plans.first.id;
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _start(PomodoroController controller) async {
    final plans = controller.plans;
    if (plans.isEmpty) {
      _message('Önce bir plan oluştur.');
      return;
    }
    final planId = _selectedPlanId ?? _defaultPlanId(plans);
    if (planId == null) {
      _message('Plan seç.');
      return;
    }
    setState(() => _busy = true);
    try {
      await controller.startSession(
        planId: planId,
        subject: _subjectController.text.trim(),
        note: _noteController.text.trim(),
      );
      _noteController.clear();
    } on AppException catch (error) {
      _message(error.message);
    } catch (error) {
      _message('Oturum başlatılamadı: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _action(Future<void> Function() action) async {
    try {
      await action();
    } on AppException catch (error) {
      _message(error.message);
    } catch (error) {
      _message('İşlem tamamlanamadı: $error');
    }
  }

  Future<void> _finish() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Oturum bitirilsin mi?'),
        content: const Text(
          'Geçen süre kaydedilir. Tamamlanmayan adımlar yarım kalan oturum olarak geçmişe işlenir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Oturumu bitir'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _action(context.read<PomodoroController>().finishSession);
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PomodoroController>();
    final session = controller.snapshot?.session;
    if (session != null) {
      return _ActiveTimer(
        controller: controller,
        session: session,
        onFinish: _finish,
        onAction: _action,
        onMessage: _message,
      );
    }
    return _buildIdle(context, controller);
  }

  Widget _buildIdle(BuildContext context, PomodoroController controller) {
    final theme = Theme.of(context);
    final plans = controller.plans;
    final selectedId = plans.any((plan) => plan.id == _selectedPlanId)
        ? _selectedPlanId
        : _defaultPlanId(plans);
    final selectedPlan = plans.where((plan) => plan.id == selectedId).isEmpty
        ? null
        : plans.firstWhere((plan) => plan.id == selectedId);
    final stats = controller.stats;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Row(
          children: [
            Expanded(
              child: _SmallStat(
                label: 'Bugün çalışma',
                value: stats == null
                    ? '—'
                    : formatDuration(stats.today.workSeconds),
                icon: Icons.today_outlined,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SmallStat(
                label: 'Gün serisi',
                value: stats == null ? '—' : '${stats.streakDays} gün',
                icon: Icons.local_fire_department_outlined,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'YENİ OTURUM',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              letterSpacing: 1.6,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Çalışma planını seç',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: widget.onOpenPlans,
                      child: const Text('Planlar'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<int>(
                  initialValue: selectedId,
                  decoration: const InputDecoration(
                    labelText: 'Plan',
                    prefixIcon: Icon(Icons.menu_open_outlined),
                  ),
                  items: plans
                      .map(
                        (plan) => DropdownMenuItem<int>(
                          value: plan.id,
                          child: Text(
                            plan.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setState(() => _selectedPlanId = value),
                ),
                if (selectedPlan != null) ...[
                  const SizedBox(height: 10),
                  Text(selectedPlan.summary, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.repeat, size: 14),
                        label: Text(
                          selectedPlan.autoAdvance
                              ? 'Otomatik geçiş'
                              : 'Manuel geçiş',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: const Icon(
                          Icons.format_list_numbered,
                          size: 14,
                        ),
                        label: Text('${selectedPlan.steps.length} adım'),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 16),
                TextField(
                  controller: _subjectController,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Konu / ders (isteğe bağlı)',
                    hintText: 'Örn. Matematik, proje, kitap',
                    prefixIcon: Icon(Icons.label_outline),
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  maxLines: 3,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Not (isteğe bağlı)',
                    hintText: 'Bu oturumda neye odaklanacaksın?',
                    alignLabelWithHint: true,
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _busy || plans.isEmpty
                      ? null
                      : () => _start(controller),
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.play_arrow_rounded),
                  label: const Text('Oturumu başlat'),
                ),
                if (plans.isEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Henüz plan yok. Planlar sekmesinden yeni bir plan oluştur.',
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (controller.chess?.pendingCount != null &&
            controller.chess!.pendingCount > 0) ...[
          const SizedBox(height: 14),
          Card(
            child: ListTile(
              leading: const Text(
                '♞',
                style: TextStyle(fontSize: 24, color: AppTheme.coral),
              ),
              title: Text(
                '${controller.chess!.pendingCount} bekleyen satranç kaydı',
              ),
              subtitle: const Text('Mola sonuçlarını reytingine işle.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showChessOverviewSheet(context),
            ),
          ),
        ],
        if (controller.snapshot?.lastSession != null) ...[
          const SizedBox(height: 14),
          _LastSessionCard(session: controller.snapshot!.lastSession!),
        ],
      ],
    );
  }
}

class _ActiveTimer extends StatelessWidget {
  const _ActiveTimer({
    required this.controller,
    required this.session,
    required this.onFinish,
    required this.onAction,
    required this.onMessage,
  });

  final PomodoroController controller;
  final WorkSession session;
  final Future<void> Function() onFinish;
  final Future<void> Function(Future<void> Function()) onAction;
  final void Function(String) onMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final step = session.currentStep;
    if (step == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final plannedMs = step.plannedSeconds * 1000;
    final remaining = step.remainingMsAt(controller.now);
    final progress = plannedMs == 0 ? 0.0 : remaining / plannedMs;
    final isActive = session.status == SessionStatus.active;
    final statusColor = isActive ? AppTheme.green : Colors.amber.shade700;
    final ringSize = math.min(286.0, MediaQuery.sizeOf(context).width - 78);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: statusColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            isActive ? 'DEVAM EDİYOR' : 'DURAKLATILDI',
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 9,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Oturum bilgisini düzenle',
                      onPressed: () => _editMeta(context),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TimerRing(
                  progress: progress,
                  size: ringSize,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        step.label.toUpperCase(),
                        style: const TextStyle(
                          color: AppTheme.coral,
                          fontSize: 10,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 7),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatClockMs(remaining),
                          key: const ValueKey('timer-text'),
                          style: TextStyle(
                            fontSize: 64,
                            height: 1,
                            letterSpacing: -2.8,
                            fontWeight: FontWeight.w800,
                            color: theme.colorScheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '${session.currentSetNumber}. set · ${step.index + 1}/${session.totalSteps} adım',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  session.planName,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  session.subject?.isNotEmpty == true
                      ? session.subject!
                      : 'Etiketsiz oturum',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 3),
                Text(
                  session.nextStep == null
                      ? 'Bu oturumun son adımı'
                      : 'Sıradaki: ${session.nextStep!.label} · ${session.nextStep!.plannedSeconds ~/ 60} dk',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (isActive)
                      FilledButton.icon(
                        onPressed: () => onAction(controller.pauseSession),
                        icon: const Icon(Icons.pause_rounded, size: 20),
                        label: const Text('Duraklat'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: () => onAction(controller.resumeSession),
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: Text(
                          step.status == SessionStepStatus.pending
                              ? 'Sonraki adıma geç'
                              : 'Devam et',
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () => onAction(controller.skipStep),
                      icon: const Icon(Icons.skip_next_rounded, size: 20),
                      label: const Text('Adımı atla'),
                    ),
                    TextButton(
                      onPressed: onFinish,
                      child: Text(
                        'Oturumu bitir',
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  ],
                ),
                if (session.note?.isNotEmpty == true) ...[
                  const SizedBox(height: 14),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest
                          .withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      session.note!,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _StepFlowCard(session: session),
        if (controller.chess?.pendingCount != null &&
            controller.chess!.pendingCount > 0) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Text(
                '♞',
                style: TextStyle(fontSize: 24, color: AppTheme.coral),
              ),
              title: Text(
                '${controller.chess!.pendingCount} bekleyen satranç kaydı',
              ),
              subtitle: const Text('Mola sonuçlarını reytingine işle.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => showChessOverviewSheet(context),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _editMeta(BuildContext context) async {
    final subjectController = TextEditingController(
      text: session.subject ?? '',
    );
    final noteController = TextEditingController(text: session.note ?? '');
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Oturum bilgisi',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: subjectController,
              decoration: const InputDecoration(labelText: 'Konu / ders'),
              maxLength: 100,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Not',
                alignLabelWithHint: true,
              ),
              maxLines: 3,
              maxLength: 2000,
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    if (result == true) {
      try {
        await controller.updateSessionMeta(
          subject: subjectController.text.trim(),
          note: noteController.text.trim(),
        );
      } on AppException catch (error) {
        onMessage(error.message);
      }
    }
    subjectController.dispose();
    noteController.dispose();
  }
}

class _StepFlowCard extends StatelessWidget {
  const _StepFlowCard({required this.session});

  final WorkSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Oturum akışı', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  '${session.completedSteps} / ${session.totalSteps}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...session.steps.map((step) {
              final isCurrent =
                  step.status == SessionStepStatus.active ||
                  step.status == SessionStepStatus.paused;
              final done = step.isTerminal;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Container(
                      width: 27,
                      height: 27,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isCurrent
                            ? AppTheme.coral
                            : done
                            ? AppTheme.green
                            : theme.colorScheme.surfaceContainerHighest,
                      ),
                      alignment: Alignment.center,
                      child: step.status == SessionStepStatus.skipped
                          ? const Icon(
                              Icons.remove,
                              size: 15,
                              color: Colors.white,
                            )
                          : done
                          ? const Icon(
                              Icons.check,
                              size: 15,
                              color: Colors.white,
                            )
                          : Text(
                              '${step.index + 1}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: isCurrent
                                    ? Colors.white
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: isCurrent ? AppTheme.coral : null,
                            ),
                          ),
                          Text(
                            step.statusLabel,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${step.plannedSeconds ~/ 60} dk',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _SmallStat extends StatelessWidget {
  const _SmallStat({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppTheme.coral),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 9.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LastSessionCard extends StatelessWidget {
  const _LastSessionCard({required this.session});

  final WorkSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'SON OTURUM',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.primary,
                    letterSpacing: 1.4,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const Spacer(),
                Chip(
                  label: Text(session.displayStatus),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              formatDate(session.startedAt),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 5),
            Text(
              '${session.planName} · Çalışma ${formatDuration(session.totalWorkSeconds)} · Ara ${formatDuration(session.totalBreakSeconds)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}
