import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../core/formatting.dart';
import '../data/models.dart';

class CsvService {
  static const _header = [
    'Oturum No',
    'Tarih',
    'Başladı',
    'Bitti',
    'Durum',
    'Plan',
    'Etiket',
    'Not',
    'Adım',
    'Tür',
    'Planlanan (dk)',
    'Gerçekleşen (dk)',
    'Adım Başlangıcı',
    'Adım Bitişi',
    'Satranç Sonucu',
    'Satranç Modu',
    'Reyting Değişimi',
    'Reyting Sonrası',
  ];

  String build(List<WorkSession> sessions) {
    final buffer = StringBuffer('\uFEFF');
    buffer.writeln(_header.map(_escape).join(';'));
    for (final session in sessions) {
      final base = [
        session.id.toString(),
        formatDate(session.startedAt),
        formatTime(session.startedAt),
        session.endedAt == null ? '' : formatTime(session.endedAt!),
        session.displayStatus,
        session.planName,
        session.subject ?? '',
        session.note ?? '',
      ];
      if (session.steps.isEmpty) {
        buffer.writeln(
          [...base, '', '', '', '', '', '', '', '', ''].map(_escape).join(';'),
        );
        continue;
      }
      for (final step in session.steps) {
        final chess = step.chess;
        buffer.writeln(
          [
            ...base,
            (step.index + 1).toString(),
            step.label,
            ((step.plannedSeconds / 60).round()).toString(),
            ((step.actualSeconds / 60).round()).toString(),
            step.startedAt == null ? '' : formatDateTime(step.startedAt!),
            step.endedAt == null ? '' : formatDateTime(step.endedAt!),
            chess?.resultLabel ?? '',
            chess == null ? '' : '${chess.modeMinutes} dk',
            chess == null ? '' : formatSigned(chess.ratingDelta),
            chess?.ratingAfter.toString() ?? '',
          ].map(_escape).join(';'),
        );
      }
      for (var i = 0; i < session.pauses.length; i++) {
        final pause = session.pauses[i];
        buffer.writeln(
          [
            ...base,
            'D${i + 1}',
            'Duraklatma · ${_pauseReason(pause.reason)}',
            '',
            ((pause.durationSeconds / 60).round()).toString(),
            formatDateTime(pause.startedAt),
            pause.endedAt == null ? '' : formatDateTime(pause.endedAt!),
            '',
            '',
            '',
            '',
          ].map(_escape).join(';'),
        );
      }
    }
    return buffer.toString();
  }

  Future<void> share(List<WorkSession> sessions) async {
    final content = build(sessions);
    final fileName =
        'pomowork-gecmis-${DateTime.now().millisecondsSinceEpoch}.csv';
    await SharePlus.instance.share(
      ShareParams(
        title: 'Pomowork çalışma geçmişi',
        text: 'Pomowork CSV dışa aktarımı',
        files: [XFile.fromData(utf8.encode(content), mimeType: 'text/csv')],
        fileNameOverrides: [fileName],
      ),
    );
  }

  String _escape(String value) {
    var safe = value;
    if (safe.isNotEmpty && '=+-@\t\r'.contains(safe[0])) {
      safe = "'$safe";
    }
    if (safe.contains(';') ||
        safe.contains('"') ||
        safe.contains('\n') ||
        safe.contains('\r')) {
      safe = '"${safe.replaceAll('"', '""')}"';
    }
    return safe;
  }

  String _pauseReason(String reason) {
    return switch (reason) {
      'step_end' => 'Adım sonu beklemesi',
      'inactivity' => 'Hareketsizlik duraklatması',
      _ => 'Kullanıcı duraklatması',
    };
  }
}
