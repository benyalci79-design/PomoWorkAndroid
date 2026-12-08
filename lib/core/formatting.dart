String twoDigits(int value) => value.toString().padLeft(2, '0');

String formatDate(DateTime date) {
  final local = date.toLocal();
  return '${twoDigits(local.day)}.${twoDigits(local.month)}.${local.year}';
}

String formatTime(DateTime date) {
  final local = date.toLocal();
  return '${twoDigits(local.hour)}.${twoDigits(local.minute)}';
}

String formatDateTime(DateTime date) =>
    '${formatDate(date)} ${formatTime(date)}';

String formatDateLong(DateTime date) {
  const months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];
  const weekdays = [
    'Pazartesi',
    'Salı',
    'Çarşamba',
    'Perşembe',
    'Cuma',
    'Cumartesi',
    'Pazar',
  ];
  final local = date.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}, ${weekdays[local.weekday - 1]}';
}

String formatDuration(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  if (total == 0) return '0 dk';
  if (total < 60) return '<1 dk';
  final minutes = (total / 60).round();
  if (minutes < 60) return '$minutes dk';
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  return rest == 0 ? '$hours sa' : '$hours sa $rest dk';
}

String formatStepMinutes(int seconds) {
  final total = seconds < 0 ? 0 : seconds;
  if (total == 0) return '0 dk';
  if (total < 60) return '<1 dk';
  return '${(total / 60).round()} dk';
}

String formatClockMs(int milliseconds) {
  final totalSeconds = (milliseconds / 1000).ceil().clamp(0, 359999);
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${twoDigits(minutes)}:${twoDigits(seconds)}';
  }
  return '${twoDigits(minutes)}:${twoDigits(seconds)}';
}

String formatSigned(int value) => value > 0 ? '+$value' : '$value';

String formatMinutesAxis(int seconds) {
  if (seconds >= 3600) {
    final hours = seconds / 3600;
    return '${hours >= 10 ? hours.round() : (hours * 10).round() / 10} sa';
  }
  return '${(seconds / 60).round()} dk';
}

bool isSameDay(DateTime a, DateTime b) {
  final localA = a.toLocal();
  final localB = b.toLocal();
  return localA.year == localB.year &&
      localA.month == localB.month &&
      localA.day == localB.day;
}

DateTime dayStart(DateTime value) {
  final local = value.toLocal();
  return DateTime(local.year, local.month, local.day);
}

String dateKey(DateTime value) {
  final local = value.toLocal();
  return '${local.year}-${twoDigits(local.month)}-${twoDigits(local.day)}';
}

String stepTypeLabel(String type) {
  return switch (type) {
    'work' => 'Çalışma',
    'short_break' => 'Kısa ara',
    'long_break' => 'Uzun ara',
    _ => type,
  };
}

String stepTypeShort(String type) {
  return switch (type) {
    'work' => 'çalışma',
    'short_break' => 'ara',
    'long_break' => 'uzun ara',
    _ => type,
  };
}

String chessResultLabel(String result) {
  return switch (result) {
    'win' => 'Kazandı',
    'loss' => 'Kaybetti',
    _ => 'Beraberlik',
  };
}
