import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatting.dart';
import '../data/models.dart';
import '../state/pomodoro_controller.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.refreshToken});

  final int refreshToken;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  DateTime? _from;
  DateTime? _to;
  final _label = TextEditingController();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant HistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  HistoryFilter get _filter =>
      HistoryFilter(from: _from, to: _to, label: _label.text);

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await context.read<PomodoroController>().loadHistory(_filter);
    } on AppException catch (error) {
      _message(error.message);
    } catch (error) {
      _message('Geçmiş yüklenemedi: $error');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate({required bool from}) async {
    final initial = (from ? _from : _to) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
      helpText: from ? 'Başlangıç tarihi' : 'Bitiş tarihi',
    );
    if (picked == null) return;
    setState(() {
      if (from) {
        _from = picked;
      } else {
        _to = picked;
      }
    });
  }

  Future<void> _share() async {
    try {
      await context.read<PomodoroController>().shareCsv(_filter);
    } on AppException catch (error) {
      _message(error.message);
    } catch (error) {
      _message('CSV paylaşılamadı: $error');
    }
  }

  Future<void> _delete(WorkSession session) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        content: Text(
          '${formatDate(session.startedAt)} tarihli oturum ve tüm adımları kalıcı olarak silinecek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await context.read<PomodoroController>().deleteHistorySession(session.id);
      await _load();
    } on AppException catch (error) {
      _message(error.message);
    }
  }

  Future<void> _editMeta(WorkSession session) async {
    final subject = TextEditingController(text: session.subject ?? '');
    final note = TextEditingController(text: session.note ?? '');
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Oturum bilgisi'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subject,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Konu / ders'),
              ),
              TextField(
                controller: note,
                maxLines: 3,
                maxLength: 2000,
                decoration: const InputDecoration(
                  labelText: 'Not',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    if (save == true && mounted) {
      try {
        await context.read<PomodoroController>().updateHistoryMeta(
          session.id,
          subject: subject.text.trim(),
          note: note.text.trim(),
        );
        await _load();
      } on AppException catch (error) {
        _message(error.message);
      }
    }
    subject.dispose();
    note.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PomodoroController>();
    final sessions = controller.history;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          _FilterCard(
            from: _from,
            to: _to,
            label: _label,
            loading: _loading,
            onPickFrom: () => _pickDate(from: true),
            onPickTo: () => _pickDate(from: false),
            onApply: _load,
            onClear: () {
              setState(() {
                _from = null;
                _to = null;
                _label.clear();
              });
              _load();
            },
            onShare: _share,
          ),
          const SizedBox(height: 14),
          if (sessions.isEmpty && !_loading)
            const _EmptyHistory()
          else
            ...sessions.map(
              (session) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _HistoryCard(
                  session: session,
                  onEdit: () => _editMeta(session),
                  onDelete: () => _delete(session),
                ),
              ),
            ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard({
    required this.from,
    required this.to,
    required this.label,
    required this.loading,
    required this.onPickFrom,
    required this.onPickTo,
    required this.onApply,
    required this.onClear,
    required this.onShare,
  });

  final DateTime? from;
  final DateTime? to;
  final TextEditingController label;
  final bool loading;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final VoidCallback onApply;
  final VoidCallback onClear;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _DateButton(
                    label: 'Başlangıç',
                    value: from,
                    onPressed: onPickFrom,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DateButton(
                    label: 'Bitiş',
                    value: to,
                    onPressed: onPickTo,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: label,
              decoration: const InputDecoration(
                labelText: 'Etiket',
                hintText: 'Örn. Matematik',
                prefixIcon: Icon(Icons.search),
                isDense: true,
              ),
              onSubmitted: (_) => onApply(),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: loading ? null : onApply,
                    icon: const Icon(Icons.filter_alt_outlined, size: 18),
                    label: const Text('Filtrele'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onClear,
                  child: const Text('Temizle'),
                ),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: 'CSV olarak paylaş',
                  onPressed: onShare,
                  icon: const Icon(Icons.ios_share_outlined),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({
    required this.label,
    required this.value,
    required this.onPressed,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        alignment: Alignment.centerLeft,
      ),
      child: Row(
        children: [
          const Icon(Icons.calendar_month_outlined, size: 17),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              value == null ? label : formatDate(value!),
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.session,
    required this.onEdit,
    required this.onDelete,
  });

  final WorkSession session;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final executed = session.steps
        .where((step) => step.status != SessionStepStatus.pending)
        .toList();
    final pending = session.steps
        .where((step) => step.status == SessionStepStatus.pending)
        .length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatDate(session.startedAt),
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'Başladı: ${formatTime(session.startedAt)}${session.endedAt == null ? '' : ' · Bitirdi: ${formatTime(session.endedAt!)}'}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _StatusBadge(session: session),
                    if (session.subject?.isNotEmpty == true) ...[
                      const SizedBox(height: 4),
                      Text(
                        session.subject!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...executed.map((step) {
              final chess = step.chess;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: step.isWork ? AppTheme.coral : AppTheme.blue,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 5,
                        children: [
                          Text(
                            _stepText(step),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 12.5,
                            ),
                          ),
                          if (chess != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.coral.withValues(alpha: 0.10),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '♟ ${chess.resultLabel} · ${chess.modeMinutes} dk · ${formatSigned(chess.ratingDelta)}',
                                style: const TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.coral,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (step.startedAt != null)
                      Text(
                        '${formatTime(step.startedAt!)}–${step.endedAt == null ? '' : formatTime(step.endedAt!)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontSize: 9.5,
                        ),
                      ),
                  ],
                ),
              );
            }),
            if (executed.isEmpty)
              Text('Kaydedilmiş adım yok.', style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            Text(
              'Toplam çalışma: ${formatDuration(session.totalWorkSeconds)}, toplam ara: ${formatDuration(session.totalBreakSeconds)}',
              style: theme.textTheme.bodySmall,
            ),
            if (session.totalPauseSeconds > 0)
              Text(
                'Toplam duraklatma: ${formatDuration(session.totalPauseSeconds)}',
                style: theme.textTheme.bodySmall,
              ),
            if (pending > 0) ...[
              const SizedBox(height: 4),
              Text(
                '$pending adım tamamlanmadı.',
                style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
              ),
            ],
            if (session.note?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.45,
                  ),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(session.note!, style: theme.textTheme.bodySmall),
              ),
            ],
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Düzenle'),
                ),
                TextButton.icon(
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: theme.colorScheme.error,
                  ),
                  label: Text(
                    'Sil',
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _stepText(SessionStep step) {
    if (step.status == SessionStepStatus.skipped) {
      return 'Atlandı · ${step.shortLabel}';
    }
    if (step.status == SessionStepStatus.partial) {
      return '${formatStepMinutes(step.actualSeconds)} ${step.shortLabel} '
          '(planlanan ${formatStepMinutes(step.plannedSeconds)})';
    }
    if (step.status == SessionStepStatus.paused) {
      return '${formatStepMinutes(step.actualSeconds)} ${step.shortLabel} (duraklatıldı)';
    }
    return '${formatStepMinutes(step.plannedSeconds)} ${step.shortLabel}';
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.session});

  final WorkSession session;

  @override
  Widget build(BuildContext context) {
    final abandoned =
        session.status == SessionStatus.abandoned ||
        (session.status == SessionStatus.completed &&
            session.closeReason == 'manual' &&
            session.steps.any(
              (step) => step.status == SessionStepStatus.pending,
            ));
    final color = abandoned ? Colors.amber.shade800 : AppTheme.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        abandoned ? 'Erken bitirildi' : session.statusLabel,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 24),
      child: Column(
        children: [
          Icon(
            Icons.history,
            size: 52,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 12),
          const Text(
            'Henüz kayıt yok',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'İlk oturumunu tamamladığında burada ayrıntılı geçmişin görünecek.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
