# Pomowork Mobile

Pomowork, Android için tamamen yerel çalışan bir Pomodoro ve satranç reytingi takip uygulamasıdır. PHP/MariaDB sunucusu, hesap, giriş veya internet bağlantısı gerektirmez. Tüm veriler cihazdaki SQLite veritabanında tutulur.

- Paket adı: `com.pomowork.app`
- Görünen ad: **Pomowork**
- Platform: Android
- Dil: Türkçe
- Flutter: 3.50.2 / Dart 3.14
- Sürüm: 1.0.0+1

## Özellikler

- **Yerel profil:** İlk açılışta ad ve isteğe bağlı başlangıç satranç reytingi. Şifre, e-posta veya sunucu hesabı yok.
- **Planlar:** Standart (çalışma/kısa ara/uzun ara/set sayısı) veya adım adım özel planlar. Varsayılan plan, otomatik geçiş, düzenleme ve silme.
- **Timestamp tabanlı zamanlayıcı:** Süre bitişleri cihaz saatinden hesaplanır; uygulama arka plana alınsa veya kapatılsa bile açılışta oturum yeniden hesaplanır. Aynı anda yalnızca bir açık oturum olabilir.
- **Oturum akışı:** Duraklat, devam et, adımı atla, erken bitir. Otomatik geçiş açıksa sıradaki adım kendiliğinden başlar; kapalıysa adım sonunda bekler.
- **Hareketsizlik koruması:** Ön planda 5 dakikadan uzun süre ilerlemeyen oturum son görülme anında duraklatılır. Arka plandaki oturum süresi devam eder; 12 saatten uzun ulaşılamayan oturum yarıda kalmış sayılır.
- **Geçmiş:** Tarih aralığı ve etiket filtresi, adım/adım süreleri, satranç kayıtları, not düzenleme ve kayıt silme.
- **İstatistikler:** Bugün/hafta/ay/tüm zamanlar, son 14 gün grafiği, saat dağılımı, etiket dağılımı, gün serisi ve en uzun seri. Grafikler ek paket kullanmadan `CustomPainter` ile çizilir.
- **CSV dışa aktarma:** Filtrelenmiş geçmişi `;` ayraçlı UTF-8 BOM'lu CSV olarak Android paylaşım sayfasından gönderir.
- **Satranç reytingi:** Başlangıç reytingi ilk maçtan önce bir kez girilir. Her tamamlanan mola için maç sonucu + mod (1/3/5/10 dk) + reyting değişimi kaydedilebilir; “Oynamadım” seçeneği vardır. Ayrıca **Satranç → + Maç ekle** ile oturum dışı maç kaydedilir. Reyting her maçta değişim kadar güncellenir.
- **Bildirim ve ses:** Uygulama arka plandayken adım bitişi için yerel bildirim planlanır; ön planda paket içi `chime.wav` çalınır. Bildirim izni ve kesin alarm izni ilk oturumda istenir.
- **Tema:** Sistem/açık/koyu tema.

## Ekran görüntüleri

| Onboarding | Zamanlayıcı |
| --- | --- |
| ![Onboarding](docs/screenshots/onboarding.png) | ![Zamanlayıcı](docs/screenshots/timer.png) |

| Planlar | Satranç |
| --- | --- |
| ![Planlar](docs/screenshots/plans.png) | ![Satranç](docs/screenshots/chess.png) |

| Ana ekran |
| --- |
| ![Ana ekran](docs/screenshots/home.png) |

## Ekranlar

| Sekme | İçerik |
| --- | --- |
| Zamanlayıcı | Yeni oturum formu, plan seçimi, geri sayım halkası, adım akışı, oturum kontrolleri |
| Geçmiş | Tarih/etiket filtresi, oturum kartları, CSV paylaşımı |
| İstatistik | Dönem toplamları, günlük ve saatlik grafikler, etiket dağılımı, seri |
| Planlar | Plan kartları, başlatma, düzenleme, varsayılan yapma, silme |
| Satranç | Üst çubuktaki reyting düğmesi: reyting, bekleyen molalar, maç geçmişi, oturum dışı maç |

## Veri modeli

SQLite şeması `lib/data/app_database.dart` içinde oluşturulur. Başlıca tablolar:

- `settings`: tek satırlık yerel profil, tema ve satranç reytingi.
- `plans`, `plan_steps`: plan tanımı ve sıralı adımlar.
- `sessions`: oturum özeti, durum, açık oturum işareti (`open_marker`), toplamlar, `backgrounded_at`.
- `session_steps`: adım anlık görüntüsü, planlanan/gerçek süre, `elapsed_ms`, `resumed_at`, mola satranç reddi.
- `session_pauses`: manuel, adım sonu ve hareketsizlik duraklamaları.
- `chess_entries`: mola veya oturum dışı maç; reyting öncesi/sonrası ve işaretli değişim.

Önemli kurallar:

- Tüm zamanlar epoch milisaniye olarak saklanır; gösterim cihazın yerel saatine çevrilir.
- `sessions(open_marker) WHERE open_marker = 1` kısmi benzersiz indeksi aynı anda iki açık oturumu engeller.
- `chess_entries(session_step_id) WHERE session_step_id IS NOT NULL` bir molaya birden fazla kayıt eklenmesini engeller.
- Bir mola yalnızca tamamlandıktan sonra satranç kaydına açılır; reddedilen mola sonradan kaydedilemez.
- Oturum silinince adımları, duraklamaları ve o oturuma bağlı satranç kayıtları cascade ile silinir. Oturum dışı maçlar korunur.

## Mimari

```
lib/
  main.dart                     Uygulama açılışi, SQLite ve servisler
  app.dart                      MaterialApp, tema, yerelleştirme, yaşam döngüsü
  core/
    app_theme.dart              Açık/koyu tema
    formatting.dart             Türkçe tarih/süre biçimleme
  data/
    app_database.dart           SQLite şeması ve migration
    models.dart                 Plan, oturum, adım, satranç, istatistik modelleri
    pomodoro_repository.dart    Zamanlayıcı motoru, geçmiş, istatistik, CSV verisi
  services/
    notification_service.dart   Yerel bildirim ve kesin alarm
    audio_service.dart          Paket içi bitiş sesi
    csv_service.dart            CSV üretimi ve paylaşımı
  state/
    pomodoro_controller.dart    UI durumu, periyodik senkronizasyon, yaşam döngüsü
  screens/                      Onboarding, zamanlayıcı, planlar, geçmiş, istatistik
  widgets/                      Halka, grafikler, satranç ve ayar sayfaları
test/
  repository_test.dart          SQLite/zamanlayıcı/satranç/CSV testleri
```

Zamanlayıcı motoru repository katmanındadır; UI yalnızca `PomodoroController` üzerinden çağrı yapar. Saat enjekte edilebilir (`DateTime Function()`), böylece testlerde sanal zaman kullanılır.

## Kurulum ve çalıştırma

Gereksinimler:

- Flutter 3.50+ (`flutter doctor` ile Android toolchain doğrulanmalı)
- Android SDK (platform 37, build-tools 36+)
- Java 17+
- Android emülatör veya USB hata ayıklaması açık cihaz

```powershell
cd D:\VsCodeDocumenteries\PomoworkMobile
flutter pub get
flutter analyze
flutter test
flutter run
```

## APK üretimi

```powershell
cd D:\VsCodeDocumenteries\PomoworkMobile
flutter build apk --release
```

Çıktı:

```
build\app\outputs\flutter-apk\app-release.apk
```

Bu proje kişisel kullanım için release derlemesini hâlâ debug anahtarıyla imzalar (`android/app/build.gradle.kts`). Google Play'e yüklemeden önce kendi keystore'unuzu oluşturup `signingConfigs.release` tanımlayın ve `key.properties` dosyasını repoya eklemeyin.

## Bildirimler

- `POST_NOTIFICATIONS` (Android 13+)
- `SCHEDULE_EXACT_ALARM` (isteğe bağlı kesin zamanlama; izin verilmezse inexact moda düşer)
- `RECEIVE_BOOT_COMPLETED` (cihaz yeniden başladığında planlanan bildirimler)
- `VIBRATE`

İlk oturumda yalnızca bildirim izni istenir. Kesin alarm izni isteğe bağlıdır ve **Ayarlar → Bildirim ve alarm izni** üzerinden açılır. İzin verilmezse bildirimler Android'in inexact zamanlama moduna düşer; çalışma akışı bozulmaz, yalnızca bildirim birkaç dakika gecikebilir. Pil optimizasyonu agresif olan üretici ROM'larında (Xiaomi, Huawei, Samsung vb.) arka plan bildirimi gecikebilir; Pomowork için pil kısıtlamasını kaldırmanız gerekebilir.

## Veri ve gizlilik

- Veriler yalnızca cihazda: `/data/data/com.pomowork.app/databases/pomowork.db`.
- Sunucu, analytics, reklam veya internet izni yoktur.
- Uygulama kaldırılınca veritabanı da silinir. Yedek için **Geçmiş → CSV paylaş** kullanılabilir.
- CSV dosyası kullanıcı seçtiği uygulamaya gönderilir; Pomowork bu dosyayı kendisi yüklemez.

## Tasarım kararları

- **Giriş yok:** Tek kullanıcılı yerel uygulama olduğu için kullanıcı adı/şifre yerine onboarding’de yerel profil adı alınır. Web sürümündeki oturum/CSRF katmanı bu uygulamada yoktur; SQLite erişimi uygulama sandbox’ı ile sınırlıdır.
- **Arka plan davranışı:** Uygulama arka plana alındığında `backgrounded_at` işaretlenir; dönüşte süre akışı kesintisiz hesaplanır. Yalnızca gerçekten askıda kalan ön plan oturumu 5 dakika sonra son görülme anında duraklatılır.
- **Tek açık oturum:** Yeni oturum başlatmadan önce açık oturum kontrol edilir; veritabanındaki kısmi indeks bunu garanti eder.
- **Bildirim planlama:** Uygulama ön plandayken sistem bildirimi planlanmaz; halka ve ses kullanılır. Arka plana geçerken mevcut adımın bitişine bildirim kurulur, dönüşte iptal edilir.
- **Grafikler:** Harici CDN veya grafik paketi yok; `CustomPainter` ile çizilir.

## Testler

```powershell
flutter test
```

Kapsam:

- Varsayılan plan ve ayarların oluşması
- Oturum başlatma, duraklatma, devam etme
- Otomatik/manüel adım geçişi
- Hareketsizlik ve 12 saat abandon davranışı
- Arka planda süre devamlılığı
- Erken bitirme ve kısmi süre
- Tam oturum toplamları, istatistikler, etiket dağılımı
- Satranç başlangıç reytingi, mola kaydı, manuel maç, reddetme ve tekrar kayıt engeli
- Plan doğrulama/varsayılan plan
- Geçmiş filtresi ve CSV çıktısı
- Ad/tema ayarları

Son doğrulama: `flutter analyze` temiz, `flutter test` 17/17 başarılı, `app-release.apk` (54,2 MB) üretildi ve Android 37 emülatörüne kurulup onboarding, oturum başlatma, plan kaydetme, geçmiş/istatistik ve satranç reytingi akışları elle doğrulandı.

## Bilinen sınırlamalar

- Bulut senkronizasyonu, çoklu cihaz ve kullanıcı hesapları yoktur.
- Android dışı platformlar yapılandırılmamıştır.
- CSV içe aktarma yoktur; yalnızca dışa aktarma vardır.
- Bildirimlerin kesinliği Android pil politikalarına ve üretici ROM ayarlarına bağlıdır.
- Release APK geliştirme anahtarıyla imzalanmıştır; mağaza dağıtımı için kendi anahtarınızı kullanın.

## Lisans

Kişisel proje. Ticari dağıtım öncesi lisans ve marka kullanımı gözden geçirilmelidir.
