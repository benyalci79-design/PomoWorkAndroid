import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/formatting.dart';
import '../data/models.dart';
import '../state/pomodoro_controller.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.refreshToken});

  final int refreshToken;

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant StatsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await context.read<PomodoroController>().loadStats();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('İstatistikler yüklenemedi: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PomodoroController>();
    final stats = controller.stats;
    if (stats == null) {
      return const Center(child: CircularProgressIndicator());
    }
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Çalışma ritmin',
                  style: theme.textTheme.titleLarge?.copyWith(fontSize: 24),
                ),
              ),
              IconButton(
                tooltip: 'Yenile',
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _PeriodCard(
            title: 'Bugün',
            totals: stats.today,
            color: AppTheme.coral,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _PeriodCard(
                  title: 'Bu hafta',
                  totals: stats.week,
                  color: AppTheme.blue,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _PeriodCard(
                  title: 'Bu ay',
                  totals: stats.month,
                  color: AppTheme.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppTheme.coral.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    alignment: Alignment.center,
                    child: const Text('🔥', style: TextStyle(fontSize: 23)),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${stats.streakDays} günlük seri',
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          'En uzun seri: ${stats.longestStreak} gün · ${stats.activeDays} aktif gün',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Son 14 gün', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    'Günlük çalışma ve ara süreleri',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 220,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _DailyChartPainter(
                        stats.daily,
                        workColor: AppTheme.coral,
                        breakColor: AppTheme.blue,
                        textColor: theme.colorScheme.onSurfaceVariant,
                        gridColor: theme.dividerColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Saatlere göre çalışma',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text('Son 30 gün', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 190,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _HourlyChartPainter(
                        stats.hourly,
                        barColor: AppTheme.coral,
                        textColor: theme.colorScheme.onSurfaceVariant,
                        gridColor: theme.dividerColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Etikete göre dağılım',
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: 2),
                  Text('Son 30 gün', style: theme.textTheme.bodySmall),
                  const SizedBox(height: 14),
                  if (stats.labels.isEmpty)
                    Text(
                      'Henüz etiketli çalışma kaydı yok.',
                      style: theme.textTheme.bodySmall,
                    )
                  else
                    ..._buildLabels(stats.labels, theme),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Tüm zamanlar', style: theme.textTheme.bodySmall),
                        const SizedBox(height: 3),
                        Text(
                          formatDuration(stats.allTime.workSeconds),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.coral,
                          ),
                        ),
                        Text(
                          '${stats.allTime.sessions} oturum · ara ${formatDuration(stats.allTime.breakSeconds)}',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.insights_outlined,
                    size: 38,
                    color: AppTheme.coral,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Adımlar başladıkları güne ve saate atanır.',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  List<Widget> _buildLabels(List<LabelStat> labels, ThemeData theme) {
    final max = labels.fold<int>(
      1,
      (value, label) => math.max(value, label.workSeconds),
    );
    return labels.take(10).map((label) {
      final progress = label.workSeconds / max;
      return Padding(
        padding: const EdgeInsets.only(bottom: 11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  '${formatDuration(label.workSeconds)} · ${label.sessions} oturum',
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 10),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 7,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ],
        ),
      );
    }).toList();
  }
}

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({
    required this.title,
    required this.totals,
    required this.color,
  });

  final String title;
  final PeriodTotals totals;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: theme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                title.toUpperCase(),
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: 9,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            formatDuration(totals.workSeconds),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${formatDuration(totals.breakSeconds)} ara · ${totals.sessions} oturum',
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _DailyChartPainter extends CustomPainter {
  _DailyChartPainter(
    this.data, {
    required this.workColor,
    required this.breakColor,
    required this.textColor,
    required this.gridColor,
  });

  final List<DailyStat> data;
  final Color workColor;
  final Color breakColor;
  final Color textColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const left = 32.0;
    const right = 4.0;
    const top = 6.0;
    const bottom = 24.0;
    final plotWidth = size.width - left - right;
    final plotHeight = size.height - top - bottom;
    final maxSeconds = math.max(
      600,
      data.fold<int>(
        0,
        (value, item) =>
            math.max(value, math.max(item.workSeconds, item.breakSeconds)),
      ),
    );
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var tick = 0; tick <= 3; tick++) {
      final y = top + plotHeight - plotHeight * tick / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
      _text(
        canvas,
        formatMinutesAxis((maxSeconds * tick / 3).round()),
        Offset(0, y - 6),
        8.5,
        textColor,
      );
    }
    final group = plotWidth / data.length;
    final barWidth = math.min(7.0, group * 0.24);
    for (var i = 0; i < data.length; i++) {
      final item = data[i];
      final center = left + group * i + group / 2;
      final workHeight = plotHeight * item.workSeconds / maxSeconds;
      final breakHeight = plotHeight * item.breakSeconds / maxSeconds;
      if (workHeight > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              center - barWidth - 1,
              top + plotHeight - workHeight,
              barWidth,
              workHeight,
            ),
            const Radius.circular(2),
          ),
          Paint()..color = workColor,
        );
      }
      if (breakHeight > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              center + 1,
              top + plotHeight - breakHeight,
              barWidth,
              breakHeight,
            ),
            const Radius.circular(2),
          ),
          Paint()..color = breakColor,
        );
      }
      _text(
        canvas,
        '${item.date.day}',
        Offset(center - 6, size.height - 17),
        8.5,
        textColor,
      );
    }
  }

  void _text(
    Canvas canvas,
    String value,
    Offset offset,
    double size,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: color, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _DailyChartPainter oldDelegate) =>
      oldDelegate.data != data;
}

class _HourlyChartPainter extends CustomPainter {
  _HourlyChartPainter(
    this.data, {
    required this.barColor,
    required this.textColor,
    required this.gridColor,
  });

  final List<HourlyStat> data;
  final Color barColor;
  final Color textColor;
  final Color gridColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (data.isEmpty) return;
    const left = 32.0;
    const right = 4.0;
    const top = 6.0;
    const bottom = 24.0;
    final plotWidth = size.width - left - right;
    final plotHeight = size.height - top - bottom;
    final maxSeconds = math.max(
      600,
      data.fold<int>(0, (value, item) => math.max(value, item.workSeconds)),
    );
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var tick = 0; tick <= 3; tick++) {
      final y = top + plotHeight - plotHeight * tick / 3;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
      _text(
        canvas,
        formatMinutesAxis((maxSeconds * tick / 3).round()),
        Offset(0, y - 6),
        8.5,
        textColor,
      );
    }
    final group = plotWidth / 24;
    for (var i = 0; i < data.length; i++) {
      final item = data[i];
      final height = plotHeight * item.workSeconds / maxSeconds;
      final center = left + group * i + group / 2;
      if (height > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              center - group * 0.28,
              top + plotHeight - height,
              group * 0.56,
              height,
            ),
            const Radius.circular(2),
          ),
          Paint()..color = barColor,
        );
      }
      if (i % 3 == 0) {
        _text(
          canvas,
          twoDigits(i),
          Offset(center - 6, size.height - 17),
          8,
          textColor,
        );
      }
    }
  }

  void _text(
    Canvas canvas,
    String value,
    Offset offset,
    double size,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(color: color, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _HourlyChartPainter oldDelegate) =>
      oldDelegate.data != data;
}
