import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../state/pomodoro_controller.dart';
import '../widgets/chess_overview_sheet.dart';
import '../widgets/settings_sheet.dart';
import 'history_screen.dart';
import 'plans_screen.dart';
import 'stats_screen.dart';
import 'timer_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.controller});

  final PomodoroController controller;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;
  int _historyToken = 0;
  int _statsToken = 0;
  bool _chessDialogOpen = false;

  static const _titles = ['Zamanlayıcı', 'Geçmiş', 'İstatistikler', 'Planlar'];
  static const _subtitles = ['Odak alanı', 'Kayıtlar', 'Görünüm', 'Şablonlar'];

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.controller.loadStats();
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    _maybeShowChessPrompt();
  }

  void _maybeShowChessPrompt() {
    if (!mounted || _chessDialogOpen) return;
    final prompt = widget.controller.chessPrompt;
    if (prompt == null) return;
    _chessDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await showChessMatchDialog(context, prompt: prompt);
      _chessDialogOpen = false;
      if (mounted && widget.controller.chessPrompt?.stepId == prompt.stepId) {
        widget.controller.dismissChessPrompt();
      }
    });
  }

  void _selectTab(int index) {
    setState(() {
      _index = index;
      if (index == 1) _historyToken++;
      if (index == 2) _statsToken++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 18,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _subtitles[_index].toUpperCase(),
              style: TextStyle(
                fontSize: 9,
                letterSpacing: 1.8,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _titles[_index],
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
          ],
        ),
        actions: [
          _ChessRatingButton(controller: controller),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Ayarlar',
            onPressed: () => showSettingsSheet(context),
            icon: const Icon(Icons.settings_outlined),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          TimerScreen(onOpenPlans: () => _selectTab(3)),
          HistoryScreen(refreshToken: _historyToken),
          StatsScreen(refreshToken: _statsToken),
          PlansScreen(onStarted: () => _selectTab(0)),
        ],
      ),
      bottomNavigationBar: ColoredBox(
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          top: false,
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _selectTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.timer_outlined),
                selectedIcon: Icon(Icons.timer),
                label: 'Zamanlayıcı',
              ),
              NavigationDestination(
                icon: Icon(Icons.history),
                selectedIcon: Icon(Icons.history_toggle_off),
                label: 'Geçmiş',
              ),
              NavigationDestination(
                icon: Icon(Icons.query_stats_outlined),
                selectedIcon: Icon(Icons.query_stats),
                label: 'İstatistik',
              ),
              NavigationDestination(
                icon: Icon(Icons.list_alt_outlined),
                selectedIcon: Icon(Icons.list_alt),
                label: 'Planlar',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChessRatingButton extends StatelessWidget {
  const _ChessRatingButton({required this.controller});

  final PomodoroController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final chess = controller.chess;
        final rating = chess?.rating;
        final pending = chess?.pendingCount ?? 0;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(13),
              onTap: () => showChessOverviewSheet(context),
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary
                      .withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.primary
                        .withValues(alpha: 0.24),
                  ),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          '♞',
                          style: TextStyle(
                            fontSize: 18,
                            height: 1,
                            color: AppTheme.coral,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'SATRANÇ',
                              style: TextStyle(
                                fontSize: 7,
                                height: 1.1,
                                letterSpacing: 0.8,
                                fontWeight: FontWeight.w800,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                            Text(
                              rating?.toString() ?? 'Ekle',
                              style: const TextStyle(
                                fontSize: 11.5,
                                height: 1.15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (pending > 0)
                      Positioned(
                        top: -8,
                        right: -8,
                        child: Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: Colors.amber.shade700,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
