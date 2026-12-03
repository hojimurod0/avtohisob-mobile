# 4-faza: Flutter mobil ilova (ildiz repo: `lib/`, `test/`, `android/`, `ios/` qisman)

> Asosiy hisobot: [`../TOLIQ-AUDIT-2026-12-03.md`](../TOLIQ-AUDIT-2026-12-03.md) — 10-bo'lim (Flutter Audit) va 6-bo'limning mobil qismi. Kuzatuv: [`HOLAT.md`](HOLAT.md).
> **Belgilar:** [F] fakt (fayl:qator), [T] taxmin, [?] tekshirilmagan. Qator raqamlari 2026-12-03 holatida; parallel `mobil-jonli-apk` sessiyasi `lib/` ni o'zgartirayotgan edi (masalan, `car_detail_screen.dart`, `car_photos_section.dart` — omborda rasm qo'shish olib tashlangan), shuning uchun raqamlar biroz siljishi mumkin.
> **Jonli tekshiruv:** audit boshida lokal backend `:4000` ga faqat GET + 1 egasi login POST (bitta solishtirish, 10.6). Audit oxirida backend va baza ishlamay qolgan — boshqa jonli tekshiruv yo'q. Ilova qurilmada ishga tushirilmadi; `flutter analyze`/`flutter test` — 5-fazada.
> **Qamrov:** 206 ta `.dart` fayl (≈27 600 qator, `.g.dart` siz), 56 test fayli (≈7 200 qator, ≈298 test). Ildiz repo'da oxirgi commit 2026-11-12, `lib/` da 134 ta commit qilinmagan o'zgarish (INV-01).

## Qisqa xulosa

- **Tarmoq qatlami puxta [F]:** 20 s timeout, 401 → bitta umumiy refresh (single-flight), refresh paytida tarmoq/5xx bo'lsa sessiya yopilmaydi, blok/obuna kodlarida darhol chiqish, GET'da 429 → `Retry-After` bo'yicha 3 martagacha qayta urinish, `TOO_MANY_RECORDS` da jim kesmaslik, release'da log yo'q (debug'da parol/token redaksiyasi), tokenlar `flutter_secure_storage` da, Android `cleartextTrafficPermitted=false`, iOS ATS yoqiq. To'lovda `Idempotency-Key` + javob kelmasa serverdan tekshirish; sotuvda kalit yo'q, lekin 409/tarmoq xatosida "shu mashina + shu xaridor" sotuvini topib muvaffaqiyat deb oladi (veb WEB-10 dan yaxshiroq).
- **Mobil ham "qalin klient" [F]:** barcha sotuv/to'lov/mashina har yangilanishda yuklanadi, qarz/jadval/kechikish/kassa/foyda telefonda hisoblanadi; backend `summary`, `/reports/*`, `/clients`, `/debtors`, `/sales/preview`, `/payments/:id/receipt` **umuman chaqirilmaydi** (vebdan farqli o'laroq ortiqcha `/reports/cash` so'rovi ham yo'q). Tannarx uchun v3 server maydonlari (`purchase_price`, `cost_total`) ishlatiladi — har mashinaga alohida so'rov ketmaydi.
- **Asosiy zaif joylar:** Hisobot ekranida "Ko'chadagi pul" avvalgi (legacy) nasiyalarni chiqaradi, "Kechikkan" esa qo'shadi — backend va Mijozlar bo'limidan farqli (MOB-01); bekor qilingan sotuv mobilda umuman ko'rinmaydi, bekor qilingan to'lov faqat vaqtincha ko'rinadi, bekor qilish sababi so'ralmaydi (MOB-02, WEB-02 analogi); chiqishda xotiradagi holat va lokal eslatmalar tozalanmaydi (MOB-03); offline nusxa va pasport rasmlari shifrlanmagan, `allowBackup` default (MOB-04).
- **Foydalanuvchi qarorlariga mos [F]:** faqat dollar (valyuta kodi o'lik, MOB-11); mashina rasmi qo'shish UI'da yo'q (`canAdd: false`); mobilda avvalgi sotuv yo'q (`/sales/legacy` chaqirilmaydi, `POST /sales` da `is_legacy` maydoni yo'q — BL-04 ga mobil yo'li yo'q); xodim UI cheklovlari backend `@OwnerOnly` bilan mos.
- Yangi **Critical/High yo'q**. Medium: 3 (MOB-01…MOB-03); Low: 9; Info: 4.

---

## 10. Flutter Audit

### 10.1 Tuzilma va DI

- Feature-first Clean Architecture (1-fazadagi 5.5 tasdiqlandi): `domain` (entity, interfeys, use case, `logic/` sof funksiyalar) → `data` (Dio data source, `json_serializable` DTO, repository) → `presentation` (Bloc/Cubit, ekranlar) [F].
- DI: `get_it` (`core/di/injection.dart:83-174`) — core singleton, repo lazy singleton, use case factory; `AppScope` (`app/app_providers.dart:21-67`) use case'larni `RepositoryProvider.value` bilan beradi — natijada factory'lar amalda ilova bo'yi bitta nusxa (zararsiz) [F].
- Qoida buzilishi (ARX-07) saqlanib qolgan: `car_photos_section.dart:42,51,90,110` `sl<…>()` ni widget ichida chaqiradi [F].
- Global bloklar (`app/app.dart:33-51`): `AuthBloc`, `InventoryBloc`, `SalesBloc`, `NotificationsCubit`, `ReminderCubit`. Bloklar orasidagi aloqa — `DataChanges` broadcast stream (yozuvdan keyin faqat o'zgargan shartnoma/mashina qayta o'qiladi, M-1) [F].
- `clients` va `reports` featurelarida data qatlami yo'q — `SalesBloc`/`InventoryBloc` holatidan hisoblanadi [F].

### 10.2 Tarmoq: `ApiClient`, interceptorlar, refresh, 429, timeout

| Jihat | Holat | Dalil |
|---|---|---|
| Timeout | connect/receive/send 20 s; refresh Dio'da `sendTimeout` yo'q (Info) | `api_config.dart:7`; `api_client.dart:27-31`; `auth_interceptor.dart:373-381` |
| Konvert | `{success,data}` dan `data`; `success:false` → `ApiException` | `api_client.dart:149-157` |
| Xato xaritasi | 400/422 → `ValidationException` (details bilan), 401, 403 (`FORBIDDEN_FOR_STAFF` maxsus matn), 404, 409, 429 (o'zbekcha matn + `retryAfter`), ≥500 | `api_client.dart:167-216` |
| Token | har so'rovga `Bearer`, public yo'llarga (`login/register/refresh`) qo'shilmaydi | `auth_interceptor.dart:396-403` |
| 401 → refresh | bitta umumiy `_refreshing` Future; `400/401/403` → chiqish; tarmoq/5xx → sessiya saqlanadi, `connectionError` qaytadi; qayta yuborish bir marta (`auth_retried`) | `auth_interceptor.dart:405-468` |
| Darhol chiqish | `STAFF_BLOCKED`, `DEALERSHIP_BLOCKED`, `SUBSCRIPTION_EXPIRED` → tokenlar o'chadi, sabab login ekranida | `auth_interceptor.dart:409-414,473-486` |
| 429 | faqat GET, `Retry-After`/`x-ratelimit-reset`, ≤ 20 s kutish, 3 marta; uzoq blokda xato ko'rsatiladi | `api_client.dart:334-358` |
| Sahifalash | `getAll`: `limit=500`, `meta.total_pages`, 200 sahifadan oshsa `TOO_MANY_RECORDS` | `api_client.dart:86-119` |
| Offline | GET va `getAll` faqat **tarmoq xatosida** oxirgi javobni qaytaradi (5xx da emas — MOB-15) | `api_client.dart:48-61,86-97` |
| Log | faqat `kDebugMode`; parol/PIN/token kalitlari `***`, rasm baytlari yozilmaydi; pasport/JShShIR/telefon debug logida ochiq (faqat debug) | `api_client.dart:37-38,293-328` |
| Demo | `API_BASE_URL` bo'sh → `DemoAdapter` (ARX-09); Android release Gradle'da to'xtatiladi, iOS'da himoya yo'q | `injection.dart:91`; `api_config.dart:16-26`; `build.gradle.kts:32-54` |

Testlar: `test/core/api_client_test.dart` refresh, refresh 500, 429 matni, `TOO_MANY_RECORDS`, offline GET ni qamraydi [F].

### 10.3 Auth, sessiya, saqlash

- **Login:** `LoginScreen` → `AuthBloc._onLogin` → `Login` → `AuthRepositoryImpl.login` → `POST /auth/login` (`password` maydonida 4 xonali PIN — `auth_validation.dart:15-20`); tokenlar `TokenStorage` (Keystore), telefon/ism/rol/salon nomi `SharedPreferences` da (`auth_repository_impl.dart:36-65`). 429 da qolgan vaqt, `TOO_MANY_ATTEMPTS` da PIN bloki holati (`auth_bloc.dart:173-193`) [F].
- **Tiklash:** splashdan keyin token bo'lsa — saqlangan foydalanuvchi bilan darhol ish stoli, so'ng `GET /auth/me` bilan rol yangilanadi (`auth_bloc.dart:200-208`; `app.dart:157-164`) [F].
- **Chiqish:** `UnregisterPushDevice` (`DELETE /devices/:token`, faqat shu seansda ro'yxatdan o'tgan token bo'lsa) → `POST /auth/logout` (refresh token) → tokenlar va `OfflineCache` o'chiriladi (`logout.dart:11-18`; `auth_repository_impl.dart:76-87`). **Lekin** bloklar holati, repository xotira nusxalari, `IdRegistry`, lokal eslatmalar va pasport rasmlari qoladi (MOB-03, MOB-04) [F].
- **Parol almashtirish:** `PUT /auth/change-password`, javobdagi yangi tokenlar saqlanadi [F].
- **Rol:** noma'lum rol → `owner`; `AuthBloc` yo'q → `isOwner = true` (fail-open, MOB-07) [F].
- `_localLogin` (standart PIN `7777`) faqat `isRemoteEnabled=false` (testlar) — prod'da ishlamaydi, o'lik kod (MOB-11) [F].

### 10.4 Xodim (staff) UI cheklovlari ↔ backend `@OwnerOnly`

| Amal | Mobil UI | Backend | Mos |
|---|---|---|---|
| Hisobot, Foyda tablari | xodimda tab yo'q, sahifa umuman qurilmaydi (`home_shell.dart:138-160`; `home_navigation.dart:21-22`) | `/reports/*` O; foyda endpointi yo'q | ✅ |
| Umumiy xarajat | faqat `ProfitScreen` ichida (xodimga yopiq) | O | ✅ |
| Xodimlar, sozlamalarni tahrirlash | `profile_screen.dart:31,94-130` (`loadRemote: isOwner`, `StaffEntryCard` faqat egasi) | O | ✅ |
| Mashina o'chirish, xarajat o'chirish | faqat egasi (`car_detail_screen.dart:127`, `car_costs_card.dart:56-58`) | O | ✅ |
| Olingan narxni almashtirish | xodim faqat kiritilmagan bo'lsa qo'ya oladi; yuklanmagan bo'lsa "yuklanmoqda" (`car_form_screen.dart:355-378`; `car_costs_card.dart:59`) | `DELETE /expenses` O | ✅ (chekka holat — MOB-06) |
| Sotuvni bekor qilish, to'lovni void | faqat egasi (`contract_screen.dart:105,145`; `contract_money.dart:386`) | O | ✅ |
| Sotish, to'lov, pasport, ochiq havola | hammaga | J | ✅ |
| Avvalgi sotuv / `is_legacy` | **yo'q** (`SaleRequestDto` da `is_legacy`, `schedule` maydonlari yo'q — `sale_dto.dart:210-262`) | O / BL-04 | ✅ (BL-04 ga mobil yo'li yo'q) |

### 10.5 Forma validatsiyasi ↔ backend DTO

| Forma | Mobil | Backend | Natija |
|---|---|---|---|
| Login | telefon 9 raqam + operator kodi; PIN `^\d{4}$` | `LoginDto` | ✅ |
| Sotuv | xaridor ≥ 3 harf, telefon 9 raqam (majburiy), narx > 0, sana kelajakda emas, boshlang'ich `0 ≤ down < price`, amalda ≤ kelishilgan, oy 1–120, birinchi to'lov sotuvdan keyin va ≤ 3 oy, pasport raqami/JShShIR formati (`sales_usecases.dart:63-89`) | `create-sale.dto.ts` (`+998\d{9}`, `IsMoney`), `sales-create.ts:48-60` (birinchi to'lov ≤ 3 oy), `sales-schedule.ts:52` (1–120) | ✅; mobil qat'iyroq (telefon majburiy). "Kelajakda emas" — qurilma sanasi (MOB-05) |
| To'lov | > 0, ≤ qoldiq, sotuvdan oldin emas, kelajakda emas (`sales_usecases.dart:170-216`) | `amount 1…1e9`, `AMOUNT_EXCEEDS_REMAINING`, `PAYMENT_BEFORE_SALE`, `FUTURE_PAYMENT_DATE` | ✅ |
| Void sababi | maydon ixtiyoriy (bo'sh → "Xato kiritildi"), uzunlik cheklovi yo'q, oxiriga `" (xodim: Diller)"` qo'shiladi (`contract_extras.dart:80-86`; `sales_usecases.dart:230`) | `Length(3, 200)` | 🟡 ≥ 185 belgili sabab → 400 (xabar ko'rsatiladi); qo'shimcha matn chalg'itadi (MOB-02) |
| Sotuvni bekor qilish | sabab so'ralmaydi, doim `"Sotuv bekor qilindi"` (`remote_sales_repository.dart:325`) | `reason 3–255` | 🟡 javobgarlik (MOB-02) |
| Mashina | model, yil, raqam (yoki "raqamsiz"), sotuvchi telefoni, pasport formati (`car_form_screen.dart:183-205`; `car_validation.dart`) | `CreateCarDto` | ✅ |
| Xarajat / umumiy xarajat | sarlavha/tur bo'sh emas, summa > 0, kelajak sana emas (`costs_usecases.dart:60-64,108-115`) | `≥1`, Max yo'q (API-04) | ✅ |

### 10.6 Hisob-kitob va agregatlar (BL-01/02/03/08/09)

- **Shartnoma formulasi** (`sales/domain/logic/installment.dart`) 2-fazada backend bilan ekvivalent deb tasdiqlangan; `SalesBloc._load` har yuklashda barcha sotuvlar uchun `summarizeSale(..., asOf: today())` (`sales_bloc.dart:150-160`) [F].
- **Hisobot ekrani** (`AvtoHisobScreen`, faqat egasi; `reports_summary.dart:35-100`): plitkalar — "Bugun tushdi", "Shu oy tushdi", "Ko'chadagi pul", "Kechikkan" + oyma-oy diagramma. **"Shu oy qolgan/kutilgan" plitkasi mobilda yo'q** → BL-02 mobilga taalluqli emas [F].
  - Tushum: naqd sotuv = `sale.price` sotuv sanasida; nasiya = bekor qilinmagan to'lovlar (boshlang'ich ham); **legacy sotuvlar to'liq chiqariladi** (`:50-57`) → BL-09 tasdiqlandi [F].
  - Qamrov: `SalesBloc` dagi barcha bekor qilinmagan sotuvlar (ACTIVE + CLOSED) — tushum uchun to'g'ri; BL-03 (oy rejasi) mobilda yo'q, chunki "oy rejasi" ko'rsatkichi yo'q [F].
  - "Ko'chadagi pul" = legacy'siz nasiyalarning `remaining` yig'indisi (`:51,62-66`), "Kechikkan" = `SalesState.overdueTotal` — legacy bilan (`avtohisob_screen.dart:33-34`; `sales_bloc.dart:88`). Backend `street_money` (`reports.service.ts`) va mobil "Mijozlar" jami (`totalRemainingDebt`, `sales_bloc.dart:91`) legacy'ni qo'shadi → **MOB-01** [F]. Jonli: lokal bazada legacy sotuv 0 ta — backend `street_money` 28 150 = mobil-ekvivalent 28 150 (farq faqat legacy bo'lganda chiqadi) [F].
- **Foyda** (`ProfitCubit` + `costs.dart`): legacy'siz sotuvlar, davr bo'yicha, tannarx `car.costTotal` (server v3) yoki yuklangan xarajatlardan; tannarxi noma'lum sotuv alohida sanaladi; umumiy xarajatlar yuklanmasa jim (MOB-08). Backendda foyda endpointi yo'q — BL-01 mobilda tasdiqlandi [F].
- **"Bugun" (BL-08):** `core/utils/dates.dart:3-5` `DateTime.now()` (qurilma zonasi). Ta'sir qiladigan joylar [F, grep]: qarz/kechikish/keyingi to'lov (`sales_bloc.dart:153,189`), "Bugun to'lov"/"ertaga" ro'yxatlari (`insights.dart`), "Bugun tushdi"/"Shu oy tushdi" (`reports_summary.dart:44-48`), `todayCollectedTotal`, sotuv/to'lov/xarajat sanasi "kelajakda emas" tekshiruvi (`sales_usecases.dart:76,212`; `costs_usecases.dart:63,113`), tannarx yozuvi sanasi, foyda davri (joriy oy), ombordagi kunlar (`car_detail_screen.dart:126`), lokal eslatmalar va yarim tun taymeri (`app.dart:238-246`), bildirishnoma guruhlari. Server tomonda `Asia/Tashkent` — chegaraviy holatda telefon "bugun"ni boshqa kun deb hisoblab, server rad etadigan sanani yuboradi (MOB-05).

### 10.7 Holatlar: yuklanish, xato, bo'sh

- `SalesBloc`/`InventoryBloc`: `loading → ready | failure`; xatoda eski ro'yxat saqlanadi va `LoadErrorBanner` "Qayta urinish" bilan chiqadi; 429 da server aytgan vaqtdan keyin avtomatik qayta yuklash (`sales_bloc.dart:161-175`; `home_shell.dart:141`) [F].
- Bir vaqtda bitta yuklash, ketma-ket o'zgarishlar birlashtiriladi (`sales_bloc.dart:124-146`); ilovaga qaytishda ≤ 5 daqiqada qayta yuklanmaydi, yarim tunda qayta hisob (`app.dart:238-271`) [F].
- Offline: "Internet yo'q" belgisi `OfflineCache.offlineSince` orqali; yozish amallari offline'da xato beradi (navbat yo'q) [F].
- Amal holatlari `ActionState` (busy/success/failure) — tugma qotib qolmasligi uchun kutilmagan xato ham ushlanadi (`car_form_cubit.dart:122-125`; `api_guard.dart:174-177`) [F].
- Bo'sh holatlar: `EmptyHint`, skeleton/shimmer (test: `refresh_skeleton_test.dart`) [F].

### 10.8 Push (FCM), lokal eslatmalar, ovoz

- `PushService.init` — `google-services.json` yo'q bo'lsa jim o'chadi; hozir **fayl yo'q** (Android ham, iOS `GoogleService-Info.plist` ham) → push o'chiq [F]. Ish stoliga kirishda `RegisterPushDevice` → `POST /devices`; token yangilanishi tinglanadi; to'lovda `X-Device-Token` (o'zi kiritgan telefonga push bormasin) [F] (`push_service.dart:82-201`; `notification_usecases.dart`).
- Foreground'da Android uchun lokal ko'rsatish, bir mijozning bir kungi to'lovlari bitta bildirishnomaga yig'iladi (`PaymentPushGroup`) [F].
- Lokal eslatmalar (`ReminderCubit`, `LocalReminderScheduler`): push faol bo'lmasa (hozir shunday) telefonning o'zi eslatmalarni rejalashtiradi; push faol bo'lsa lokal eslatmalar o'chiriladi (dublikat bo'lmasin) (`reminder_cubit.dart:84-133`). Chiqishda bekor qilinmaydi (MOB-03). Eslatma vaqti faqat lokal — server `reminder_time` mobilda tahrirlanmaydi (MOB-10) [F].
- `flutter_tts`: `VoiceService.enabled = false`, sozlamalardagi almashtirgich faqat xotirada (qayta ochilganda o'chadi), faqat eslatma sinovida gapiradi (`voice_service.dart:12`; `notification_settings_card.dart:112-116`) — amalda o'lik (MOB-11) [F].

### 10.9 Offline kesh, lokal fayllar, PII (WEB-12 savoli)

- `OfflineCache` — `getApplicationSupportDirectory()/offline_cache.json`, oddiy JSON, **shifrlanmagan**; GET javoblari to'liq: sotuvlar (xaridor ismi, telefon, pasport raqami, JShShIR), mashinalar (sotuvchi pasporti), to'lovlar, xarajatlar, sozlamalar (`offline_cache.dart:62-120`). Xodimlar ro'yxati keshlanmaydi (`remote_staff_repository.dart:16`, `cache: false`) [F].
- Pasport rasmlari `getApplicationDocumentsDirectory()/photos` ga nusxalanadi va `SharedPreferences` (`passport_photos_v3`) da yo'li saqlanadi; chiqishda o'chirilmaydi (`device_photo_repository.dart:28-32`; `passport_photo_store.dart`) [F].
- `AndroidManifest.xml` da `android:allowBackup` / `dataExtractionRules` yo'q → Android Auto Backup default yoqiq, ilova fayllari va `shared_prefs` foydalanuvchining Google zaxirasiga tushishi mumkin [F konfiguratsiya; T ta'sir] (MOB-04).
- Ijobiy: fayllar ilova sandbox'ida; chiqishda `offline_cache.json` o'chiriladi; tokenlar Keystore'da [F].

### 10.10 Android/iOS yig'ma

- `android/app/build.gradle.kts:32-54`: release'da `API_BASE_URL` bo'sh → to'xtaydi (ataylab demo `AVTOHISOB_ALLOW_DEMO=1`), `https://` siz → to'xtaydi, `key.properties` yo'q → to'xtaydi (debug imzo faqat `AVTOHISOB_ALLOW_DEBUG_SIGNING=1`). Imzo konfiguratsiyasi `key.properties` dan (qiymatlari o'qilmadi). `WEB_URL` tekshirilmaydi (MOB-09). `abiFilters` faqat `arm64-v8a` (MOB-13) [F].
- `env/prod.json`: `API_BASE_URL` va `WEB_URL` hozir **bo'sh** (yig'ma to'xtaydi — himoya ishlaydi); `env/example.json` — `https://` shablonlar; `release/mobil-build.ps1:24-31` eski AvtoDiler manzillarini rad etadi [F].
- `network_security_config.xml`: `cleartextTrafficPermitted="false"`; iOS `NSAllowsArbitraryLoads=false` [F]. iOS'da demo yig'ma himoyasi yo'q (ARX-09 tasdiqlandi) [F].

### 10.11 Testlar (ro'yxat; yurgizish — 5-faza)

56 test fayli: `core/` (3: api_client, telefon/auth, shared_load), `data/` (14: DTO, repository, IdRegistry, xarajatlar, rasm), `domain/` (19: installment, costs, reports_summary, insights, usecases, sana/validatsiya, demo), `presentation/` (20: bloc testlari, auth oqimi, sotish formasi, xodim v3 ekranlari, kvitansiya, to'lov…), `helpers/fakes.dart`, `support/demo_seeder.dart`, `preview/*` (4 — test emas, ko'rinish uchun). ≈298 `test`/`blocTest`/`testWidgets`. Vebdan farqli ravishda moliyaviy domen (installment, costs, reports_summary) testlangan [F]. Qamralmagan [F grep]: chiqishda holatni tozalash, `addPayment` idempotentligi ilova qayta ochilgandan keyin, legacy'ning hisobot plitkalariga ta'siri.

### 10.12 Savollarga javoblar (2- va 3-fazalardan)

| Savol | Javob |
|---|---|
| `SellCubit.currency` manbai (BL-11) | Faqat `SellState` default `'UZS'` (`sell_cubit.dart:35`); `currencyChanged` UI'da hech qayerda chaqirilmaydi; `POST /sales` ga yuborilmaydi (`SaleRequestDto` da yo'q). `calculatePlan` dagi "so'm" yaxlitlash faqat oyiga ≥ 1 000 000 (dollar) bo'lganda — amalda ishlamaydi; `currencyLabel` doim `''` (`format.dart:40`). O'lik kod, ta'siri yo'q (MOB-11) [F] |
| Kassa "shu oy qolgan" kechikkanni qo'shadimi, CLOSED (BL-02/03) | Mobilda "shu oy qolgan/rejasi" ko'rsatkichi **yo'q** — BL-02/03 taalluqli emas. Tushum ACTIVE + CLOSED dan (to'g'ri). Lekin yangi farq: "Ko'chadagi pul" legacy'siz, "Kechikkan" legacy bilan (MOB-01) [F] |
| `summary` / `/reports/cash` ishlatiladimi | Yo'q: `summary` o'qilmaydi (`sale_dto.dart:27` izohi), `/reports/*` chaqiruvi 0 (grep). Ortiqcha so'rov ham yo'q [F] |
| Legacy tushumi (BL-09) | Tasdiqlandi: legacy sotuv to'lovlari "Bugun/Shu oy tushdi" va diagrammadan chiqariladi (`reports_summary.dart:50-57`); `todayCollectedTotal` (`sales_bloc.dart:74-85`) esa qo'shadi, lekin hisobot ekranida ishlatilmaydi [F] |
| "Bugun" qurilma zonasida (BL-08) | 10.6 dagi ro'yxat (qarz/kechikish, bugungi/ertangi ro'yxat, tushum plitkalari, sana validatsiyalari, foyda davri, eslatmalar) (MOB-05) [F] |
| `car_photos_section.dart` rasm qo'shadimi | UI'da yo'q: `CarPhotosSection(canAdd: false)` (`car_detail_screen.dart:184`), rasm bo'lmasa bo'lim ko'rinmaydi. Parallel mobil sessiya omborda qo'shishni ham olib tashlagan. Biroq `MoveLocalCarPhotos` eski telefondagi rasmlarni sahifa ochilganda jim serverga yuklaydi va `_add`/`AddCarPhoto` kodi o'lik holda qolgan (MOB-12) [F] |
| `SetPurchasePrice` xodimda 403; dublikat (BL-06/WEB-03) | `SetPurchasePrice` avval xarajatlarni `refresh: true` bilan qayta o'qiydi, so'ng eski yozuvlarni o'chiradi, keyin qo'shadi (`costs_usecases.dart:77-93`). Xodim UI'da mavjud narxni almashtira olmaydi; chekka holatda (boshqa qurilmada narx qo'shilgan) `DELETE` → 403 → `purchaseOk=false` → "Mashina saqlandi, lekin olingan narxi saqlanmadi. Mashina sahifasidan qayta kiriting" (xodim uchun chalg'ituvchi), dublikat yo'q. Yangi ro'yxat olinmasa ham odatda to'xtaydi; faqat 429/5xx da eski xotira/offline nusxaga tayanib dublikat yozishi mumkin (kam ehtimol). Egasida `DELETE` o'tib `POST` xato bersa tannarx yo'qoladi (BL-06) (MOB-06) [F] |
| Bekor qilingan to'lov/sotuv ko'rinadimi (WEB-02) | Sotuv: **yo'q** — repository bekor qilinganlarni olib tashlaydi (`remote_sales_repository.dart:56-62,131-135`). To'lov: void qilingandan keyingi qisman yangilanishda (`GET /sales/:id/payments`, void bilan) chiziq bilan ko'rinadi, to'liq yuklashda (`GET /payments`, void'siz) yo'qoladi (MOB-02) [F] |
| Offline keshda PII shifrlanganmi (WEB-12) | Yo'q, oddiy JSON; pasport rasmlari ham; `allowBackup` default (MOB-04) [F] |
| Xodim uchun `is_legacy` yo'li (BL-04) | Yo'q — mobil `is_legacy` yubormaydi, avvalgi sotuv formasi ham yo'q [F] |
| `flutter_tts` qayerda (1-faza) | `VoiceService`, `enabled=false`, faqat eslatma sinovi va sozlamalar almashtirgichi (MOB-11) [F] |
| iOS demo himoyasi (1-faza) | Yo'q (ARX-09) [F] |

---

## 6. Feature Inventory — mobil qismi

Holat: ✅ to'liq va tekshirilgan (UI → cubit → usecase → repo → API kodda kuzatildi, kontrakt mos; qurilmada ishga tushirilmagan) · 🟡 qisman tekshirilgan · 🟠 qisman amalga oshirilgan · 🔵 faqat backend · ⚪ mock/hardcode · ❌ yo'q · 🔴 buzilgan yoki buzilishi mumkin.

| # | Funksiya | Ekran / cubit | Endpointlar | Holat |
|---|---|---|---|---|
| 1 | Kirish (egasi/xodim, PIN), 429 va PIN bloki | `LoginScreen`, `AuthBloc` | `POST /auth/login` | ✅ |
| 2 | Sessiyani tiklash, refresh, blok/obuna chiqishi | `AuthBloc._onResumed`, `AuthInterceptor` | `/auth/me`, `/auth/refresh` | ✅ (testlangan) |
| 3 | Chiqish | `Logout`, `UnregisterPushDevice` | `DELETE /devices/:token`, `POST /auth/logout` | 🟠 (xotira holati/eslatmalar qoladi — MOB-03) |
| 4 | Parol/PIN almashtirish | `ChangePasswordDialog` | `PUT /auth/change-password` | ✅ |
| 5 | Xodim UI cheklovlari | `home_shell`, `UserAccess` | — (backend 403) | ✅ (fail-open — MOB-07) |
| 6 | Mashinalar ro'yxati, qidiruv, filtr | `CarsScreen`, `InventoryBloc` | `GET /cars` (getAll) | ✅ |
| 7 | Mashina qo'shish/tahrir (rang, probeg, sotuvchi, raqamsiz) | `CarFormScreen`, `CarFormCubit`, `SaveCar` | `POST/PUT /cars` | ✅ |
| 8 | "Mashina olingan narxi" | `CarFormCubit`, `CarCostsCard`, `SetPurchasePrice` | `GET /cars/:id/expenses`, `DELETE /expenses/:id`, `POST /cars/:id/expenses` | 🟡 (atomik emas — BL-06; chekka holatlar MOB-06; vebdan xavfsizroq) |
| 9 | Mashina xarajatlari | `CarCostsCard`, `expense_sheets` | `/cars/:id/expenses`, `DELETE /expenses/:id` | ✅ |
| 10 | Tannarx va mashina foydasi | `CarCostsCard`, `costs.dart` | `/cars` (`purchase_price`, `cost_total`) | ✅ |
| 11 | Sotuvchi pasporti (raqam, rasm) | `SellerPassportCard`, `AttachSellerPassportPhoto` | `PUT /cars/:id`, `/cars/:id/passport-photo*` | ✅ |
| 12 | Mashina o'chirish (egasi) | `CarActionsMenu`, `InventoryBloc` | `DELETE /cars/:id` | ✅ |
| 13 | Mashina galereyasi | `CarPhotosSection(canAdd:false)` | `GET /cars/:id/photos`, fonda `POST /cars/:id/photos` (eski lokal rasmlar) | 🔵/⚪ (qo'shish UI yo'q — qaror; ko'chirish yo'li — MOB-12) |
| 14 | Naqd sotuv | `SellScreen`, `SellCubit`, `SellCar` | `POST /sales` | ✅ |
| 15 | Nasiya sotuv (jadval ko'rinishi) | `SellScreen`, `installment.dart` | `POST /sales` (preview klientda) | ✅ (`/sales/preview` ishlatilmaydi) |
| 16 | Qo'lda jadval (yangi sotuvda) | — | `POST /sales schedule` | ❌ (mobilda ham yo'q) |
| 17 | Xaridor pasporti (raqam, rasm, kechikkan yuklash) | `SellCubit`, `PassportPhoto`, `UpdatePassportIds` | `PUT /sales/:id/passport`, `/sales/:id/passport-photo*` | ✅ (rasm telefonda qoladi va keyin qayta yuboriladi) |
| 18 | Avvalgi mashina qo'shish | — | `POST /sales/legacy` | ❌ (foydalanuvchi qarori) |
| 19 | Mijozlar, qarzdorlar, qidiruv | `ClientsScreen`, `client_filters.dart` | — (klient hisobi; `/clients`, `/debtors` ishlatilmaydi) | ✅ (ARX-01) |
| 20 | Shartnoma sahifasi (jadval, tarix, ulashish) | `ContractScreen`, `ContractCubit` | — (store), `GET /sales/:id` | 🟠 (void to'lovlar barqaror ko'rinmaydi — MOB-02) |
| 21 | To'lov qabul (taqsimot, kvitansiya, SMS) | `ReceivePaymentSheet`, `PaymentCubit`, `AddPayment`; `QuickPayment` | `POST /sales/:id/payments` + `Idempotency-Key`, `X-Device-Token` | ✅ (qayta ochilishdan keyingi chekka holat — MOB-14) |
| 22 | To'lovni bekor qilish (egasi) | `_VoidDialog`, `VoidPayment` | `POST /payments/:id/void` | 🟠 (MOB-02) |
| 23 | Sotuvni bekor qilish (egasi) | `ContractScreen._cancel`, `CancelSale` | `POST /sales/:id/cancel` | 🟠 (sabab so'ralmaydi; keyin ko'rinmaydi — MOB-02) |
| 24 | Ochiq havola yaratish/bekor qilish/ulashish | `PublicLinkCard`, `PublicDebtLink` | `POST/DELETE /sales/:id/public-link` | 🟡 (`WEB_URL` bo'sh bo'lsa havola bo'sh — MOB-09) |
| 25 | Hisobot (bugun/oy tushumi, ko'chadagi pul, kechikkan, diagramma) | `AvtoHisobScreen`, `reports_summary.dart` | — | 🔴 (legacy nomuvofiqligi — MOB-01; BL-09) |
| 26 | Foyda va xarajat (oy/yil/hammasi) | `ProfitScreen`, `ProfitCubit` | `/overheads` + store | 🟡 (backendda yo'q — BL-01; MOB-08) |
| 27 | Umumiy xarajat qo'shish/o'chirish | `OverheadPanel` | `GET/POST/DELETE /overheads` | ✅ |
| 28 | Bildirishnomalar (ro'yxat, o'qildi, soni) | `NotificationsScreen`, `NotificationsCubit` | `/notifications…` | 🟡 (kod qisman o'qildi; test bor) |
| 29 | Push (FCM) | `PushService`, `RegisterPushDevice` | `POST /devices` | 🟠 (`google-services.json` yo'q — o'chiq) |
| 30 | Lokal to'lov eslatmalari | `ReminderCubit`, `LocalReminderScheduler` | — | 🟡 (chiqishda bekor qilinmaydi — MOB-03; vaqt faqat lokal — MOB-10) |
| 31 | Sozlamalar (salon nomi, hisobchi telefoni) | `ProfileScreen`, `SettingsCubit` | `GET/PUT /settings` | 🟠 (server eslatma sozlamasi yo'q, telefonni bo'shatib bo'lmaydi — MOB-10) |
| 32 | Xodimlar (qo'shish, tahrir, blok, PIN, o'chirish) | `StaffScreen`, `StaffCubit`, `ManageStaff` | `/staff…` | ✅ |
| 33 | Internetsiz ko'rish | `OfflineCache`, `LoadErrorBanner` | — | 🟡 (shifrlanmagan — MOB-04; 5xx da ishlamaydi — MOB-15) |
| 34 | SMS/ulashish (eslatma, shartnoma, hisobchi) | `SmsTemplates`, `share_plus`, `url_launcher` | — | ✅ (Eskiz qoldiqlari ochilishda o'chiriladi) |
| 35 | Ovozli bildirishnoma | `VoiceService` | — | ⚪ (o'chiq, saqlanmaydi — MOB-11) |
| 36 | Demo rejim | `DemoAdapter`, `demo_*` | — | ⚪ (prod binarida; Android release'da bloklangan — ARX-09) |
| 37 | Kvitansiya serverdan | — | `GET /payments/:id/receipt` | 🔵 (mobil o'z kvitansiyasini quradi) |
| 38 | Sotuv hisobot matni | — | `GET /sales/:id/report-text` | 🔵 (mobil `SmsTemplates` bilan o'zi quradi) |

---

## Muhim oqimlar (UI → cubit → usecase → repository → API → backend)

| Oqim | UI → cubit | Usecase → repository | Endpoint → backend | Natija / ko'rinish |
|---|---|---|---|---|
| Login / refresh / logout | `LoginScreen` → `AuthBloc._onLogin` (`auth_bloc.dart:173`) | `Login` → `AuthRepositoryImpl.login` (`:36-48`) | `POST /auth/login` → `auth.service.ts`; 401 da `AuthInterceptor._refresh` → `POST /auth/refresh`; chiqish `DELETE /devices/:token` + `POST /auth/logout` | tokenlar Keystore'da; refresh rad etilsa `SessionEvents` → login; chiqishda kesh o'chadi, xotira holati qoladi (MOB-03) |
| Mashina qo'shish + olingan narx | `CarFormScreen._save` (`:183-225`) → `CarFormCubit.save` (`:79-126`) | `SaveCar` → `RemoteInventoryRepository`; so'ng `SetPurchasePrice` (`costs_usecases.dart:77-93`) | `POST /cars` (tx) → pasport rasmlari → `GET /cars/:id/expenses` → `DELETE /expenses/:id`… → `POST /cars/:id/expenses` | 3–6 alohida so'rov; xatoda aniq xabar ("narxi saqlanmadi"); tranzaksiya yo'q (BL-06) |
| Sotish (naqd/nasiya) | `SellScreen` → `SellCubit.next/confirm` (`:253-301`) | `SellCar` (`sales_usecases.dart:55-168`: mashina omborda, validatsiya) → `RemoteSalesRepository.createSale` (`:146-171`) | `POST /sales` → `sales-create.ts` (tx: car SOLD, sale, jadval, boshlang'ich/naqd to'lov) → pasport rasmlari | `DataChange(sales, cars)` → qisman qayta o'qish; tarmoq/409 da `_findSale` bilan tiklash |
| To'lov (idempotentlik) | `ReceivePaymentSheet` / `QuickPayment` → `PaymentCubit.submit` (`payment_cubit.dart:42-78`) | `AddPayment` (qoldiq/sana tekshiruvi) → `addPayment` (`remote_sales_repository.dart:194-215`) | `GET /sales/:id/payments` (oldingi id'lar) → `POST /sales/:id/payments` + `Idempotency-Key` (UUID v4, `Random.secure`) → `payments-create.ts` (`FOR UPDATE`, FIFO) | javob kelmasa serverdan qidiradi, topilmasa kalit xotirada saqlanadi va qayta bosishda o'sha kalit (MOB-14) |
| Void | `_History._void` → `ContractCubit.voidPayment` (egasi, faqat installment) | `VoidPayment` (`:219-231`, sababga " (xodim: Diller)") → `voidPayment` (`:253-257`) | `POST /payments/:id/void` → `payments.service.ts` | shartnoma qisman qayta o'qiladi → void ko'rinadi; keyingi to'liq yuklashda yo'qoladi (MOB-02) |
| Sotuvni bekor qilish | `ContractScreen._cancel` (tasdiq dialogi) → `ContractCubit.cancelSale` | `CancelSale` (`:278`) → `cancelSale` (`:324-327`, sabab qattiq yozilgan) | `POST /sales/:id/cancel` → `sales.service.ts` | to'liq qayta yuklash; sotuv ro'yxatdan butunlay yo'qoladi, mashina omborda; lokal pasport rasmlari o'chiriladi |
| Xodimlar | `StaffScreen`/`staff_sheets` → `StaffCubit` | `ManageStaff` → `RemoteStaffRepository` | `GET/POST/PATCH/DELETE /staff…`, `POST /staff/:id/reset-pin` (OwnerOnly) | ro'yxat lokal yangilanadi; keshlanmaydi |
| Kassa / foyda | `AvtoHisobScreen`, `ProfitScreen` (faqat egasi) | `buildReportsSummary`, `ProfitCubit` + `LoadCarsExpenses` | `/sales`, `/payments`, `/cars` (store), `/overheads`, kerak bo'lsa `/cars/:id/expenses` | hammasi telefonda (BL-01, BL-09, MOB-01) |
| Ochiq havola | `PublicLinkCard._create/_revoke` | `PublicDebtLink` → `createPublicLink/revokePublicLink` | `POST/DELETE /sales/:id/public-link`; mijoz `GET /public/sales/:token` (veb `/q/`) | `<WEB_URL>/q/<token>` — `WEB_URL` bo'sh bo'lsa bo'sh (MOB-09) |
| Push | `_StartState._enterHome` (`app.dart:166-186`) | `RegisterPushDevice` → `NotificationsRepository.registerDevice` | `POST /devices` | Firebase konfiguratsiyasi yo'q → `token()` null, hech narsa yuborilmaydi; lokal eslatmalar ishlaydi |

---

## 4-faza topilmalari

| ID | Severity | Tavsif | Fayl:qator | Dalil | Ta'sir | Tavsiya | Prioritet |
|---|---|---|---|---|---|---|---|
| MOB-01 | Medium | Hisobot ekranida "Ko'chadagi pul" avvalgi (legacy) nasiyalarning qoldig'ini chiqaradi, "Kechikkan" esa legacy kechikishini qo'shadi; backend `street_money` va mobil Mijozlar jami (`totalRemainingDebt`) legacy bilan. Tushum plitkalari ham legacy to'lovlarini chiqaradi (BL-09) | `reports/domain/logic/reports_summary.dart:50-57,62-66`; `reports/presentation/screens/avtohisob_screen.dart:29-63`; `sales/presentation/bloc/sales_bloc.dart:88,91` | [F] kod; jonli: lokal bazada legacy 0 → 28 150 = 28 150 (farq ko'rinmadi) | Legacy qarzi bor salonda "kechikkan" "ko'chadagi pul"dan katta chiqishi mumkin; telefon, veb va backend turli qarz summasini ko'rsatadi | Legacy'ni qoldiq/kechikishda bir xil hisoblash (backend ta'rifi bo'yicha); uzoq muddatda `/reports/cash` qiymatlarini ko'rsatish (BL-01) | P2 |
| MOB-02 | Medium | Bekor qilingan sotuvlar mobilda umuman ko'rinmaydi; bekor qilingan to'lov faqat void'dan keyingi qisman yangilanishda ko'rinib, to'liq yuklashda (`GET /payments` void'siz) yo'qoladi; sotuvni bekor qilish sababi so'ralmaydi (doim "Sotuv bekor qilindi"), void sababiga qattiq "(xodim: Diller)" qo'shiladi, uzunlik cheklanmagan (backend ≤ 200) | `sales/data/repositories/remote_sales_repository.dart:56-62,89-94,122-141,325`; `sales/domain/usecases/sales_usecases.dart:230`; `sales/presentation/screens/contract_extras.dart:80-86`; `contract_screen.dart:76-85` | [F] kod (WEB-02 analogi) | Egasi kim/qachon/nima uchun bekor qilganini ko'ra olmaydi; audit sababi ma'nosiz; uzun sabab 400 bilan rad etiladi | Shartnomada void'li to'lovlarni barqaror ko'rsatish (`GET /sales/:id/payments` yoki `/payments?include_voided`); bekor qilingan sotuvlar filtri; sabab maydoni (3–200) va suffiksni olib tashlash | P2 |
| MOB-03 | Medium | Chiqishda xotira holati tozalanmaydi: `SalesBloc`/`InventoryBloc` holati, `RemoteSalesRepository._lastSales/_lastPayments`, `RemoteInventoryRepository._lastCars`, xarajat keshi, `IdRegistry`; lokal eslatmalar bekor qilinmaydi. Yangi kirishda yuklash tarmoq/5xx bilan xato bersa repository oldingi akkauntning ro'yxatini qaytaradi, xatoda blok eski holatni saqlaydi | `app/app.dart:196-202`; `sales_bloc.dart:161-170`; `remote_sales_repository.dart:68-71,80-82`; `cars/data/repositories/remote_inventory_repository.dart:114,124-128`; `auth/data/repositories/auth_repository_impl.dart:76-87`; `reminders/presentation/bloc/reminder_cubit.dart:124-133` | [F] kod; [T] ehtimol past (bitta telefonda ikki salon/akkaunt) | Boshqa salon xodimiga oldingi salon mijozlari (pasport, JShShIR) ko'rinishi; chiqqandan keyin ham mijoz ismi/summasi bilan eslatmalar chiqadi | Chiqishda barcha bloklarni `reset`, repository nusxalari va `IdRegistry.clear()`, `ReminderScheduler.replaceAll([])`; yoki chiqishda DI/ilova daraxtini qayta qurish | P2 |
| MOB-04 | Low | Offline nusxa (`offline_cache.json`) va pasport rasmlari shifrlanmagan; `allowBackup`/`dataExtractionRules` ko'rsatilmagan (default yoqiq); chiqishda rasmlar va `passport_photos_v3` qoladi | `core/network/offline_cache.dart:62-120`; `sales/data/repositories/device_photo_repository.dart:28-32`; `android/app/src/main/AndroidManifest.xml:7-12` | [F] konfiguratsiya (WEB-12 analogi) | Root/zaxira orqali mijoz pasport ma'lumoti va rasmlari chiqib ketishi; Google zaxirasiga tushishi | `android:allowBackup="false"` (yoki `dataExtractionRules` bilan kesh/rasmlarni chiqarish); pasport/JShShIR'ni keshdan chiqarish yoki shifrlash; chiqishda rasmlarni o'chirish | P2 |
| MOB-05 | Low | "Bugun" qurilma zonasida (BL-08): qarz/kechikish, bugungi ro'yxat, tushum plitkalari, sana validatsiyalari, foyda davri, eslatmalar | `core/utils/dates.dart:3-5`; `sales_bloc.dart:153,189`; `reports_summary.dart:44-48`; `sales_usecases.dart:76,212`; `costs_usecases.dart:63,113` | [F] | Zonasi boshqa telefonda kechikish va "bugun" farq qiladi; server rad etadigan sana yuborilishi | `timezone` paketi (allaqachon bor) bilan `Asia/Tashkent` da `today()` | P3 |
| MOB-06 | Low | `SetPurchasePrice` refresh xatosida (429/5xx) xotira yoki offline nusxaga tayanadi → kam ehtimolli dublikat; egasida `DELETE` o'tib `POST` xato bersa tannarx yo'qoladi; xodimda 403 → "mashina sahifasidan qayta kiriting" (xodim qila olmaydi) | `costs/domain/usecases/costs_usecases.dart:77-93`; `costs/data/repositories/remote_car_expenses_repository.dart:27-40`; `core/network/api_client.dart:48-61`; `cars/presentation/bloc/car_form_cubit.dart:98-111` | [F] kod | Foyda noto'g'ri yoki `null`; chalg'ituvchi xabar | Backend `PUT /cars/:id/purchase-price` (BL-06); vaqtincha `refresh` da keshga tushmaslik, xodim xabarini aniqlashtirish | P3 |
| MOB-07 | Low | UI rol tekshiruvi fail-open: noma'lum rol → `owner`, `AuthBloc`/foydalanuvchi yo'q → egasi | `auth/domain/entities/app_user.dart:9-12`; `auth/presentation/user_access.dart:244-258` | [F] (WEB-11 analogi) | Xodim egasi menyusini ko'rishi (server baribir 403) | Default `staff` | P3 |
| MOB-08 | Low | Umumiy xarajatlar yuklanmasa jim; sof foyda ularsiz ko'rsatiladi | `costs/presentation/bloc/profit_cubit.dart:78-87` | [F] (WEB-06 analogi) | Sof foyda ortiq | Xato holati/banner | P3 |
| MOB-09 | Low | Ochiq havola manzili `WEB_URL` dart-define'dan; bo'sh bo'lsa havola bo'sh satr (nusxa/SMS bo'sh), Gradle faqat `API_BASE_URL` ni tekshiradi; `env/prod.json` da ikkalasi hozir bo'sh | `core/constants/app_info.dart:10,22-26`; `sales/presentation/widgets/public_link_card.dart:40,79-87,145`; `android/app/build.gradle.kts:38-47` | [F] | Noto'g'ri yig'ilgan APK'da mijozga bo'sh havola yuboriladi | Gradle va `mobil-build.ps1` da `WEB_URL` ni ham majburiy `https://` qilish; UI'da bo'sh manzilda tugmalarni o'chirish | P2 (relizdan oldin) |
| MOB-10 | Low | Server eslatma sozlamalari (`reminder_enabled`, `reminder_time`) mobilda tahrirlanmaydi; UI'dagi eslatma vaqti faqat lokal; hisobchi telefonini bo'shatib bo'lmaydi (`apiPhone` → null → yuborilmaydi) | `settings/data/models/settings_dto.dart`; `settings/presentation/bloc/settings_cubit.dart:60-70`; `reminders/presentation/bloc/reminder_cubit.dart:104,124-133`; `core/network/json_parsers.dart:123-127` | [F] (WEB-13 analogi) | Push yoqilgach foydalanuvchi tanlagan vaqt server push'iga ta'sir qilmaydi | Push faol bo'lganda vaqtni `PUT /settings` ga yozish; bo'sh telefonni `null` sifatida yuborish | P3 (FCM yoqishdan oldin P2) |
| MOB-11 | Info | O'lik/hardcode kod: valyuta (`'UZS'`, `currencyChanged` chaqirilmaydi, `currencyLabel` → `''`, `calculatePlan` "so'm" yaxlitlash — BL-11); `_localLogin` standart PIN `7777`; `OverheadStore` (hech qayerda ishlatilmaydi); `VoiceService` (o'chiq, saqlanmaydi); soxta `KVT-…` kvitansiya fallback; `DemoAdapter` prod binarida (ARX-09) | `sell_cubit.dart:35,239`; `core/utils/format.dart:40`; `sales/domain/logic/installment.dart:27-56`; `auth_repository_impl.dart:30,50-56`; `costs/data/overhead_store.dart`; `core/services/voice_service.dart:12`; `sales_usecases.dart:128,162,200` | [F] grep | Texnik qarz, chalkashlik | Tozalash (dollar qaroriga mos) | P3 |
| MOB-12 | Info | Mashina rasmi: qo'shish UI yo'q (qaror), lekin `MoveLocalCarPhotos` eski telefondagi rasmlarni sahifa ochilganda jim serverga yuklaydi (`POST /cars/:id/photos`); `_add`/`AddCarPhoto` o'lik kod; ARX-07 (`sl<>` widgetda) saqlanib qolgan | `cars/presentation/widgets/car_photos_section.dart:39-51,90,110`; `car_detail_screen.dart:184` | [F] (WEB-14 analogi) | Qarorga zid fon yo'li, hujum yuzasi (API-12) | Ko'chirishni o'chirish yoki bir martalik qilib belgilash; o'lik kodni olib tashlash | P3 |
| MOB-13 | Info | iOS'da demo yig'ma himoyasi yo'q (ARX-09); Android `abiFilters` faqat `arm64-v8a` (32-bit telefonlarga o'rnatilmaydi) | `android/app/build.gradle.kts:78-80`; `ios/Runner` (build phase yo'q) | [F] | iOS'da noto'g'ri yig'ma; eski arzon telefonlar qamrovdan chiqadi | iOS build phase tekshiruvi; `armeabi-v7a` ni qo'shish yoki qarorni hujjatlash | P3 |
| MOB-14 | Low | To'lov idempotentligi kaliti faqat xotirada (`_uncertain`); javob kelmagan to'lovdan keyin ilova qayta ochilsa yangi kalit olinadi va server yozgan to'lov "oldin bor" deb hisoblanadi → qayta bosish ikkinchi to'lov yaratadi (qoldiq yetarli bo'lsa) | `sales/data/repositories/remote_sales_repository.dart:187-215` | [F] kod; [T] kam ehtimol | Dublikat to'lov (void bilan tuzatiladi) | Noaniq to'lov kalitini `SharedPreferences` da saqlash; qayta ochilganda shu imzo bo'yicha avval tekshirish | P3 |
| MOB-15 | Info | Offline nusxa faqat tarmoq xatosida ishlatiladi (5xx da emas); refresh Dio'da `sendTimeout` yo'q | `core/network/api_client.dart:55-60,92-96`; `auth_interceptor.dart:373-381` | [F] | Server nosozligida ro'yxat bo'sh/xato (veb nusxa ko'rsatadi) | `ServerException` da ham nusxa (faqat o'qish) | P3 |

### Ijobiy tomonlar (kuchli joylar)
- Clean Architecture izchil: domain qatlamida Flutter/Dio importi yo'q; moliyaviy mantiq sof funksiyalarda va unit testlangan (installment, costs, reports_summary, insights) [F].
- HTTP qatlami puxta: single-flight refresh, tarmoqda sessiyani yopmaslik, blok/obuna kodlarida darhol chiqish, 429 bilan avtomatik qayta urinish, `TOO_MANY_RECORDS` [F].
- To'lovda `Idempotency-Key` + serverdan tekshirish; sotuvda kalitsiz bo'lsa ham 409/tarmoq xatosidan tiklanish [F].
- Xodim UI cheklovlari backend matritsasi bilan to'liq mos, xodimga yopiq endpointlar so'ralmaydi (Hisobot/Foyda sahifalari umuman qurilmaydi) [F].
- Release yig'ma himoyalari: bo'sh/HTTP manzil, debug imzo, eski AvtoDiler manzillari bloklanadi; HTTPS majburiy (Android va iOS) [F].
- Serverga ortiqcha yuk yo'q: `/reports/cash` so'ralmaydi, yozuvdan keyin faqat o'zgargan obyekt qayta o'qiladi, qaytishda 5 daqiqalik oraliq, parallel yuklash 4 ta bilan cheklangan [F].

### Keyingi fazalarga savollar
- **5 (xavfsizlik/perf/test/DevOps):** `flutter analyze` va `flutter test --concurrency=1` natijasi (56 fayl, ≈298 test); MOB-04 — `allowBackup` va offline kesh (root qurilmada o'qish), FCM yoqilganda push ma'lumotida PII; ARX-02 mobil tomoni — 500+ sotuvda to'liq yuklash vaqti va xotira (`getAll` + har yuklashda barcha `summarizeSale`); R8/minify release'da yoqilganmi (Flutter default), APK hajmi; `key.properties`/`*.jks` git'dan tashqarida ekanini tekshirish; Flutter repo uchun CI yo'q (INV-03).
- **6 (yakuniy):** MOB-01…MOB-03 ni BL-01/WEB-01/WEB-02 bilan bitta "yagona hisob manbai va bekor qilinganlar ko'rinishi" bandiga birlashtirish.

---

## Ko'rib chiqilgan fayllar (4-faza)

Chuqur: `lib/main.dart`; `core/di/injection.dart`; `core/network/{api_client,auth_interceptor,api_config,api_endpoints,token_storage,offline_cache,api_guard,session_events,json_parsers(1–60,118–127)}.dart`; `core/services/{push_service,sms_service,voice_service}.dart`; `core/utils/dates.dart`; `app/{app,app_providers,home_shell(95–167)}.dart`; `features/auth/{data/repositories/auth_repository_impl,data/datasources/auth_remote_data_source,domain/usecases/logout,domain/entities/app_user,domain/logic/auth_validation,presentation/bloc/auth_bloc,presentation/user_access}.dart`; `features/sales/{data/datasources/sales_remote_data_source,data/repositories/remote_sales_repository,data/models/sale_dto(210–352),domain/usecases/sales_usecases(55–317),domain/logic/installment(20–60),domain/logic/insights,presentation/bloc/{sales_bloc,sell_cubit,payment_cubit}}.dart`, `contract_screen`, `contract_money`, `contract_extras` (qisman); `features/reports/{domain/logic/reports_summary,presentation/screens/avtohisob_screen(18–70)}.dart`; `features/costs/{domain/usecases/costs_usecases,domain/logic/costs(30–70),data/repositories/remote_car_expenses_repository,data/datasources/expenses_remote_data_source,presentation/bloc/profit_cubit,presentation/widgets/car_costs_card(50–80)}.dart`; `features/cars/{presentation/bloc/car_form_cubit,presentation/screens/car_form_screen(183–225,350–380),presentation/widgets/car_photos_section(grep),data/legacy_car_photo_store}.dart`; `features/staff/{presentation/bloc/staff_cubit,data/repositories/remote_staff_repository}.dart`; `features/settings/{data/models/settings_dto,data/repositories/settings_repository_impl,presentation/bloc/settings_cubit(55–76)}.dart`; `features/notifications/{domain/usecases/notification_usecases,data/repositories/firebase_push_gateway}.dart`; `features/reminders/presentation/bloc/reminder_cubit.dart`; `android/app/build.gradle.kts`, `AndroidManifest.xml`, `network_security_config.xml`; `ios/Runner/Info.plist`; `env/*.json` (faqat kalitlar va sxema); `test/` (ro'yxat, `api_client_test.dart` test nomlari).

Yuzaki (grep): `features/clients/*`, `features/notifications/presentation/*`, `features/reminders/data/*`, `features/settings/presentation/screens/*`, `features/cars/data/*`, `public_link_card.dart`, `core/demo/*`, `core/widgets/*`, `core/theme/*`. Solishtirish uchun backend: `create-sale.dto.ts`, `void-payment.dto.ts`, `sales-create.ts:44-60`.
