import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../data/models.dart';
import '../state/pomodoro_controller.dart';

class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key, required this.onStarted});

  final VoidCallback onStarted;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PomodoroController>();
    final plans = controller.plans;
    return Stack(
      children: [
        if (plans.isEmpty)
          const _EmptyPlans()
        else
          ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
            itemCount: plans.length,
            itemBuilder: (context, index) {
              final plan = plans[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _PlanCard(
                  plan: plan,
                  onStart: () => _showStartPlan(context, plan),
                  onEdit: () => showPlanEditor(context, plan: plan),
                  onDelete: () => _deletePlan(context, plan),
                  onDefault: () => _makeDefault(context, plan),
                ),
              );
            },
          ),
        Positioned(
          right: 18,
          bottom: 18,
          child: FloatingActionButton.extended(
            onPressed: () => showPlanEditor(context),
            icon: const Icon(Icons.add),
            label: const Text('Yeni plan'),
          ),
        ),
      ],
    );
  }

  Future<void> _showStartPlan(BuildContext context, WorkPlan plan) async {
    final started = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => _StartPlanSheet(plan: plan),
    );
    if (started == true) onStarted();
  }

  Future<void> _deletePlan(BuildContext context, WorkPlan plan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Plan silinsin mi?'),
        content: Text(
          '“${plan.name}” planı silinecek. Geçmiş oturumların etkilenmez.',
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
    if (ok != true || !context.mounted) return;
    try {
      await context.read<PomodoroController>().deletePlan(plan.id!);
    } on AppException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }

  Future<void> _makeDefault(BuildContext context, WorkPlan plan) async {
    try {
      await context.read<PomodoroController>().makePlanDefault(plan.id!);
    } on AppException catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    }
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.onStart,
    required this.onEdit,
    required this.onDelete,
    required this.onDefault,
  });

  final WorkPlan plan;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onDefault;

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
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        plan.name,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontSize: 19,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        plan.isCustom ? 'Adım adım plan' : 'Standart plan',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (plan.isDefault)
                  const _TinyBadge(text: 'Varsayılan', color: AppTheme.coral)
                else
                  _TinyBadge(
                    text: plan.autoAdvance ? 'Otomatik' : 'Manuel',
                    color: AppTheme.blue,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(plan.summary, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 5,
              runSpacing: 5,
              children: plan.steps
                  .map(
                    (step) => Chip(
                      label: Text(
                        '${step.durationMinutes} dk ${step.shortLabel}',
                        style: const TextStyle(fontSize: 9.5),
                      ),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                FilledButton.icon(
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded, size: 18),
                  label: const Text('Başlat'),
                ),
                const Spacer(),
                if (!plan.isDefault)
                  IconButton(
                    tooltip: 'Varsayılan yap',
                    onPressed: onDefault,
                    icon: const Icon(Icons.star_outline),
                  ),
                IconButton(
                  tooltip: 'Düzenle',
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Sil',
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline,
                    color: theme.colorScheme.error,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _TinyBadge extends StatelessWidget {
  const _TinyBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _EmptyPlans extends StatelessWidget {
  const _EmptyPlans();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.list_alt,
              size: 52,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 14),
            const Text(
              'Henüz plan yok',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Yeni plan düğmesiyle ilk çalışma ritmini oluştur.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _StartPlanSheet extends StatefulWidget {
  const _StartPlanSheet({required this.plan});

  final WorkPlan plan;

  @override
  State<_StartPlanSheet> createState() => _StartPlanSheetState();
}

class _StartPlanSheetState extends State<_StartPlanSheet> {
  final _subject = TextEditingController();
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() => _busy = true);
    try {
      await context.read<PomodoroController>().startSession(
        planId: widget.plan.id!,
        subject: _subject.text.trim(),
        note: _note.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } on AppException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Oturumu başlat',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(widget.plan.name, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 14),
          TextField(
            controller: _subject,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Konu / ders (isteğe bağlı)',
              prefixIcon: Icon(Icons.label_outline),
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _note,
            maxLines: 3,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: 'Not (isteğe bağlı)',
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy ? null : _start,
            icon: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded),
            label: const Text('Başlat'),
          ),
        ],
      ),
    );
  }
}

Future<void> showPlanEditor(BuildContext context, {WorkPlan? plan}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => PlanEditorSheet(plan: plan),
  );
}

class PlanEditorSheet extends StatefulWidget {
  const PlanEditorSheet({super.key, this.plan});

  final WorkPlan? plan;

  @override
  State<PlanEditorSheet> createState() => _PlanEditorSheetState();
}

class _PlanEditorSheetState extends State<PlanEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _work = TextEditingController(text: '25');
  final _short = TextEditingController(text: '5');
  final _long = TextEditingController(text: '15');
  final _every = TextEditingController(text: '4');
  final _sets = TextEditingController(text: '4');
  final List<_StepDraft> _drafts = [];
  String _mode = 'standard';
  bool _auto = true;
  bool _default = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    if (plan != null) {
      _name.text = plan.name;
      _mode = plan.mode;
      _auto = plan.autoAdvance;
      _default = plan.isDefault;
      _work.text = plan.workMinutes.toString();
      _short.text = plan.shortBreakMinutes.toString();
      _long.text = plan.longBreakMinutes.toString();
      _every.text = plan.longBreakEvery.toString();
      _sets.text = plan.totalSets.toString();
      if (plan.isCustom) {
        for (final step in plan.steps) {
          _drafts.add(
            _StepDraft(
              type: step.type,
              minutes: step.durationMinutes.toString(),
            ),
          );
        }
      }
    }
    if (_drafts.isEmpty) {
      _drafts.add(_StepDraft(type: StepType.work, minutes: '25'));
      _drafts.add(_StepDraft(type: StepType.shortBreak, minutes: '5'));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _work.dispose();
    _short.dispose();
    _long.dispose();
    _every.dispose();
    _sets.dispose();
    for (final draft in _drafts) {
      draft.dispose();
    }
    super.dispose();
  }

  void _addStep(String type, [String minutes = '5']) {
    setState(() {
      _drafts.add(_StepDraft(type: type, minutes: minutes));
    });
  }

  void _removeStep(int index) {
    if (_drafts.length <= 1) return;
    setState(() {
      _drafts.removeAt(index).dispose();
    });
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final List<PlanStep> steps;
      if (_mode == 'custom') {
        steps = _drafts.asMap().entries.map((entry) {
          return PlanStep(
            planId: widget.plan?.id ?? 0,
            index: entry.key,
            type: entry.value.type,
            durationMinutes: int.tryParse(entry.value.minutes.text) ?? 0,
          );
        }).toList();
      } else {
        steps = const [];
      }
      final plan = WorkPlan(
        id: widget.plan?.id,
        name: _name.text.trim(),
        mode: _mode,
        autoAdvance: _auto,
        isDefault: _default,
        workMinutes: int.tryParse(_work.text) ?? 25,
        shortBreakMinutes: int.tryParse(_short.text) ?? 5,
        longBreakMinutes: int.tryParse(_long.text) ?? 15,
        longBreakEvery: int.tryParse(_every.text) ?? 4,
        totalSets: int.tryParse(_sets.text) ?? 4,
        steps: steps,
      );
      await context.read<PomodoroController>().savePlan(plan);
      if (mounted) Navigator.pop(context);
    } on AppException catch (error) {
      setState(() => _error = error.message);
    } catch (error) {
      setState(() => _error = 'Plan kaydedilemedi: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.96,
        minChildSize: 0.55,
        builder: (context, scrollController) {
          return Form(
            key: _formKey,
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.plan == null ? 'Yeni plan' : 'Planı düzenle',
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  maxLength: 100,
                  decoration: const InputDecoration(
                    labelText: 'Plan adı',
                    counterText: '',
                  ),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    if (text.length < 2) return 'En az 2 karakter girin.';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'standard',
                      label: Text('Standart'),
                      icon: Icon(Icons.sync),
                    ),
                    ButtonSegment(
                      value: 'custom',
                      label: Text('Adım adım'),
                      icon: Icon(Icons.list_alt),
                    ),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (values) =>
                      setState(() => _mode = values.first),
                ),
                const SizedBox(height: 18),
                if (_mode == 'standard')
                  _standardFields(theme)
                else
                  _customFields(theme),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _auto,
                  onChanged: (value) => setState(() => _auto = value),
                  title: const Text('Otomatik sonraki adıma geç'),
                  subtitle: const Text(
                    'Adım bitince sıradaki adım kendiliğinden başlar.',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _default,
                  onChanged: widget.plan?.isDefault == true
                      ? null
                      : (value) => setState(() => _default = value),
                  title: const Text('Varsayılan plan'),
                  subtitle: Text(
                    widget.plan?.isDefault == true
                        ? 'En az bir varsayılan plan kalmalıdır.'
                        : 'Zamanlayıcıda bu plan ön seçili gelir.',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: theme.colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: const Text('Planı kaydet'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _standardFields(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _numberField(_work, 'Çalışma (dk)', 1, 180)),
            const SizedBox(width: 10),
            Expanded(child: _numberField(_short, 'Kısa ara (dk)', 1, 60)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _numberField(_long, 'Uzun ara (dk)', 1, 120)),
            const SizedBox(width: 10),
            Expanded(
              child: _numberField(_every, 'Kaç sette bir uzun ara', 1, 20),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _numberField(_sets, 'Toplam set', 1, 20),
      ],
    );
  }

  Widget _customFields(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Adım adım plan', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'Her satıra çalışma veya ara ekle; süreleri ayrı ayrı belirle. Örn. 5 dk çalışma → 5 dk ara → 10 dk çalışma.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton.icon(
              onPressed: () {
                _addStep(StepType.work, '25');
                _addStep(StepType.shortBreak, '5');
              },
              icon: const Icon(Icons.playlist_add, size: 18),
              label: const Text('Çalışma + ara'),
            ),
            TextButton.icon(
              onPressed: () => _addStep(StepType.work, '5'),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Adım ekle'),
            ),
          ],
        ),
        ..._drafts.asMap().entries.map((entry) {
          final index = entry.key;
          final draft = entry.value;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                SizedBox(
                  width: 24,
                  child: Text(
                    '${index + 1}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall,
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 3,
                  child: DropdownButtonFormField<String>(
                    initialValue: draft.type,
                    isDense: true,
                    decoration: const InputDecoration(labelText: 'Adım'),
                    items: const [
                      DropdownMenuItem(
                        value: StepType.work,
                        child: Text('Çalışma'),
                      ),
                      DropdownMenuItem(
                        value: StepType.shortBreak,
                        child: Text('Kısa ara'),
                      ),
                      DropdownMenuItem(
                        value: StepType.longBreak,
                        child: Text('Uzun ara'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          draft.type = value;
                          draft.minutes.text = value == StepType.work
                              ? '25'
                              : '5';
                        });
                      }
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    controller: draft.minutes,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Süre (dk)'),
                    validator: (value) {
                      final number = int.tryParse(value ?? '');
                      final max = draft.type == StepType.work ? 180 : 120;
                      if (number == null || number < 1 || number > max) {
                        return '1-$max';
                      }
                      return null;
                    },
                  ),
                ),
                IconButton(
                  onPressed: _drafts.length <= 1
                      ? null
                      : () => _removeStep(index),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _numberField(
    TextEditingController controller,
    String label,
    int min,
    int max,
  ) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        final number = int.tryParse(value ?? '');
        if (number == null || number < min || number > max) return '$min-$max';
        return null;
      },
    );
  }
}

class _StepDraft {
  _StepDraft({required this.type, required String minutes})
    : minutes = TextEditingController(text: minutes);

  String type;
  final TextEditingController minutes;

  void dispose() => minutes.dispose();
}
