# 1-faza: Inventar, texnologiyalar, papka tuzilmasi va arxitektura

> Asosiy hisobot: [`../TOLIQ-AUDIT-2026-12-03.md`](../TOLIQ-AUDIT-2026-12-03.md) — 2, 3, 4, 5-bo'limlar.
> Kod o'qilgan vaqt: 2026-12-03, ~09:20–09:50. O'sha paytda `be-e2e` (`backend/test/`) va `mobil-jonli-apk` (`lib/`) sessiyalari ishlab turgan edi — ular tegishi mumkin bo'lgan fayllardagi qator raqamlari keyinroq siljishi mumkin.
> Belgilar: **[F]** — koddan tasdiqlangan fakt; **[T]** — taxmin yoki xulosa; **[?]** — bu fazada tekshirilmagan, keyingi fazaga qoldirilgan.

---

## 2. Project Overview

**AvtoHisob** — avtosalonlar uchun hisob tizimi: ombordagi mashinalar, naqd va nasiya savdo, to'lovlar va kvitansiyalar, mashina xarajatlari, umumiy xarajatlar, foyda, nasiya qarzdorlari, eslatmalar va push bildirishnomalar. AvtoDiler/AvtoSavdo kodidan ajratib olingan yangi mahsulot.

| Qism | Repo | Branch | Remote | Ishchi papkadagi o'zgarishlar | Oxirgi commit |
|---|---|---|---|---|---|
| Backend (NestJS) | `backend/` | `avtohisob` | **yo'q** | 133 fayl (58 tasi hech qachon commit qilinmagan) | 2026-11-12 |
| Veb (React) | `frontend/` | `avtohisob` | **yo'q** | 85 fayl (37 tasi yangi) | 2026-11-12 |
| Mobil (Flutter) | ildiz | `docs/qollanma-video` | **yo'q** | 217 fayl (61 tasi yangi) | 2026-11-12 |

**[F]** `git status` / `git remote -v` bo'yicha. 12-noyabrdan keyingi barcha ish — 8 ta Prisma migratsiyasi (`20261129…`–`20261203…`), `admin`, `staff`, `public-links` modullari, veb admin panel, mobil xodimlar moduli — faqat shu kompyuterning diskida.

**Foydalanuvchilar va rollar** [F]:
- **Salon egasi (OWNER)** — `dealerships` jadvalining o'zi (alohida `users` jadvali yo'q). Telefon + parol bilan kiradi.
- **Xodim (STAFF)** — `staff` jadvali, telefon + PIN. Ruxsatlari cheklangan (`@OwnerOnly()` yo'llari yopiq).
- **Platforma admini** — bazada emas; `.env` dagi `ADMIN_LOGIN` / `ADMIN_PASSWORD_HASH` / `ADMIN_JWT_SECRET` (`backend/src/modules/admin/admin-config.ts:3-6`). Veb `/admin` sahifasida salon yaratadi, bloklaydi, obunani belgilaydi.
- **Mijoz (xaridor)** — tizimga kirmaydi; ochiq havola `/q/<token>` orqali o'z to'lov jadvalini ko'radi (`backend/src/modules/public-links/`, `frontend/q.html`, `frontend/src/public/`).

**Tenant modeli** [F]: har bir yozuvda `dealership_id`; tenant = salon. Izolyatsiya ilova darajasida (har so'rovda `where: { dealershipId }`), bazada RLS yo'q. Batafsil — 2 va 5-fazalar.

**Valyuta** [F]: foydalanuvchi qarori — faqat dollar. Bazada `sales.currency` va `payments.currency` (`VARCHAR(3)`, default `USD`), `payments.exchange_rate` qolgan (`backend/prisma/schema.prisma:211,248-249`). Summalar `BigInt` (butun dollar; sent yo'q) **[T]** — 2-fazada tasdiqlanadi.

**Infratuzilma holati** [F]: domen va server yo'q. `env/prod.json` dagi `API_BASE_URL` bo'sh, `frontend/vercel.json` da `BACKEND_DOMAIN_NI_YOZING` o'rinbosari turibdi. Lokal: backend `:4000`, PostgreSQL `:5433`, veb `:5190`.

---

## 3. Technology Stack

Versiyalar — `node_modules/*/package.json` va `pubspec.lock` dan o'rnatilgan haqiqiy versiyalar.

### 3.1 Backend (`backend/`)

| Texnologiya | Versiya | Qayerda | Maqsad | Baho |
|---|---|---|---|---|
| Node.js | 22.13.1 (lokal); CI 22 | runtime | Server | ✅ LTS |
| TypeScript | 6.0.3 | `tsconfig.json` (`strict: true`, `nodenext`, ESM) | Til | ✅ |
| NestJS (`core`, `common`, `platform-express`) | 12.1.3 | `src/` | HTTP framework, DI, modullar | ✅ |
| Express | 5.3.0 | `main.ts` | HTTP server | ✅ |
| Prisma (`prisma`, `@prisma/client`, `@prisma/adapter-pg`) | 7.10.1 | `prisma/schema.prisma`, `prisma.config.ts` | ORM, migratsiya; `pg` drayver adapteri | ✅ |
| pg | 8.23.1 | `modules/prisma/prisma.service.ts` | PostgreSQL pool (`poolMax`, `statement_timeout`) | ✅ |
| PostgreSQL | lokal 5433 (embedded-postgres); server konfig `release/server/postgresql-avtohisob.conf` | baza | Asosiy saqlash | ✅ [? versiya serverda belgilanmagan] |
| `@nestjs/jwt` + `passport-jwt` + `@nestjs/passport` | 12.0.3 / 4.0.1 / 12.0.0 | `common/strategies/jwt.strategy.ts`, `common/services/token.service.ts` | Access token (JWT), refresh token | ✅ |
| bcrypt | 6.0.0 | `modules/auth`, `modules/staff`, `modules/admin` | Parol/PIN xeshi | ✅ |
| class-validator / class-transformer | 0.15.1 / 0.5.1 | DTO'lar, global `ValidationPipe` (`main.ts:150-160`) | Kirish validatsiyasi | ✅ |
| `@nestjs/throttler` | 6.7.1 | `app.module.ts:31-41`, `common/guards/custom-throttler.guard.ts` | Rate limit (global guard) | ✅ |
| `@nestjs/schedule` | 12.0.2 | `notifications.service.ts:162` (`@Cron('*/5 * * * *')`) | Eslatma/push fon ishi | ✅ |
| `@nestjs/swagger` | 12.0.2 | `main.ts:168-251` | `/api/docs` (prod'da faqat Basic-auth bilan, parol ≥ 12) | ✅ |
| `@nestjs/terminus` | 12.1.0 | `modules/health/` | `/health` | ✅ |
| `@nestjs/cache-manager` + `cache-manager` | 12.0.1 / 7.2.9 | `app.module.ts:42-49` | Global kesh **ro'yxatdan o'tgan, lekin hech qayerda ishlatilmaydi** (INV-02) | ⚠️ o'lik |
| helmet | 8.3.0 | `main.ts:52-57` (`contentSecurityPolicy: false`) | HTTP xavfsizlik sarlavhalari | ✅ (CSP — 5-faza) |
| compression | 1.8.2 | `main.ts:59` | gzip | ✅ |
| multer (platform-express orqali) | 2.4.0 | rasm yuklash (`FileInterceptor`) | Pasport va mashina rasmlari | ✅ |
| firebase-admin | 14.5.0 | `modules/firebase/firebase.service.ts` | FCM push | ✅ (konfiguratsiyasiz jim o'chadi [T]) |
| exceljs, officecrypto-tool | 4.4.0 / 0.0.19 | faqat `scripts/backup/export-report.mjs` | Zaxira hisobotini Excel'ga, parol bilan | ⚠️ `officecrypto-tool` 0.0.x — yetuk emas |
| dotenv | 17.4.2 | `main.ts:1`, `prisma.config.ts` | `.env` o'qish | ✅ |
| vitest (+ coverage-v8) | 4.1.12 | `vitest.config.ts`, `src/**/*.spec.ts` | Unit testlar; e2e — `vitest.e2e.config.ts` | ✅ |
| supertest | 7.x | `test/*.e2e-spec.ts` | API e2e | ✅ |
| oxlint | 1.88.0 | `oxlint.json` | Lint | ✅ |
| pnpm | 9 (CI) | `pnpm-lock.yaml`, `.npmrc` (`shamefully-hoist=true`) | Paket menejeri | ✅ lock `package.json` bilan mos (deps o'zgarmagan) |
| pm2 | — (serverda) | `ecosystem.config.cjs` | Process manager (1 instance, 1G restart) | [? `release/server/avtohisob-backend.service` — systemd ham bor; qaysi biri asosiy — 5-faza] |

### 3.2 Veb (`frontend/`)

| Texnologiya | Versiya | Qayerda | Maqsad | Baho |
|---|---|---|---|---|
| React / React DOM | 18.3.1 | `src/` | UI | ✅ |
| react-router-dom | 6.26.2 | `src/App.tsx`, `src/admin/AdminApp.tsx` | Marshrutlash | ✅ |
| TypeScript | 5.5.4 | `tsconfig.json` | Til | ✅ |
| Vite (+ `@vitejs/plugin-react` 4.3.1) | 5.4.8 | `vite.config.ts` (2 kirish: `index.html`, `q.html`; dev proxy `/api`, `/uploads`, `/health` → `:4000`) | Build/dev server | ✅ |
| lucide-react | 0.441.0 | komponentlar | Ikonalar | ✅ (yagona runtime kutubxona) |
| vitest | 2.1.9 | `src/__tests__/` | Unit testlar | ✅ |
| Service Worker | o'zimiz yozgan | `public/sw.js`, `main.tsx:53-57` | Offline qobiq | [? 3-faza] |
| State | React Context | `src/store/app.tsx`, `notifications.tsx`, `ui.tsx`; admin — `src/admin/store.tsx` | Global holat | ✅ oddiy, kutubxonasiz |
| PDF eksport | brauzer print [T] | `src/lib/savePdf.ts`, `src/components/ReportDoc.tsx` | "Ma'lumotlarni saqlash" | [? 3-faza] |
| Hosting | Vercel yoki nginx | `vercel.json`, `deploy/nginx.conf`, `deploy/nginx.docker.conf` | Statik hosting + `/api` proksi | ⚠️ domen o'rinbosari |

Runtime bog'liqliklari atigi 4 ta — bu ijobiy: hujum yuzasi va yangilash yuki kichik.

### 3.3 Mobil (ildiz, Flutter)

| Texnologiya | Versiya | Qayerda | Maqsad | Baho |
|---|---|---|---|---|
| Flutter / Dart | 3.41.6 (stable) / SDK `>=3.8.0` (lock: dart ≥3.11) | `pubspec.yaml` | UI framework | ✅ |
| flutter_bloc + equatable | 9.1.1 / 3.0.0 | `features/*/presentation/bloc/` | State management (Bloc va Cubit) | ✅ |
| get_it | 9.3.0 | `core/di/injection.dart` | Service locator / DI | ✅ |
| dio | 5.11.1 | `core/network/api_client.dart`, `auth_interceptor.dart` | HTTP klient, interceptorlar | ✅ |
| flutter_secure_storage | 11.2.0 | `core/network/token_storage.dart` | Tokenlarni saqlash | ✅ |
| shared_preferences | 2.5.6 | 9 fayl | Sozlamalar, kichik lokal ma'lumot | ✅ |
| json_annotation + json_serializable + build_runner | 4.12.0 / 6.14.1 / 2.15.1 | `*_dto.dart` + `*.g.dart` | Serializatsiya | ✅ |
| firebase_core + firebase_messaging | 5.1.0 / 17.0.1 | `core/services/push_service.dart` | Push | ⚠️ `google-services.json` yo'q — push hozir o'chiq [F] |
| flutter_local_notifications + timezone + flutter_timezone | 22.3.3 / 0.11.2 / 5.1.1 | `features/reminders/data/repositories/local_reminder_scheduler.dart` | Lokal eslatmalar | ✅ |
| flutter_tts | 4.2.5 | `core/services/voice_service.dart` | Ovozli o'qish | [? qayerda ishlatilishi — 4-faza] |
| image_picker | 1.2.4 | `sales/data/repositories/device_photo_repository.dart` | Pasport rasmi | ✅ |
| share_plus, url_launcher | 13.3.1 / 6.3.3 | ulashish, qo'ng'iroq/SMS | ✅ |
| path, path_provider | 1.9.1 / 2.1.6 | `offline_cache.dart`, rasm saqlash | ✅ |
| cupertino_icons | 1.0.9 | — | **Hech qayerda ishlatilmaydi** (`CupertinoIcons` 0 marta) | ⚠️ ortiqcha |
| flutter_lints | 6.0.0 | `analysis_options.yaml` (`strict-casts`, `strict-raw-types`) | Statik tahlil | ✅ |
| bloc_test | 10.0.0 | `test/presentation/` | Bloc testlari | ✅ |
| flutter_launcher_icons | 0.14.4 | `pubspec.yaml` | Ikonka generatsiyasi | ✅ |

Navigatsiya kutubxonasi yo'q: `Navigator` + `IndexedStack` tablari (`lib/app/home_shell.dart:102,147`). Lokalizatsiya — faqat o'zbek matnlari kodda (`flutter_localizations` ulangan, `.arb` fayllar yo'q) [F].

### 3.4 Tashqi integratsiyalar

| Integratsiya | Holat | Dalil |
|---|---|---|
| Firebase Cloud Messaging | Kod bor; mobil konfiguratsiyasi (`google-services.json`, `GoogleService-Info.plist`) yo'q; backend `FIREBASE_*` env bo'lmasa o'chiq | `android/app/` da fayl yo'q [F] |
| SMS (Eskiz) | **Olib tashlangan**; faqat eski ma'lumotni o'chirish qoldi | `lib/main.dart:15`, `core/services/sms_service.dart` |
| SMS (telefonning o'z ilovasi orqali) | `url_launcher` bilan `sms:` havola [T] | `core/utils/launchers.dart` — 4-faza |
| Telegram (buxgalterga) | Bazada `accountant_telegram_chat_id` ustuni bor | `schema.prisma:68`; ishlatilishi [? 2-faza] |
| To'lov tizimlari, kassa apparati, soliq API | Yo'q | — |

---

## 4. Folder/File Structure

### 4.1 Ildiz (Flutter repo)

| Yo'l | Nima |
|---|---|
| `lib/main.dart` | Kirish nuqtasi: tema → DI (`configureDependencies`) → eski Eskiz ma'lumotini o'chirish → push init → `AvtoHisobApp` |
| `lib/app/` | Ilova qobig'i: `app.dart` (MaterialApp, `MultiBlocProvider`), `app_providers.dart` (`AppScope` — GetIt'dan `RepositoryProvider` ko'prigi), `home_shell.dart` (pastki tablar, `IndexedStack`), `home_navigation.dart`, `header_actions.dart`, `home_banners.dart`, `app_refresh.dart` |
| `lib/core/di/injection.dart` | Barcha bog'liqliklar ro'yxati (Core → Data → Domain) |
| `lib/core/network/` | `api_client.dart` (Dio, `getAll` sahifalash, 429 qayta urinish), `auth_interceptor.dart` (token/refresh), `api_config.dart` (`API_BASE_URL` `--dart-define` orqali), `api_endpoints.dart`, `json_parsers.dart` (`IdRegistry` UUID↔int), `offline_cache.dart` (JSON fayl nusxa), `token_storage.dart`, `api_exceptions.dart`, `api_guard.dart`, `session_events.dart` |
| `lib/core/demo/` | Ichki "soxta server" (`DemoAdapter`, demo yozuvlar) — `API_BASE_URL` bo'sh yig'mada ishlaydi |
| `lib/core/events/data_changes.dart` | Broadcast event bus (`DataChanges`) va `SharedLoad` — bloklar orasida "ma'lumot o'zgardi" signali |
| `lib/core/services/` | Push, SMS (eski ma'lumot tozalash), ovoz (TTS) |
| `lib/core/theme/`, `lib/core/widgets/` | Dizayn tizimi (`kit_*`), shimmer, toast, `uz_plate_field.dart` (davlat raqami maydoni), responsive |
| `lib/core/utils/` | Sana, format, launcher yordamchilari |
| `lib/features/<feature>/{data,domain,presentation}` | Feature-first + Clean Architecture: `auth`, `cars`, `sales`, `costs`, `notifications`, `settings`, `staff`, `reminders` (data+domain+presentation); `clients`, `reports` (faqat `domain/logic` + `presentation`) |
| `test/` | 59 fayl: `core/`, `data/`, `domain/`, `presentation/`, `helpers/fakes.dart`, `support/demo_seeder.dart`, `preview/` (dizayn ko'rinishlari) |
| `android/`, `ios/` | Platforma loyihalari; `android/key.properties` mavjud (sir, gitignore'da) |
| `linux/`, `macos/`, `windows/`, `web/` | Flutter shablonidan qolgan platformalar — ishlatilmaydi [T] |
| `assets/` | Ikonka/logo, Onest shrifti |
| `env/example.json`, `env/prod.json` | Build vaqtidagi `API_BASE_URL`, `WEB_URL`; `prod.json` bo'sh |
| `release/` | Build/deploy skriptlari (`mobil-build.ps1`, `paket-yasash.ps1`, `android-kalit-yaratish.ps1`), server konfiguratsiyalari (`server/`: systemd, nginx, SSL, zaxira, logrotate, postgresql), qo'llanmalar, APK/AAB nusxalari. Git'ga kirmaydi (`.gitignore: /release/`) |
| `docs/` | Talab va prompt hujjatlari (ko'pi eski versiyalar uchun), `audit/` (auditlar), `privacy.html` |
| `qollanma-video/` | Video qo'llanma materiallari |
| `AVTOHISOB-WORK-STATE.md` | Ish holati jurnali (bu auditda tahrirlanmaydi) |
| `flutter_01.log`, `flutter_02.log` | Eski crash loglari — ortiqcha (gitignore'da) |

### 4.2 Backend (`backend/`)

| Yo'l | Nima |
|---|---|
| `src/main.ts` | Bootstrap: so'rov logi → helmet → compression → JSON 10 MB → `trust proxy` → CORS → `/uploads/` statik (maxfiy papka bilan ustma-ust tushsa o'chadi) → global prefix `api/v1` (`health`, `api/docs` bundan tashqari) → `ValidationPipe` → `TransformInterceptor` → `HttpExceptionFilter` → Swagger (Basic auth) → `listen(port, host)` |
| `src/app.module.ts` | 16 ta modul + global `CustomThrottlerGuard` |
| `src/config/` | `AppConfigService` — env o'qish va tekshirish (masalan, access/refresh kalitlari har xil bo'lishi shart: `app-config.service.ts:136-141`) |
| `src/common/` | Global modul: `TokenService`, `SaleSummaryService` (+ `.calc`, `.loader`, `.types` — qarz/jadval hisobi), `PassportStorageService` (rasm diskda), `JwtStrategy`, guardlar (`jwt-auth`, `roles`, `maintenance`, `optional-jwt-auth`, `custom-throttler`), dekoratorlar (`@OwnerOnly`, `@CurrentActor`, `@Money`, `@CalendarDate`, `@Public`), filtrlar (`HttpExceptionFilter`, `prisma-error.mapper`), interseptorlar (`transform`, `staff-response`), helperlar (Toshkent sanasi, format, log-redact, pagination, snake-case, upload-paths, trust-proxy) |
| `src/modules/auth/` | Login (egasi va xodim), refresh, logout, parol almashtirish, lockout (`auth-lockout.ts`, 15 daq → 1 soat → 24 soat), salon kirish tekshiruvi (`dealership-access.ts`: bloklangan / obuna tugagan) |
| `src/modules/cars/` | Mashinalar CRUD, mashina xarajatlari (`cars-expenses.ts`), sotuvchi pasporti rasmlari, mashina rasmlari (`car-photos.*`) |
| `src/modules/sales/` | Sotuv yaratish (`sales-create.ts`), nasiya jadvali (`sales-schedule.ts`), "avvalgi" (legacy) sotuv (`sales-legacy.ts`), pasport (`sales-passport.ts`), eski izohlarni ko'chirish (`sales-migrations.ts`), bekor qilish, hisobot matni |
| `src/modules/payments/` | To'lov qabul qilish (`payments-create.ts`, idempotency), bekor qilish (void), push (`payments-push.ts`) |
| `src/modules/clients/` | Mijozlar ro'yxati (sotuvlardan yig'iladi) |
| `src/modules/reports/` | Kassa, foyda va boshqa hisobotlar |
| `src/modules/overheads/` | Umumiy xarajatlar |
| `src/modules/settings/` | Salon sozlamalari |
| `src/modules/staff/` | Xodimlar CRUD, PIN reset, o'chirish |
| `src/modules/notifications/` | Bildirishnomalar ro'yxati/o'qildi, cron eslatmalar (`notifications-reminders.ts`) |
| `src/modules/devices/` | Push qurilma tokenlarini ro'yxatga olish |
| `src/modules/firebase/` | FCM yuborish |
| `src/modules/public-links/` | Mijozga ochiq qarz havolasi (token) |
| `src/modules/admin/` | Platforma admin API (salon yaratish/bloklash/obuna), alohida JWT va IP ro'yxati |
| `src/modules/health/` | `/health` (baza, disk) |
| `src/modules/prisma/` | `PrismaService` (pg adapter, pool, statement timeout) |
| `prisma/schema.prisma`, `prisma/migrations/` | 13 model, 8 enum, 24 migratsiya |
| `test/` | `app.e2e-spec.ts`, `security.e2e-spec.ts` (haqiqiy baza talab qiladi) |
| `scripts/` | `dealers.mjs` (salonlarni CLI orqali boshqarish), `admin-hash.mjs`, `resolve-failed-migrations.js`, `backup/` (pg_dump zaxira, tiklash, salon bo'yicha tiklash, Excel hisobot, `viewer/`) |
| `storage/passports/` | Maxfiy rasmlar (gitignore'da) |
| `uploads/` | Ochiq statik papka (hozir bo'sh) |
| `DEPLOY.md`, `ecosystem.config.cjs`, `.github/workflows/deploy.yml` | Deploy hujjati, pm2 konfiguratsiyasi, CI/CD |
| `be.log` (167 KB), `tsconfig.e2echeck.tmp.tsbuildinfo`, `dist/` | Ishchi qoldiqlar (gitignore'da) |

### 4.3 Veb (`frontend/`)

| Yo'l | Nima |
|---|---|
| `index.html` → `src/main.tsx` | Bitta kirish nuqtasi, yo'lga qarab 3 ilova: `/q/<token>` → `PublicDebtPage` (lazy), `/admin…` → `AdminApp` (lazy chunk), aks holda `AppProvider` → `NotificationsProvider` → `App` |
| `q.html` → `src/public/main.tsx` | Mijozga ochiq qarz sahifasi alohida kirish nuqtasi (`vite.config.ts` `rollupOptions.input`) |
| `src/App.tsx` | Marshrutlar (21 yo'l), `ErrorBoundary`, xodim uchun `owner()` yo'naltirish (faqat UI darajasida; asosiy himoya backendda) |
| `src/api/` | `Repository` interfeysi (`types.ts`), haqiqiy (`remote.ts`) va soxta (`mock.ts`, `mockSeed.ts`, `mockPublic.ts`) amalga oshirishlar, `http.ts` (fetch, token refresh, `getAll`, 429), `mappers.ts` (snake_case → model) |
| `src/store/` | `app.tsx` (asosiy holat: barcha mashina/sotuv/to'lovlar xotirada, hisoblangan ko'rsatkichlar), `notifications.tsx`, `ui.tsx` (tema, toast), `overheads.ts` |
| `src/lib/` | Biznes mantiq klientda: `installment.ts` (nasiya jadvali/qarz), `costs.ts` (tannarx/foyda), `kassa.ts`, `reportPeriod.ts`, `buildReport.ts`, `legacy.ts`, `passport.ts`, `plate.ts`, `sellValidation.ts`, `offline.ts` (IndexedDB/kesh nusxa [?]), `savePdf.ts`, `saveWord.ts` (eski, ishlatilishi [?]) |
| `src/pages/` | 18 sahifa (mashinalar, sotish, mijozlar, shartnoma, nasiya hisoboti, naqd, foyda, umumiy hisobot, avvalgi mashinalar, bildirishnomalar, sozlamalar, xodimlar, saqlash, login) |
| `src/components/` | 34 komponent (forma maydonlari, karta, dialoglar, hisobot qismlari, skeleton) |
| `src/admin/` | Platforma admin paneli (o'z `api.ts`, `store.tsx`, `mock.ts`, sahifa va komponentlari) |
| `src/__tests__/` | 12 test fayli |
| `public/` | PWA manifest, `sw.js`, ikonalar, shriftlar |
| `deploy/nginx*.conf`, `vercel.json` | Hosting konfiguratsiyasi |
| `.env`, `.env.localtest`, `.env.mock` | Lokal fayllar (gitignore'da) |

---

## 5. Architecture

### 5.1 Umumiy tizim

```
 Flutter (Android/iOS) ─┐                       ┌─ PostgreSQL (Prisma, 13 jadval)
 Veb SPA (React)       ─┼─ HTTPS /api/v1 ─ nginx ─ NestJS (1 process, pm2/systemd) ─┼─ Disk: storage/ (pasport, mashina rasmlari)
 Admin panel (/admin)  ─┤   (JWT Bearer)                       │                    └─ FCM (firebase-admin)
 Mijoz sahifasi (/q/…) ─┘   (ochiq, token)                     └─ @Cron har 5 daqiqa: eslatma/push
```

**[F]** Monolit backend, bitta process (`ecosystem.config.cjs: instances: 1`), REST + JSON (`snake_case` javoblar), versiya prefiksi `api/v1`.

**Asosiy arxitektura qarori va uning oqibati [F]:** ikkala klient (veb va mobil) har yangilanishda salonning **barcha** mashinalari, sotuvlari va to'lovlarini yuklab oladi, so'ng qarz, jadval, kechikish, tannarx va foydani **o'zi hisoblaydi**:
- veb: `frontend/src/api/remote.ts:84-90` (`getAll('/cars')`, `getAll('/sales')`, `getAll('/payments', {from:'2000-01-01', to:'2100-12-31'})`), hisob — `frontend/src/store/app.tsx` + `src/lib/installment.ts`, `src/lib/costs.ts`;
- mobil: `lib/features/cars/data/datasources/inventory_remote_data_source.dart:35`, `lib/features/sales/data/datasources/sales_remote_data_source.dart:51,95`; hisob — `lib/features/sales/domain/logic/installment.dart`, `lib/features/costs/domain/logic/costs.dart`; `SalesState` izohi: "Qarz, grafik va kechikish saqlanmaydi: har yuklashda to'lovlardan hisoblanadi" (`lib/features/sales/presentation/bloc/sales_bloc.dart:44-45`);
- backend ham xuddi shu hisobni o'zida qiladi: `backend/src/common/services/sale-summary.service.ts`, `.calc.ts`, `.loader.ts` (hisobotlar, push, ochiq havola uchun).

Ya'ni bir xil moliyaviy formula **uch tilda uch marta** yozilgan (ARX-01) va klientlar ma'lumot hajmiga chiziqli bog'liq (ARX-02). `getAll` chegarasi: sahifa 500, ko'pi bilan 200 sahifa (100 000 yozuv), undan oshsa `TOO_MANY_RECORDS` xatosi va ma'lumot umuman ko'rsatilmaydi (`frontend/src/api/http.ts:311-316,373-388`; mobil `lib/core/network/api_client.dart:105-116`).

### 5.2 Backend arxitekturasi

**Turi:** NestJS modulli monolit, "Controller → Service → Prisma" (repository qatlamisiz, servis ichida to'g'ridan-to'g'ri `PrismaService`). Katta servislar funksional fayllarga bo'lingan: masalan `SalesService` (`sales.service.ts`) ichki mantiqni `sales-create.ts`, `sales-schedule.ts`, `sales-legacy.ts`, `sales-passport.ts`, `sales-format.ts` dagi oddiy funksiyalarga topshiradi (`sales.service.ts:58-62` izohi). Bu NestJS DI emas, oddiy modul funksiyalari — test qilish oson, lekin servis/funksiya chegarasi shartli.

**Qatlamlar:**
1. HTTP: controllerlar + DTO (class-validator) + global `ValidationPipe` (`whitelist: true`, `forbidNonWhitelisted: false` — ortiqcha maydonlar jim tashlanadi, `enableImplicitConversion: true`).
2. Kesishuvchi qatlam (`common/`): auth guardlar, `TransformInterceptor` (javob qobig'i), `HttpExceptionFilter`, `StaffResponseInterceptor` (xodim javobidan umumiy foyda kalitlarini olib tashlaydi — `common/helpers/staff-access.helper.ts:65-105`).
3. Biznes: modul servislari va `common/services/sale-summary.*`.
4. Ma'lumot: Prisma (pg adapter).

**Modullar bog'liqligi [F]** (spec fayllarsiz, `import from '../<modul>/'` bo'yicha):

| Modul | Bog'liq |
|---|---|
| admin | auth, prisma |
| auth | notifications, prisma |
| notifications | auth (`auth-lockout.ts` helper), devices, firebase, prisma |
| sales | firebase, prisma |
| payments | firebase, prisma |
| staff | auth (`auth-lockout.ts`), prisma |
| public-links | auth, prisma |
| cars, clients, devices, health, overheads, reports, settings | prisma |

NestJS modul darajasida aylanma bog'liqlik **yo'q**. Fayl darajasida `auth.service.ts → notifications.service.ts → auth/auth-lockout.ts` zanjiri bor, lekin `auth-lockout.ts` oddiy helper — sikl emas. Qatlam teskariligi: `common/strategies/jwt.strategy.ts:7-8` `modules/auth/*` dan, `common/services/sale-summary.loader.ts:2` `modules/prisma` dan import qiladi (ARX-05).

**Avtorizatsiya modeli [F]:**
- `JwtAuthGuard` (`common/guards/jwt-auth.guard.ts`) — `@Public()` bo'lmasa JWT talab qiladi; `@OwnerOnly()` bo'lsa xodimga 403 `FORBIDDEN_FOR_STAFF`.
- `RolesGuard` — `@Roles()` metadata; eski `ADMIN` rol tokenlari egasi deb hisoblanadi (`staff-access.helper.ts:16`).
- Tenant: `@CurrentDealershipId()` tokendan; har servis so'rovida `dealershipId` filtri (to'liqligi — 2/5-fazalar).
- `JwtStrategy` har so'rovda salon holatini tekshiradi (bloklangan, obuna tugagan, parol almashgandan keyingi eski token) [F: `jwt.strategy.ts:7-8` importlari; batafsil — 5-faza].
- Admin: alohida JWT (`aud: avtohisob-admin`, 12 soat, `admin-config.ts:19-21`), ixtiyoriy IP ro'yxati.

**Fon ishlari:** bitta `@Cron('*/5 * * * *')` (`notifications.service.ts:162`) — eslatmalar va push. Process bitta bo'lgani uchun dublikat yo'q; 2+ instansiyada har biri cron'ni ishga tushiradi [T] — `notifications.dedupe_key UNIQUE` (`schema.prisma:312`) qisman himoya qiladi (4-bo'lim, 5-faza).

**Konfiguratsiya:** env o'zgaruvchilar `AppConfigService` orqali; ishlatiladiganlar: `ALLOWED_ORIGINS, ALLOW_REGISTRATION, APP_URL, CACHE_TTL, DATABASE_URL, DB_STATEMENT_TIMEOUT_MS, DOMAIN, ENABLE_MAINTENANCE_ENDPOINTS, FIREBASE_*, HEALTH_DISK_MIN_FREE_MB, HOST, JWT_ACCESS_TOKEN_*, JWT_REFRESH_TOKEN_*, LOG_FORMAT, NODE_ENV, PORT, SWAGGER_*, THROTTLE_*, TRUST_PROXY, UPLOAD_DIR, ADMIN_*`.

### 5.3 Ma'lumot modeli (qisqa; to'liq — 2-faza)

13 model (`backend/prisma/schema.prisma`): `Dealership` (tenant + egasi akkaunti), `Staff`, `RefreshToken`, `Car`, `Sale`, `Payment`, `SaleSchedule`, `CarExpense`, `Overhead`, `CarPhoto`, `DeviceToken`, `Notification`, `AuditLog`.

Arxitekturaga ta'sir qiluvchi qarorlar [F]:
- **Egasi = salon yozuvi** (`Dealership.phone`, `passwordHash`, `role`, `failedAttempts`…; `schema.prisma:53-100`). Har salonga bitta egasi — foydalanuvchi qarori; lekin egalikni boshqa odamga o'tkazish yoki ikkinchi egasi qo'shish sxemani o'zgartirishni talab qiladi (ARX-03).
- **Telefon butun tizimda yagona** (`dealerships.phone` va `staff.phone` orasida baza triggeri — `schema.prisma:103` izohi, `staff-access.helper.ts:51-54`).
- **Tannarx — sehrli nomli xarajat**: "Mashina olingan narxi" sarlavhali `CarExpense` yozuvi olingan narx hisoblanadi (`schema.prisma:337`, `staff-access.helper.ts:56-63`); shu bilan birga `cars.price` ustuni ham bor (ARX-04).
- **Pul** — `BigInt` (butun birlik), foiz — `Decimal(5,2)`, kurs — `Decimal(10,4)`.
- **Soft delete** faqat `cars.deleted_at`; sotuv — `status=CANCELLED`, to'lov — `is_voided`. `sales.car_id` → `Restrict`, qolgan FK'lar asosan `Cascade` (salon o'chsa hammasi o'chadi).
- **"Kim kiritgan"** — `created_by_user_id` + ism nusxasi, FK'siz (xodim o'chsa ism qoladi).
- **Fayllar diskda**, bazada faqat yo'l/ID (`sellerPassportPhoto`, `passportPhoto`, `CarPhoto`). Bu bitta server diskiga bog'laydi (gorizontal kengayishda umumiy saqlash kerak) — 5-faza.

### 5.4 Veb arxitekturasi

**Turi:** sahifa-markazli SPA, oddiy qatlamlar: `pages/` → `components/` → `store/` (Context) → `api/` (Repository) → `lib/` (sof funksiyalar, biznes hisob). MVC/MVVM emas; eng yaqini — "Context store + Repository pattern".
- **Repository pattern [F]:** `Repository` interfeysi (`src/api/types.ts`), ikkita amalga oshirish: `createRemoteRepository` va `createMockRepository`; tanlov build vaqtida `VITE_MOCK` bilan (`src/api/index.ts:10-12`). Ijobiy: UI backendsiz ishlab chiqiladi. Salbiy: mock kodi production bundle'ga tushishi mumkin [? 3-faza bundle tahlili].
- **State [F]:** bitta katta `AppProvider` (`src/store/app.tsx`, 386 qator) — foydalanuvchi, barcha mashinalar/sotuvlar/to'lovlar, sozlamalar, kassa, xarajatlar keshi va hosila ko'rsatkichlar (`summaryOf`, `costOf`, `profitOf`, `overdueSales`). Yangilash: oyna fokusida, internet qaytganda, har amaldan keyin (`app.tsx:243-254`); poyga holatiga qarshi `reloadSeq` (`app.tsx:121-126`); 429 da `Retry-After` bo'yicha avtomatik qayta yuklash; internet yo'q bo'lsa oxirgi nusxa (`lib/offline.ts`), faqat o'qish.
- **Auth [F]:** tokenlar `localStorage` da (`src/api/http.ts:112-127`), refresh bitta umumiy promise bilan (`http.ts:330-336`); admin tokeni alohida kalitda, refresh'siz (`src/admin/api.ts:1-43`). XSS bo'lsa token o'g'irlanishi mumkin — 5-faza.
- **Avtorizatsiya UI'da:** `owner()` o'rami xodimni yopiq sahifalardan `/cars` ga qaytaradi (`App.tsx:46-48`); haqiqiy himoya backend `@OwnerOnly()` da.
- **Kod bo'linishi:** admin va mijoz sahifasi alohida lazy chunk; asosiy ilova sahifalari lazy emas (hammasi bitta bundle'da) [F: `App.tsx:5-23` statik importlar].

### 5.5 Flutter arxitekturasi

**Turi:** Feature-first + Clean Architecture (Presentation → Domain → Data → Core), `injection.dart:61-64` izohida aniq yozilgan va kodda asosan rioya qilingan [F]:
- **Domain** (`features/*/domain/`): entity, repository interfeysi, use case, `logic/` (sof hisob funksiyalari). Domain papkalarida `package:flutter` yoki `dio` importi **yo'q** [F: grep 0 natija] — qatlam toza.
- **Data**: `datasources/*_remote_data_source.dart` (Dio orqali), `models/*_dto.dart` (json_serializable), `repositories/remote_*_repository.dart` (DTO → entity, `DataChanges` ga signal).
- **Presentation**: Bloc (`InventoryBloc`, `SalesBloc`, `AuthBloc`) va Cubit (`NotificationsCubit`, `ReminderCubit`, `SellCubit`, `PaymentCubit`, `ProfitCubit`, `CarFormCubit`, `StaffCubit`…). Global bloklar `app.dart:33-45` da `MultiBlocProvider` bilan yaratiladi.
- **DI:** `get_it` (`injection.dart`): Core singleton, data source/repo lazy singleton, use case factory. `AppScope` (`app/app_providers.dart`) use case'larni `RepositoryProvider` orqali daraxtga beradi — ekranlar GetIt'ni bilmasligi uchun. **Bu qoida buzilgan joylar** [F]: `features/cars/presentation/widgets/car_photos_section.dart:42,51,90,110` va `car_photo_image.dart:25` to'g'ridan-to'g'ri `sl<…>()` chaqiradi (ARX-07).
- **Bloklar aloqasi:** `DataChanges` broadcast stream (`core/events/data_changes.dart:32-35`) — repo yozganda signal beradi, bloklar qayta yuklaydi. `clients` va `reports` featurelari o'z data qatlamiga ega emas, `SalesBloc`/`InventoryBloc` holatidan hisoblaydi [F: papkalarda faqat `domain/logic` va `presentation`].
- **ID muammosi:** backend UUID ishlatadi, Flutter entity'lari `int id`. `IdRegistry` (`core/network/json_parsers.dart:11-58`) UUID'ni xesh orqali `int` ga aylantiradi va global statik xaritada saqlaydi; to'qnashuvda `id++` (yuklash tartibiga bog'liq). Ehtimollik juda past (~1,4·10¹⁴ oraliq), lekin bu qo'shimcha murakkablik va lokal saqlanadigan ma'lumot (pasport rasmlari, izohlar) shu `int` ga bog'langan (ARX-08).
- **Demo rejim production kodida:** `API_BASE_URL` bo'sh bo'lsa `ApiClient` `DemoAdapter` bilan yaratiladi (`injection.dart:71`, `api_config.dart:17-26`); demo PIN va telefon kodda (`api_config.dart:29-30`). Himoya [F]: `release/mobil-build.ps1:30` va `android/app/build.gradle.kts:34-49` Android release yig'mada bo'sh yoki `https://` siz manzilni `GradleException` bilan to'xtatadi (ataylab demo — `AVTOHISOB_ALLOW_DEMO=1`). iOS yig'ma uchun shunday himoya topilmadi [? 4-faza] (ARX-09).
- **Offline:** `OfflineCache` — oxirgi javoblar JSON faylda (`core/network/offline_cache.dart:11-19`), faqat ko'rish uchun.

### 5.6 Kengayuvchanlik bahosi (arxitektura darajasida, batafsil — 5-faza)

| Jihat | Holat |
|---|---|
| Yangi feature qo'shish | Backend: yangi Nest modul — oson. Mobil: Clean qatlamlar tufayli ko'p fayl, lekin aniq. Veb: `Repository` interfeysi + sahifa — oson |
| Yangi moliyaviy qoida | **Qiyin**: 3 joyda (TS backend, TS veb, Dart mobil) bir xil o'zgartirish va 3 xil test kerak (ARX-01) |
| Salon ma'lumoti o'sishi | Klientlar to'liq yuklaydi — bir necha ming sotuv/to'lovda sekinlashadi, 100 000 yozuvda ishlamay qoladi (ARX-02) |
| Salonlar soni o'sishi | Backend stateless JWT, lekin fayllar lokal diskda, cron har instansiyada, rate-limit va lockout holati xotirada [T: `phoneAttemptsMap` — `auth-lockout.ts`] → gorizontal kengayishdan oldin o'zgartirish kerak |
| Ko'p egasi / egalik o'tkazish | Sxema o'zgarishi kerak (ARX-03) |

---

## 1-faza topilmalari

| ID | Severity | Tavsif | Fayl / dalil | Ta'sir | Tavsiya | Prioritet |
|---|---|---|---|---|---|---|
| INV-01 | **Critical** (loyiha uzluksizligi) | 12-noyabrdan beri uchala repo'da hech narsa commit qilinmagan va **hech bir repo'da remote yo'q**. Commit qilinmagan: 8 migratsiya, admin/staff/public-links modullari, veb admin panel, mobil staff feature | `git status`: ildiz 217, backend 133, veb 85 o'zgargan fayl; `git remote -v` bo'sh | Disk buzilishi, noto'g'ri `git checkout`/`reset` — 3 haftalik ish va migratsiya tarixi yo'qoladi. Production'da migratsiyalar qaysi kod holatiga mosligini kuzatib bo'lmaydi | Foydalanuvchi qarori bilan: commit + yopiq remote (yoki kamida shifrlangan arxiv zaxira) deploydan oldin | P0 |
| ARX-01 | High | Moliyaviy hisob (qarz, nasiya jadvali, kechikish, tannarx, foyda, kassa) uch joyda alohida yozilgan | backend `common/services/sale-summary.*`; veb `src/lib/installment.ts`, `costs.ts`, `kassa.ts`; mobil `features/sales/domain/logic/installment.dart`, `features/costs/domain/logic/costs.dart`, `features/reports/domain/logic/reports_summary.dart` | Bitta joyda o'zgarish qolganlarida unutilsa, veb/mobil/push/ochiq havola har xil qarz ko'rsatadi — moliyaviy chalkashlik | Yagona manba: backend hisoblagan `summary`ni API orqali berish, klientlar faqat ko'rsatsin; o'tish davrida umumiy test vektorlari (bir xil JSON fixture'lar uchala test to'plamida). Formulalar ekvivalentligi — 2-faza | P1 |
| ARX-02 | High | Klientlar har yangilanishda salonning barcha mashina/sotuv/to'lovlarini yuklaydi va xotirada hisoblaydi | `frontend/src/api/remote.ts:84-90`; `frontend/src/api/http.ts:311-316,373-388`; `lib/features/sales/data/datasources/sales_remote_data_source.dart:51,95`; `lib/core/network/api_client.dart:105-116` | Ma'lumot o'sishi bilan trafik va kutish chiziqli o'sadi; 100 000 yozuvdan keyin ilova ma'lumot ko'rsatmaydi; fokus/amal sayin qayta yuklash backend yukini oshiradi | Server tomonda agregatlar va sahifalangan ro'yxatlar; klientda faqat ko'rinayotgan sahifa. Qisqa muddatda — `updated_since` bilan inkremental yuklash | P1 (o'sishdan oldin) |
| ARX-03 | Medium | Egasi akkaunti salon (tenant) yozuvining o'zida | `backend/prisma/schema.prisma:53-100`; eski `ADMIN` roli `staff-access.helper.ts:16` | Egalikni o'tkazish, ikkinchi egasi, egasining shaxsiy sozlamalari — sxema migratsiyasisiz imkonsiz; rol modeli chalkash (`Role` enum: `OWNER`/`ADMIN`, xodim — boshqa jadval) | Hozircha foydalanuvchi qaroriga mos; kelajakda `users` + `memberships(role)` modeliga o'tish rejasini hujjatlash | P3 |
| ARX-04 | Medium [?] | Mashina tannarxi "Mashina olingan narxi" degan sarlavhali xarajat yozuvi orqali aniqlanadi; `cars.price` ustuni ham mavjud | `schema.prisma:155,337`; `staff-access.helper.ts:56-63` | Sarlavha matniga bog'liq identifikatsiya: bir nechta shunday yozuv, katta-kichik harf/bo'sh joy farqi yoki tarjima foydani buzishi mumkin; ikkita "narx" manbai | 2-fazada formula tekshiriladi; uzoq muddatda `cars.purchase_price` alohida ustun yoki `car_expenses.kind` enum | P2 |
| ARX-05 | Low | `common/` qatlami `modules/` ga bog'liq (teskari yo'nalish) | `backend/src/common/strategies/jwt.strategy.ts:7-8`; `common/services/sale-summary.loader.ts:2` | Modul chegaralari xira; kelajakda sikl xavfi | `auth-tokens`/`dealership-access` ni `common/auth/` ga ko'chirish | P3 |
| ARX-06 | Low | Backendda repository qatlami yo'q, servislar Prisma so'rovlari va biznes qoidalarni aralash yozadi | masalan `backend/src/modules/sales/sales-create.ts`, `payments-create.ts` | Hozirgi hajmda maqbul; testlarda Prisma mock qilinadi. O'sishda biznes qoidalarni qayta ishlatish qiyinlashadi | Majburiy emas; sof hisoblarni `*.calc.ts` uslubida ajratishni davom ettirish (`sale-summary.calc.ts` yaxshi namuna) | P3 |
| ARX-07 | Low | Flutter UI'da service locator to'g'ridan-to'g'ri ishlatilgan (o'z qoidasiga zid) | `lib/features/cars/presentation/widgets/car_photos_section.dart:42,51,90,110`; `car_photo_image.dart:25` | Widget testlarida GetIt'ni sozlash shart; DI izchil emas | Use case'larni `AppScope` orqali uzatish | P3 |
| ARX-08 | Low | UUID → `int` xesh xaritasi (`IdRegistry`), global statik holat, tartibga bog'liq to'qnashuv yechimi | `lib/core/network/json_parsers.dart:11-58` | Juda kam ehtimolli, lekin to'qnashuvda lokal saqlangan pasport rasmi/izoh boshqa yozuvga bog'lanishi mumkin; testlarda global holatni tozalash kerak | Entity'larda `String id` ga o'tish (katta refaktor) yoki to'qnashuvni log qilish | P3 |
| ARX-09 | Low | Demo "soxta server" va demo kirish ma'lumotlari production binariga kiradi; bo'sh `API_BASE_URL` bilan yig'ilgan ilova jim demo rejimda ishlaydi | `lib/core/di/injection.dart:71`; `lib/core/network/api_config.dart:17-30`; himoya `release/mobil-build.ps1:30` | Noto'g'ri yig'ilgan APK mijozga berilsa, u haqiqiy ma'lumot o'rniga demo ma'lumot bilan ishlaydi (ma'lumot serverga yetmaydi) | Android himoyasi bor (`android/app/build.gradle.kts:34-49`). iOS uchun ham shunday tekshiruv (Xcode build phase); uzoq muddatda demo kodni alohida flavor'ga ajratish | P3 |
| INV-02 | Low | Ishlatilmaydigan bog'liqlik va konfiguratsiya: global `CacheModule` (hech qayerda `CACHE_MANAGER` yo'q); `cupertino_icons`; `.env.example` va `release/server.env.template` da `ADMIN_*` o'zgaruvchilar yo'q (faqat `DEPLOY.md` da) | `backend/src/app.module.ts:42-49`; `pubspec.yaml`; `backend/src/modules/admin/admin-config.ts:3-6` | O'lik konfiguratsiya; serverga chiqishda admin panel shablon bo'yicha sozlanmasa ishlamaydi | CacheModule va `cupertino_icons` ni olib tashlash; shablonlarga `ADMIN_*` qo'shish | P3 (shablon — P2) |
| INV-03 | Low | CI/CD nomuvofiq: backend workflow `production`, `test` va AvtoDiler'dan qolgan `abdulboriy-mahamatjanov` branchlarida ishlaydi, repo esa `avtohisob` branchida va remote yo'q; veb CI `main/master`, Node 20 (backend 22); Flutter repo'da CI yo'q | `backend/.github/workflows/deploy.yml:5-12`; `frontend/.github/workflows/deploy.yml:3-25` | CI hozir hech qachon ishga tushmaydi; deploy qo'lda | 5-fazada batafsil; branch nomlarini to'g'rilash, Flutter uchun `analyze` + `test` CI | P2 |
| INV-04 | Info | Ishchi qoldiqlar va eskirgan hujjatlar: `backend/be.log`, `backend/tsconfig.e2echeck.tmp.tsbuildinfo`, `flutter_01.log`, `flutter_02.log`, `release/AvtoHisob-1.5.3.apk` (AvtoDiler versiyasi), `docs/BACKEND-AI-PROMPT-v1.3…v1.7.1.md` va boshqa eski prompt/vazifa fayllari; `package.json` da `author: "Antigravity Architecture Team"`; `prisma:push` va `prisma:reset` skriptlari (prod'da xavfli) | yuqoridagi yo'llar; `backend/package.json:24-25` | Chalkashlik; `prisma:reset` prod'da tasodifan yurgizilsa baza o'chadi | Eski hujjatlarni `docs/archive/` ga; prod skriptlaridan `reset`/`push` ni olib tashlash yoki himoyalash | P3 |

### Keyingi fazalarga topshiriladigan savollar
1. **2-faza:** ARX-01 formulalarining backend ↔ veb ↔ mobil ekvivalentligi (raqamli misol bilan); ARX-04 tannarx manbai; `payments(dealership_id, idempotency_key)` unique emas — idempotentlik poygasi; `receipt_counter` va `receiptNumber` unique emasligi; `Payment.currency/exchange_rate` "faqat dollar" bilan qanday ishlatilmoqda; `accountant_telegram_chat_id` ishlatiladimi.
2. **3-faza:** mock kodi production bundle'ga tushadimi; `savePdf`/`saveWord` qaysi biri ishlatiladi; `sw.js` keshlash siyosati.
3. **4-faza:** iOS'da demo himoyasi; `flutter_tts` qayerda; offline kesh shifrlanmaganmi (pasport ma'lumotlari).
4. **5-faza:** pm2 va systemd — qaysi biri; tokenlar `localStorage` da; CSP o'chiq; lockout holati xotirada (ko'p instansiya); fayllar lokal diskda.
