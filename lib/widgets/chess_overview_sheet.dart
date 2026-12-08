import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatting.dart';
import '../data/models.dart';
import '../state/pomodoro_controller.dart';

Future<void> showChessOverviewSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => const ChessOverviewSheet(),
  );
}

Future<bool?> showChessMatchDialog(
  BuildContext context, {
  PendingChessBreak? prompt,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (context) => ChessMatchDialog(prompt: prompt),
  );
}

class ChessOverviewSheet extends StatefulWidget {
  const ChessOverviewSheet({super.key});

  @override
  State<ChessOverviewSheet> createState() => _ChessOverviewSheetState();
}

class _ChessOverviewSheetState extends State<ChessOverviewSheet> {
  final _rating = TextEditingController();
  ChessSummary? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _rating.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final data = await context.read<PomodoroController>().loadChessOverview();
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
        _rating.text = data.rating?.toString() ?? '';
      });
    } on AppException catch (error) {
      if (!mounted) return;
      setState(() => _loading = false);
      _message(error.message);
    }
  }

  Future<void> _saveInitialRating() async {
    final value = int.tryParse(_rating.text.trim());
    if (value == null) {
      _message('Geçerli bir reyting gir.');
      return;
    }
    try {
      await context.read<PomodoroController>().setInitialChessRating(value);
      await _load();
      _message('Satranç reytingin kaydedildi.');
    } on AppException catch (error) {
      _message(error.message);
    }
  }

  Future<void> _addManual() async {
    final changed = await showChessMatchDialog(context);
    if (changed == true) await _load();
  }

  Future<void> _openPending(PendingChessBreak item) async {
    final changed = await showChessMatchDialog(context, prompt: item);
    if (changed == true) await _load();
  }

  void _message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.88,
      maxChildSize: 0.96,
      minChildSize: 0.5,
      builder: (context, scrollController) {
        if (_loading) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = _data;
        if (data == null) {
          return const Center(child: Text('Satranç bilgileri yüklenemedi.'));
        }
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SATRANÇ',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppTheme.coral,
                          letterSpacing: 1.6,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        'Reyting ve maçlar',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _RatingHero(data: data),
            const SizedBox(height: 14),
            if (!data.initialRatingLocked) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        data.rating == null
                            ? 'Mevcut reytingini gir'
                            : 'Başlangıç reytingini düzelt',
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        data.rating == null
                            ? 'İlk maçtan önce bir kez girilir. Sonrasında maç sonuçlarıyla güncellenir.'
                            : 'İlk maç kaydından önce başlangıç değerini düzeltebilirsin.',
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _rating,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              decoration: const InputDecoration(
                                labelText: 'Reyting',
                                hintText: '100 - 4000',
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _saveInitialRating,
                            child: const Text('Kaydet'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Card(
              child: ListTile(
                leading: const Text(
                  '♞',
                  style: TextStyle(fontSize: 26, color: AppTheme.coral),
                ),
                title: const Text('Oturum dışı maç'),
                subtitle: const Text(
                  'Pomodoro oturumu olmadan oynadığın maçı reytinge işle.',
                ),
                trailing: FilledButton(
                  onPressed: data.rating == null ? null : _addManual,
                  child: const Text('+ Maç ekle'),
                ),
              ),
            ),
            if (data.pendingBreaks.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Bekleyen mola kayıtları',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 7),
              ...data.pendingBreaks.map(
                (item) => Card(
                  child: ListTile(
                    leading: const Text(
                      '♟',
                      style: TextStyle(fontSize: 22, color: AppTheme.coral),
                    ),
                    title: Text(
                      '${item.typeLabel} · ${formatStepMinutes(item.durationSeconds)}',
                    ),
                    subtitle: Text(
                      '${formatTime(item.endedAt)} · ${item.planName}${item.subject == null ? '' : ' · ${item.subject}'}',
                    ),
                    trailing: OutlinedButton(
                      onPressed: () => _openPending(item),
                      child: const Text('Kaydet'),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Text('Son satranç maçları', style: theme.textTheme.titleMedium),
                const Spacer(),
                Text(
                  '${data.stats.total} maç',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 7),
            if (data.entries.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      'Henüz satranç maçı kaydı yok.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                ),
              )
            else
              ...data.entries.map((entry) => _ChessEntryTile(entry: entry)),
            const SizedBox(height: 10),
            Text(
              'Reyting yalnızca girdiğin maç sonuçlarındaki kazanç/kayıp miktarı kadar değişir.',
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
              textAlign: TextAlign.center,
            ),
          ],
        );
      },
    );
  }
}

class _RatingHero extends StatelessWidget {
  const _RatingHero({required this.data});

  final ChessSummary data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        color: AppTheme.coral.withValues(alpha: 0.10),
        border: Border.all(color: AppTheme.coral.withValues(alpha: 0.24)),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.coral,
              borderRadius: BorderRadius.circular(15),
            ),
            alignment: Alignment.center,
            child: const Text(
              '♞',
              style: TextStyle(fontSize: 31, color: Colors.white, height: 1),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'MEVCUT REYTİNG',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: AppTheme.coral,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  data.rating?.toString() ?? '—',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1.4,
                  ),
                ),
                Text(
                  data.ratingSetAt == null
                      ? 'Henüz belirlenmedi'
                      : 'Başlangıç: ${formatDate(data.ratingSetAt!)}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Column(
            children: [
              _ChessStat(value: data.stats.wins, label: 'Kazanma'),
              const SizedBox(height: 4),
              _ChessStat(value: data.stats.losses, label: 'Kayıp'),
              const SizedBox(height: 4),
              _ChessStat(value: data.stats.draws, label: 'Beraberlik'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChessStat extends StatelessWidget {
  const _ChessStat({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$value',
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        const SizedBox(width: 4),
        SizedBox(
          width: 54,
          child: Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(fontSize: 7.5),
          ),
        ),
      ],
    );
  }
}

class _ChessEntryTile extends StatelessWidget {
  const _ChessEntryTile({required this.entry});

  final ChessEntry entry;

  @override
  Widget build(BuildContext context) {
    final color = entry.isWin
        ? AppTheme.green
        : entry.isLoss
        ? Theme.of(context).colorScheme.error
        : AppTheme.blue;
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        dense: true,
        leading: Container(
          width: 31,
          height: 31,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Text(
            entry.resultSymbol,
            style: TextStyle(color: color, fontWeight: FontWeight.w900),
          ),
        ),
        title: Text(
          '${entry.resultLabel} · ${entry.modeMinutes} dk',
          style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${formatDate(entry.playedAt)} ${formatTime(entry.playedAt)} · ${entry.planName ?? 'Oturum dışı'}'
          '${entry.subject == null ? '' : ' · ${entry.subject}'}',
          style: const TextStyle(fontSize: 10),
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatSigned(entry.ratingDelta),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: entry.ratingDelta < 0
                    ? Theme.of(context).colorScheme.error
                    : AppTheme.green,
              ),
            ),
            Text(
              '→ ${entry.ratingAfter}',
              style: const TextStyle(fontSize: 9.5),
            ),
          ],
        ),
      ),
    );
  }
}

class ChessMatchDialog extends StatefulWidget {
  const ChessMatchDialog({super.key, this.prompt});

  final PendingChessBreak? prompt;

  @override
  State<ChessMatchDialog> createState() => _ChessMatchDialogState();
}

class _ChessMatchDialogState extends State<ChessMatchDialog> {
  final _rating = TextEditingController();
  final _delta = TextEditingController();
  String? _result;
  int _mode = 5;
  int? _currentRating;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _currentRating = context.read<PomodoroController>().chess?.rating;
  }

  @override
  void dispose() {
    _rating.dispose();
    _delta.dispose();
    super.dispose();
  }

  bool get _manual => widget.prompt == null;

  void _setResult(String result) {
    setState(() {
      _result = result;
      final delta = int.tryParse(_delta.text);
      if (delta != null) {
        if (result == 'win' && delta < 0) {
          _delta.text = delta.abs().toString();
        } else if (result == 'loss' && delta > 0) {
          _delta.text = (-delta.abs()).toString();
        }
      }
    });
  }

  String get _preview {
    final rating = _currentRating;
    if (rating == null) return 'Önce mevcut reytingini gir.';
    final delta = int.tryParse(_delta.text.trim());
    if (delta == null) {
      return 'Reyting değişimini girince yeni reyting burada görünecek.';
    }
    return 'Yeni reyting: $rating → ${rating + delta} (${formatSigned(delta)})';
  }

  Future<void> _saveRating() async {
    final value = int.tryParse(_rating.text.trim());
    if (value == null) {
      setState(() => _error = 'Geçerli bir reyting gir.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<PomodoroController>().setInitialChessRating(value);
      setState(() => _currentRating = value);
    } on AppException catch (error) {
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveMatch() async {
    if (_result == null) {
      setState(() => _error = 'Maç sonucunu seç.');
      return;
    }
    final delta = int.tryParse(_delta.text.trim());
    if (delta == null) {
      setState(() => _error = 'Reyting değişimini gir.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final controller = context.read<PomodoroController>();
      if (_manual) {
        await controller.logManualChess(
          result: _result!,
          modeMinutes: _mode,
          delta: delta,
        );
      } else {
        await controller.logBreakChess(
          stepId: widget.prompt!.stepId,
          result: _result!,
          modeMinutes: _mode,
          delta: delta,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } on AppException catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'Kayıt yapılamadı: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    if (widget.prompt == null) {
      Navigator.pop(context, false);
      return;
    }
    setState(() => _busy = true);
    try {
      await context.read<PomodoroController>().declineChessBreak(
        widget.prompt!.stepId,
      );
      if (mounted) Navigator.pop(context, true);
    } on AppException catch (error) {
      setState(() {
        _busy = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prompt = widget.prompt;
    final rating = _currentRating;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 500),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                          prompt == null
                              ? 'OTURUM DIŞI MAÇ'
                              : 'MOLA TAMAMLANDI',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: AppTheme.coral,
                            letterSpacing: 1.4,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          prompt == null
                              ? 'Satranç maçı ekle'
                              : 'Satranç oynadın mı?',
                          style: theme.textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context, false),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              if (prompt != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.45,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${prompt.typeLabel} · ${formatStepMinutes(prompt.durationSeconds)}\n'
                    '${prompt.planName}${prompt.subject == null ? '' : ' · ${prompt.subject}'} · ${formatTime(prompt.endedAt)}',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              if (rating == null) ...[
                Text(
                  'Maç kaydı için önce mevcut satranç reytingini girmelisin.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _rating,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Mevcut reyting',
                    hintText: '100 - 4000',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _busy ? null : _saveRating,
                  child: const Text('Reytingi kaydet ve devam et'),
                ),
                if (!_manual) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _busy ? null : _decline,
                    child: const Text('Bu molada satranç oynamadım'),
                  ),
                ],
              ] else ...[
                Text(
                  'Mevcut reyting: $rating',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  emptySelectionAllowed: true,
                  selected: _result == null ? const {} : {_result!},
                  onSelectionChanged: (values) {
                    if (values.isNotEmpty) _setResult(values.first);
                  },
                  segments: const [
                    ButtonSegment(value: 'win', label: Text('Kazandım')),
                    ButtonSegment(value: 'loss', label: Text('Kaybettim')),
                    ButtonSegment(value: 'draw', label: Text('Beraberlik')),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _mode,
                        decoration: const InputDecoration(
                          labelText: 'Oyun modu',
                        ),
                        items: const [
                          DropdownMenuItem(value: 1, child: Text('1 dakika')),
                          DropdownMenuItem(value: 3, child: Text('3 dakika')),
                          DropdownMenuItem(value: 5, child: Text('5 dakika')),
                          DropdownMenuItem(value: 10, child: Text('10 dakika')),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _mode = value);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _delta,
                        keyboardType: const TextInputType.numberWithOptions(
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Reyting değişimi',
                          hintText: '+8 / -6',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(_preview, style: theme.textTheme.bodySmall),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (!_manual)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : _decline,
                          child: const Text('Oynamadım'),
                        ),
                      ),
                    if (!_manual) const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton(
                        onPressed: _busy ? null : _saveMatch,
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Maçı kaydet'),
                      ),
                    ),
                  ],
                ),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
