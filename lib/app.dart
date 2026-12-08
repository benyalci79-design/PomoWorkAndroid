import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding_screen.dart';
import 'state/pomodoro_controller.dart';

class PomoworkApp extends StatefulWidget {
  const PomoworkApp({super.key, required this.controller});

  final PomodoroController controller;

  @override
  State<PomoworkApp> createState() => _PomoworkAppState();
}

class _PomoworkAppState extends State<PomoworkApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.controller.onAppPaused();
    } else if (state == AppLifecycleState.resumed) {
      widget.controller.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Selector<
      PomodoroController,
      ({bool onboarding, ThemeMode themeMode})
    >(
      selector: (_, controller) => (
        onboarding: controller.needsOnboarding,
        themeMode: AppTheme.modeFromString(
          controller.settings?.themeMode ?? 'system',
        ),
      ),
      builder: (context, value, _) {
        final platformBrightness = MediaQuery.platformBrightnessOf(context);
        final brightness = switch (value.themeMode) {
          ThemeMode.dark => Brightness.dark,
          ThemeMode.light => Brightness.light,
          ThemeMode.system => platformBrightness,
        };
        final overlayStyle =
            (brightness == Brightness.dark
                    ? SystemUiOverlayStyle.light
                    : SystemUiOverlayStyle.dark)
                .copyWith(
                  statusBarColor: Colors.transparent,
                  systemNavigationBarColor: Colors.transparent,
                  systemNavigationBarIconBrightness:
                      brightness == Brightness.dark
                      ? Brightness.light
                      : Brightness.dark,
                );
        SystemChrome.setSystemUIOverlayStyle(overlayStyle);
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: MaterialApp(
            title: 'Pomowork',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: value.themeMode,
            locale: const Locale('tr', 'TR'),
            supportedLocales: const [Locale('tr', 'TR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: value.onboarding
                ? const OnboardingScreen()
                : HomeShell(controller: widget.controller),
          ),
        );
      },
    );
  }
}

class SetupErrorApp extends StatelessWidget {
  const SetupErrorApp({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: Scaffold(
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline,
                    size: 52,
                    color: AppTheme.coral,
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Pomowork açılamadı',
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: 22),
                  const Text(
                    'Uygulamayı kapatıp yeniden açın. Sorun sürerse README’deki kurulum adımlarını kontrol edin.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
