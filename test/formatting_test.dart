import 'package:flutter_test/flutter_test.dart';
import 'package:pomowork_mobile/core/formatting.dart';

void main() {
  test('süre ve geri sayım biçimlenir', () {
    expect(formatClockMs(25 * 60 * 1000), '25:00');
    expect(formatClockMs(9 * 60 * 1000 + 5000), '09:05');
    expect(formatClockMs(3723000), '1:02:03');
    expect(formatDuration(0), '0 dk');
    expect(formatDuration(30), '<1 dk');
    expect(formatDuration(25 * 60), '25 dk');
    expect(formatDuration(100 * 60), '1 sa 40 dk');
    expect(formatDuration(2 * 3600), '2 sa');
  });

  test('Türkçe tarih ve işaretli sayı biçimlenir', () {
    final date = DateTime(2026, 12, 8, 14, 5);
    expect(formatDate(date), '08.12.2026');
    expect(formatTime(date), '14.05');
    expect(formatDateLong(date), '8 Aralık 2026, Salı');
    expect(formatSigned(8), '+8');
    expect(formatSigned(-5), '-5');
    expect(formatSigned(0), '0');
  });

  test('adım ve satranç etiketleri Türkçedir', () {
    expect(stepTypeLabel('work'), 'Çalışma');
    expect(stepTypeLabel('short_break'), 'Kısa ara');
    expect(stepTypeLabel('long_break'), 'Uzun ara');
    expect(chessResultLabel('win'), 'Kazandı');
    expect(chessResultLabel('loss'), 'Kaybetti');
    expect(chessResultLabel('draw'), 'Beraberlik');
  });
}
