# MedStock — Flutter tətbiqi

Tibbi nümayəndə və menecerlərin istifadə etdiyi mobil + web tətbiq: stok/satış/resept
baxışı, satış və resept qeydləri, əks qeydlər, aylıq hesabat, qrafiklər, menecerin
təsdiqi, stok tələbləri və bildirişlər.

- Server (FastAPI): <https://github.com/tunariooo21/medstock-api>
- Tətbiq (bu repo): <https://github.com/tunariooo21/medstock-app>
- Canlı API: <https://medstock-api-crkz.onrender.com> (`/docs`, `/admin`, `/health`)
- Canlı web tətbiq (GitHub Pages): <https://tunariooo21.github.io/medstock-app/>
- Android APK (son buraxılış): <https://github.com/tunariooo21/medstock-app/releases/latest/download/MedStock.apk>

Tətbiq bazaya birbaşa qoşulmur, yalnız HTTPS/JSON API ilə danışır.

## Versiya və uyğunluq

- Cari buraxılış: **tətbiq v1.1.2** (git tag `v1.1.2`; `pubspec.yaml`: `1.1.2+4`)
- Uyğun server: **API v1.1.2** (git tag `v1.1.2`) — <https://github.com/tunariooo21/medstock-api>
- **Tətbiq v1.1.2 ↔ API v1.1.2** birlikdə işləyir. Köhnə tətbiq v1.1.1 bu API ilə əsas funksiyalar üzrə işləyir, lakin "Ümumi göstəricilər" kartı, işçilər qrafikində fərqli rənglər, 3 dəqiqəlik giriş bloku mesajı və hesabat şərhinin bildiriş kimi görünməsi üçün tətbiqi də v1.1.2-yə yeniləyin.
- APK: GitHub Release `v1.1.2` → <https://github.com/tunariooo21/medstock-app/releases/latest/download/MedStock.apk>
- Layihənin ümumi təsviri: <https://github.com/tunariooo21/medstock> (orada yalnız README qalıb)

## Tələblər

- Flutter stable (sınaqdan keçib: 3.50.0, Dart 3.14.0)
- Android build üçün: Android SDK + JDK (Android Studio)
- İşlək MedStock API (yerli və ya Render ünvanında)

## API ünvanı

Server ünvanı bir yerdə — `lib/api_config.dart` faylında bir sətirdədir və
`--dart-define=API_URL=...` ilə verilir:

```dart
const String baseUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://127.0.0.1:8000',
);
```

| Mühit | Nümunə |
|---|---|
| Windows/Web (server eyni kompüterdə) | `flutter run` (default `http://127.0.0.1:8000`) |
| Android emulator | `--dart-define=API_URL=http://10.0.2.2:8000` |
| Real telefon (eyni Wi-Fi) | `--dart-define=API_URL=http://192.168.1.10:8000` |
| Canlı server | `--dart-define=API_URL=https://medstock-api-crkz.onrender.com` |

## Quraşdırma və build

```powershell
flutter pub get

# Android APK (canlı API ilə)
flutter build apk --release --dart-define=API_URL=https://medstock-api-crkz.onrender.com

# Web (GitHub Pages üçün alt yol ilə)
flutter build web --release --base-href=/medstock-app/ --dart-define=API_URL=https://medstock-api-crkz.onrender.com

# İnkişaf üçün işə salma
flutter run --dart-define=API_URL=http://10.0.2.2:8000
```

APK nəticəsi: `build/app/outputs/flutter-apk/app-release.apk`.

> **Windows-da yol problemi:** Layihə yolu `ə` kimi qeyri-ASCII hərf olan qovluqda
> (`Sənədlər\...`) olarsa Android build dayanır. ASCII yoldan istifadə edin
> (məs. `C:\Users\<istifadəçi>\MedStock\medstock_app`).

> **İmza açarları və sirlər repoya daxil edilmir.** `*.jks`, `*.keystore`,
> `key.properties`, `.env*` və `local.properties` `.gitignore`-dadır.

## Yoxlama

```powershell
flutter analyze   # yalnız Flutter 3.50-nin material_ui 'info' xəbərdarlıqları ola bilər (error yoxdur)
flutter test      # 41 test: admin_refresh (N3), localization_theme, stock_request, state_n4 (N4), v112_fixes (v1.1.2)
```

Bu yoxlamalar `.github/workflows/flutter.yml` vasitəsilə hər push/PR-də avtomatik də işləyir.

## Yüklənmə, boşluq, xəta və oflayn hallar (N4)

- `lib/widgets/state_widgets.dart` — `AsyncGorunus`: “Yüklənir…” spinner, 5 saniyədən sonra
  “Server oyanır, bir az gözləyin…” zolağı, “Boşdur” (`BosHal`), xəta + “Yenidən cəhd et”.
  Şəbəkə xətasından sonra bağlantı bərpa olunanda məlumat avtomatik yenidən yüklənir.
- `lib/internet_veziyyeti.dart` — qlobal oflayn siqnalı (`InternetVeziyyeti.oflayn`);
  `lib/main.dart` onu ekranın ən yuxarısında “İnternet bağlantısı yoxdur” zolağı kimi göstərir.
- `lib/api_client.dart`, `lib/auth_service.dart` — şəbəkə xətaları oflayn sayılır;
  5xx, 422 və naməlum texniki xətalar ümumi yerli mətnlə göstərilir (status kodu, stack trace
  və s. istifadəçiyə çıxmır). Backend `detail` mətni yalnız `L10n.bilinir` siyahısındadırsa göstərilir.

## v1.1.2 dəyişiklikləri: rənglər, göstəricilər, giriş və bildiriş

- **İşçilər qrafiki (menecer → Hesabatlar):** "İşçilər üzrə" zolaqlarının hər biri artıq
  fərqli rəngdədir (`AppTheme.dermanRengi(i)`); "Regionlar üzrə" sütunları da fərqli
  rənglərlə göstərilir.
- **Giriş bloku (N1):** 5 səhv paroldan sonra giriş ekranında
  "Çox giriş cəhdi, zəhmət olmasa 3 dəqiqə gözləyin" mesajı göstərilir (az/en/ru).
- **Giriş ekranı və internet mesajı:** şəbəkə/CORS xətası zamanı bir dəfə avtomatik
  təkrar yoxlanılır və səhvən "İnternet bağlantısı yoxdur" demir; "Serverlə əlaqə
  qurulmadı" və ya "Server oyanır, bir az gözləyin…" göstərilir. Giriş uğurlu olduqda
  oflayn siqnalı sıfırlanır. Backend də GitHub Pages origin-inə CORS icazəsi verir.
- **"Ümumi göstəricilər" kartı:** dərman kartları (cəmi say + keçən aya nisbətən faiz
  dəyişməsi oxu) qrafiklər ekranından çıxarılıb nümayəndənin ana səhifəsinin **ən altına**
  köçürülüb (`lib/widgets/umumi_gostericiler.dart`, `AnaServisi.yukle` `/reports/summary`
  çağırır); nümayəndənin qrafiklər ekranında artıq göstərilmir. Menecer ana səhifəsində
  bu kart yoxdur, menecerin qrafiklər ekranında isə qalır.
- **Menecerin "İşçilər" siyahısı:** göndərilmiş hesabatın sağındakı "517 Resept" sayı
  artıq göstərilmir (status nişanı qalır).
- **Hesabatın geri qaytarılması bildirişi:** menecerin şərhi nümayəndəyə **bildiriş**
  kimi düşür (Bildirişlər → "Hesabat · <ay>" / "Menecerin şərhi: ..."); nümayəndənin
  hesabat ekranından və menecerin işçi detallarından "Menecerin şərhi / Sənin şərhin"
  blokları çıxarılıb. Şərh yalnız bildirişdə göstərilir.

## v1.1.1 dəyişiklikləri: rənglər, tarixçə və məlumatlar

- **Dərman rəngləri (`lib/theme/app_theme.dart`):** `AppTheme.dermanRengi(sira)` artıq
  palette (6 rəng) dövr etmir; 12 dərmana qədər sabit fərqli rənglər, ondan sonrası üçün
  qızıl bucaqla (`137.508°`) ayrılan unikal çalar qaytarır. Server `sira`-nı aktiv
  dərmanlar üzrə ardıcıl verir, ona görə iki fərqli dərman eyni rəngdə görünmür.
- **Tarixçə təcridi:** nümayəndə tarixçədə yalnız öz qeydlərini və ümumi daxilolmaları
  görür; eyni regiondakı başqa nümayəndənin adı/fəaliyyəti görünmür. Excel ixracı region
  üzrə bütün satışları göstərir (ad yoxdur) və izah mətni buna uyğun dəqiqləşdirildi
  (`satis_excel_izah`, az/en/ru).
- **Canlı baza:** 6 real istifadəçi qalıb, müvəqqəti test hesabları silinib; sentyabr–dekabr
  2026 hərəkət/reseptlər yenidən qurulub, bütün nümayəndə hesabatları `qaralama`
  statusundadır (heç biri göndərilməyib).

## Dillər (ARB)

- Bütün mətnlər `lib/l10n/` qovluğundadır: `app_az.arb` (mənbə / susmaya görə dil),
  `app_en.arb`, `app_ru.arb`.
- Susmaya görə dil həmişə **Azərbaycanca**-dır (`az`); telefonun dili nə olursa olsun
  tətbiq az dilində açılır. İstifadəçi sonradan Parametrlərdən rus/ingilis seçə bilər.
- Yeni dil əlavə etmək üçün `lib/l10n/app_<dil>.arb` faylını yaratmaq kifayətdir
  (mövcud açarların tərcümələri ilə), sonra `Dil` enumuna və `supportedLocales`-ə
  həmin kodu əlavə edin.
- ARB fayllarını dəyişdikdən sonra Dart sabitlərini yeniləyin:

```powershell
dart run tool/arb_gen.dart   # lib/arb_data.g.dart faylını yaradır
```

- `lib/l10n.dart` sinxron `t('açar')` / `t('Azərbaycanca mətn')`, `ayAdi()`,
  `L10n.qisaAyAdi()` funksiyalarını saxlayır.
- Tarix formatı: `gg.aa.iiii` (`27.10.2026`), tarix seçici və rəqəm formatı aktiv
  dilə uyğundur (`lib/format.dart`, `intl`).

## Struktur (lib/)

| Fayl/qovluq | Nədir |
|---|---|
| `main.dart`, `home_shell.dart` | Giriş nöqtəsi (`az` locale default), rol üzrə alt naviqasiya |
| `api_config.dart`, `api_client.dart`, `format.dart`, `internet_veziyyeti.dart` | API ünvanı, JWT/sorğu emalı (oflayn aşkarlanması daxil), tarix/rəqəm formatı |
| `widgets/state_widgets.dart` | N4: yüklənmə / server oyanır / boşdur / xəta + yenidən cəhd / oflayn zolaq komponentləri |
| `widgets/umumi_gostericiler.dart` | "Ümumi göstəricilər" kartı: dərman üzrə cəmi + faiz dəyişməsi (ana səhifə və qrafiklər) |
| `app_state.dart` | Dil və qaranlıq rejim vəziyyəti (`SharedPreferences`) |
| `auth_service.dart`, `login_screen.dart` | Yalnız giriş (qeydiyyat və şifrə bərpası yoxdur) |
| `l10n.dart`, `l10n/app_*.arb`, `arb_data.g.dart` | Çoxdilli mətnlər (ARB mənbəyi) |
| `theme/app_theme.dart` | Material 3 tema |
| `home_screen.dart`, `stock_screen.dart`, `entry_form.dart` | Ana səhifə, stok (bu həftə/bu ay/keçən ay/iki tarix), qeyd forması |
| `history_screen.dart`, `history_service.dart` | Qeyd tarixçəsi, əks etdirmə (səbəblə), audit, Excel ixracı |
| `report_screen.dart`, `charts_screen.dart` | Aylıq hesabat + qrafiklər (`fl_chart`; N5: stok kartları, qrafik və Excel eyni satış mənbəyindən) |
| `workers_screen.dart`, `manager_reports_screen.dart`, `returns_screen.dart`, `prices_screen.dart` | Menecer ekranları |
| `stock_request_screen.dart`, `stock_request_service.dart`, `notifications_screen.dart` | Stok tələbləri və bildirişlər |
| `profile_screen.dart`, `edit_profile_screen.dart`, `settings_screen.dart`, `info_screens.dart` | Profil, parametrlər, məlumat ekranları |
| `*_service.dart`, `*_models.dart` | API çağırışları və JSON modelləri |

## Rollar

- **Nümayəndə**: Ana səhifə · Stok · Hesabat · Profil
- **Menecer**: Ana səhifə · İşçilər · Hesabatlar · Profil
- **Admin**: hesabları, regionları, həkimləri, dərmanları və şifrələri yalnız admin
  yaradır/dəyişir (veb panel: `/admin`).

> İcazə əsasən serverdə yoxlanılır; ekranda düyməni gizlətmək təkbaşına kifayət deyil.
