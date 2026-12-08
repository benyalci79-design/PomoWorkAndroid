import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/app_database.dart';
import 'data/pomodoro_repository.dart';
import 'services/audio_service.dart';
import 'services/notification_service.dart';
import 'state/pomodoro_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final database = AppDatabase();
  final repository = PomodoroRepository(database);
  final audio = AudioService();
  final notifications = NotificationService();
  final controller = PomodoroController(
    repository: repository,
    notifications: notifications,
    audio: audio,
  );

  try {
    await controller.initialize();
    runApp(
      ChangeNotifierProvider<PomodoroController>.value(
        value: controller,
        child: PomoworkApp(controller: controller),
      ),
    );
  } catch (error, stackTrace) {
    debugPrint('Pomowork başlatma hatası: $error\n$stackTrace');
    runApp(SetupErrorApp(message: error.toString()));
  }
}
