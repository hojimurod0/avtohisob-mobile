# 1-bosqich — Kashfiyot (texnik xarita)

Sana: 2026-12-02. Usul: faqat o'qish (`ls`, `find`, `wc -l`, `grep`, manifestlar). Hech qanday build/test/static analiz **ishga tushirilmagan** (bu 6-bosqich ishi). Loyiha fayllari o'zgartirilmagan.

## 1. Repozitoriyalar va papkalar

Ish papkasi `C:\Users\user\Desktop\AvtoHisob` ichida **3 ta alohida git repo**:

| Repo | Yo'l | Joriy branch | Commitlar | Vazifa |
|---|---|---|---|---|
| Mobil (ildiz) | `/` | `docs/qollanma-video` (asosiy: `main`) | 18 | Flutter ilova + hujjatlar (`docs/`), reliz (`release/`), video qo'llanma |
| Backend | `backend/` | `avtohisob` | 72 | NestJS API |
| Veb | `frontend/` | `avtohisob` | 7 | React diler ilovasi + `/admin` panel + `/q/<token>` ochiq sahifa |

Ildizdagi boshqa papkalar: `android/ ios/ web/ windows/ linux/ macos/` (Flutter platformalari), `assets/` (ikonka, Onest shrifti), `env/` (`example.json`, `prod.json` — dart-define fayllari, `prod.json` repoda, qiymatlari bo'sh), `release/` (APK'lar + reliz qo'llanmalari; gitga kirmagan), `qollanma-video/` (mp4 + skriptlar), `docs/` (rejalar, API hujjati, audit), `flutter_01.log`, `flutter_02.log` (ildizda qolgan log fayllar — kuzatuv).

## 2. Haqiqiy stek

| Qatlam | Texnologiya (manifestdan) |
|---|---|
| Backend | Node 22 (CI), NestJS 12, Express 5, TypeScript 6, Pure ESM (`"type":"module"`), pnpm |
| ORM / baza | Prisma 7.10 (`prisma-client-js` + `@prisma/adapter-pg`, `pg` 8), PostgreSQL 15+ |
| Auth | `@nestjs/jwt`, `passport-jwt`, `bcrypt` 6; alohida admin JWT (`ADMIN_JWT_SECRET`) |
| Xavfsizlik/infra | `helmet`, `compression`, `@nestjs/throttler` (global `CustomThrottlerGuard`), CORS whitelist, `trust proxy` |
| Boshqa | `@nestjs/schedule` (cron), `@nestjs/terminus` (health), `@nestjs/swagger` (`/api/docs`, Basic-auth), `@nestjs/cache-manager`, `multer` (yuklash), `exceljs` + `officecrypto-tool` (Excel eksport, parol bilan), `firebase-admin` (push) |
| Backend test/lint | Vitest 4 (+coverage-v8), supertest, oxlint, prettier |
| Veb | React 18.3, React Router 6.26, TypeScript 5.5, Vite 5.4, `lucide-react`; **state kutubxonasi yo'q** (React Context: `src/store/*`), **HTTP kutubxonasi yo'q** (o'z `fetch` o'rami `src/api/http.ts`), CSS — oddiy fayllar |
| Veb test | Vitest 2.1 (5 ta test fayli `src/__tests__/`) |
| Mobil | Flutter, Dart SDK `>=3.8.0`, `flutter_bloc` 9 + `equatable`, `get_it` 9 (qo'lda DI), `dio` 5, `flutter_secure_storage`, `shared_preferences`, `json_serializable` (6 ta `*.g.dart`), `firebase_messaging`, `flutter_local_notifications`, `flutter_tts`, `image_picker`, `share_plus`, `url_launcher` |
| Mobil test/lint | `flutter_test`, `bloc_test`, `flutter_lints` 6 + `strict-casts`, `strict-raw-types` |
| Deploy | Backend: GitHub Actions → SSH → PM2 (`ecosystem.config.cjs`, 1 instance, 1G limit), nginx HTTPS. Veb: GitHub Actions → Vercel (`vercel.json` rewrite'lari) yoki nginx (`frontend/deploy/nginx*.conf`). Mobil: `release/mobil-build.ps1` (qo'lda) |

## 3. Arxitektura va pattern'lar

```
 Flutter mobil ─┐                         ┌─ PostgreSQL (Prisma)
 React veb ─────┼─ HTTPS /api/v1 ─ NestJS ┼─ disk: UPLOAD_DIR, storage/passports
 /admin panel ──┤  (nginx/Vercel proxy)   └─ Firebase (FCM push)
 /q/<token> ────┘  (ochiq, loginsiz)
```

- **Multi-tenant**: bitta baza, har jadvalda `dealershipId` (Dealership, SaleSchedule'dan tashqari). Ijara izolatsiyasi — servis qatlamida (`dealership-access.ts`, `CurrentDealership` dekorator). Tekshiruv — 2/3-bosqich.
- **Backend**: modul-per-domen (NestJS). Katta servislar yordamchi fayllarga bo'lingan (`sales-create.ts`, `sales-legacy.ts`, `payments-create.ts`, `*-format.ts`). Global: `TransformInterceptor` (javob o'rami), `HttpExceptionFilter` + `prisma-error.mapper`, `ValidationPipe` (custom factory), `request-logger.middleware` (+`log-redact`), `snake-case.helper` (javob kalitlari).
- **Rollar**: `owner`/`staff` (`RolesGuard`, `@Roles('owner')`, `@StaffAccess`, `staff-response.interceptor`). Super-admin — alohida `AdminGuard` + admin JWT, ixtiyoriy IP whitelist.
- **Veb**: `pages/` + `components/` + `store/` (Context) + `api/` (`remote.ts` haqiqiy, `mock.ts` — `VITE_MOCK` rejimi) + `lib/` (sof hisob-kitob funksiyalari). Admin — lazy chunk (`/admin`), ochiq sahifa — alohida entry `q.html` → `src/public/`.
- **Mobil**: Clean Architecture uslubi — `features/<f>/{data,domain,presentation}`, `core/` (network, di, widgets, theme, demo). BLoC/Cubit (15 ta), `get_it` (`core/di/injection.dart`, ~67 register). Offline kesh — fayl asosida (`core/network/offline_cache.dart`, `path_provider`); lokal baza (sqflite/hive/drift) yo'q. Demo rejim — `core/demo/` (dio adapter, `http://demo.local`).

## 4. Hajm (qatorlar, `wc -l`)

| Qism | Fayllar | Qator |
|---|---|---|
| Backend `src` (spec'siz) | ~150 `.ts` | 14 150 |
| Backend testlar | 17 spec + 1 e2e | 4 064 (+29) |
| Veb `src` | 98 fayl | 14 021 (`.ts/.tsx`) |
| Mobil `lib` | ~250 `.dart` | 27 118 |
| Mobil `test` | 52 `*_test.dart` (58 `.dart`) | — |

Eng katta fayllar: backend `auth.service.ts` 459, `sales.service.ts` 407, `cars.service.ts` 401; veb `api/remote.ts` 441, `api/mock.ts` 417, `store/app.tsx` 363; mobil `contract_money.dart` 402, `car_form_screen.dart` 391.

## 5. Backend modullari

| Modul | Vazifa |
|---|---|
| `auth` | login/refresh/logout/me/parol; lockout (`auth-lockout.ts`), xodim PIN-login (`staff-auth.ts`), ro'yxatdan o'tish (`ALLOW_REGISTRATION`) |
| `admin` | super-admin: salonlar CRUD, blok/to'lov muddati, parol tiklash, statistika |
| `staff` | salon xodimlari (rol `staff`), PIN |
| `cars` | ombor, xarajatlar, rasm galereyasi, sotuvchi pasport rasmlari |
| `sales` | sotuv (naqd/nasiya), preview, legacy (eski qarzlar), bekor qilish, pasport, jadval, maintenance migratsiyalar |
| `payments` | to'lov qabul qilish (idempotency), preview, void, chek, push |
| `clients` | mijozlar, qarzdorlar |
| `reports` | kassa, bugungi to'lovlar, oy, muddati o'tganlar |
| `overheads` | umumiy (salon) xarajatlar |
| `notifications` | ichki bildirishnomalar + `@Cron('*/5 * * * *')` eslatmalar |
| `devices` + `firebase` | FCM tokenlar, push |
| `public-links` | mijozga ochiq qarz havolasi (token) |
| `settings` | salon sozlamalari |
| `sync` | mobil offline ma'lumotni import qilish |
| `health` | `/health` (DB, disk) |
| `common` | guard/filter/interceptor/helper, `sale-summary` (qarz hisobi), `passport-storage`, `token.service` |

`CacheModule` `app.module.ts` da ro'yxatdan o'tgan, lekin hech bir servis `CACHE_MANAGER` ni ishlatmaydi (kuzatuv, 2-bosqichda tasdiqlansin).

## 6. API endpointlar (prefiks `/api/v1`; JWT — default, belgilanganlari boshqacha)

| Controller | Endpointlar |
|---|---|
| `auth` | `POST register` (Public), `POST login` (Public, 10/min), `POST refresh` (Public), `GET me`, `POST logout`, `PUT change-password` |
| `admin` (AdminGuard) | `POST auth/login` (10/min), `GET/POST dealerships`, `PATCH dealerships/:id`, `POST dealerships/:id/reset-password`, `GET stats` |
| `cars` | `GET/POST cars`, `GET/PUT cars/:id`, `DELETE cars/:id` (owner), `GET/POST cars/:id/expenses`, `GET expenses`, `DELETE expenses/:expenseId`, `POST/GET cars/:id/passport-photo[-back]` |
| `car-photos` | `GET/POST cars/:id/photos`, `GET/DELETE cars/:id/photos/:photoId` |
| `sales` | `GET sales`, `POST sales/preview`, `POST sales/legacy`, `POST sales`, `GET sales/:id`, `POST sales/:id/cancel` (owner), `GET sales/:id/report-text`, `PUT sales/:id/passport`, `POST/GET sales/:id/passport-photo[-back]`, `POST sales/migrate-passport`, `POST sales/migrate-legacy` (owner + MaintenanceGuard) |
| `payments` | `GET sales/:id/payments`, `POST sales/:id/payments/preview`, `POST sales/:id/payments`, `POST payments/:id/void` (owner), `GET payments`, `GET payments/:id/receipt` |
| `public-links` | `POST/DELETE sales/:id/public-link`; `GET public/sales/:token` (loginsiz, 20/min) |
| `clients` | `GET clients`, `GET debtors` |
| `reports` | `GET reports/cash`, `reports/today-payments`, `reports/month`, `reports/overdue` |
| `overheads` | `GET/POST overheads`, `DELETE overheads/:id` |
| `notifications` | `GET notifications`, `GET unread-count`, `POST :id/read`, `POST read-all` |
| `devices` | `POST devices`, `DELETE devices/:token` (OptionalJwt) |
| `settings` | `GET settings`, `PUT settings` (owner) |
| `staff` | `GET/POST staff`, `PATCH staff/:id`, `POST staff/:id/reset-pin` (controller'da `@Roles` yo'q — owner tekshiruvi servisda bo'lishi kerak, 3-bosqichda tasdiqlansin) |
| `sync` | `POST sync/import` |
| `health` | `GET health` (Public) |

Swagger: `/api/docs` (prod'da `SWAGGER_USER/PASSWORD` bo'lmasa yopiq). Statik: `/uploads` (veb proksi orqali). Mavjud API hujjati: `docs/API-v2-xodimlar-havola.md`.

## 7. Baza (Prisma)

`backend/prisma/schema.prisma` — 361 qator, 13 model, 8 enum, 25 ta `@@index/@@unique`.
Modellar: `Dealership`(34 maydon), `Staff`, `RefreshToken`, `Car`, `Sale`(39), `Payment`(21), `SaleSchedule`, `DeviceToken`, `Notification`, `AuditLog`, `CarExpense`, `Overhead`, `CarPhoto`. Enumlar: `Role, CarStatus, SaleType, SaleStatus, PaymentKind, PaymentMethod, DealershipStatus, DevicePlatform`.
Migratsiyalar: 20 ta (`20261017…` → `20261202100000_staff_and_public_links`; oxirgisi lokal bazaga hali qo'llanmagan — 00-PLAN bo'yicha). `prisma.config.ts` da `DATABASE_URL` bo'lmasa default `postgres:postgres@localhost` ga tushadi (kuzatuv).

## 8. Konfiguratsiya va env

**Backend** (`.env.example` repoda; `.env` gitignore'da). Kodda o'qiladigan o'zgaruvchilar:
`PORT, NODE_ENV, APP_URL, DOMAIN, ALLOWED_ORIGINS, DATABASE_URL, SOURCE_DATABASE_URL, DB_STATEMENT_TIMEOUT_MS, JWT_ACCESS_TOKEN_SECRET_KEY, JWT_ACCESS_TOKEN_EXPIRES_IN, JWT_REFRESH_TOKEN_SECRET_KEY, JWT_REFRESH_TOKEN_EXPIRES_IN, JWT_REFRESH_TOKEN_DAYS, ADMIN_LOGIN, ADMIN_PASSWORD_HASH, ADMIN_JWT_SECRET, ADMIN_ALLOWED_IPS, ADMIN_PASSWORD, ALLOW_REGISTRATION, ENABLE_MAINTENANCE_ENDPOINTS, SWAGGER_USER, SWAGGER_PASSWORD, THROTTLE_TTL, THROTTLE_LIMIT, TRUST_PROXY, UPLOAD_DIR, CACHE_TTL, LOG_FORMAT, HEALTH_DISK_MIN_FREE_MB, FIREBASE_PROJECT_ID, FIREBASE_CLIENT_EMAIL, FIREBASE_PRIVATE_KEY, FIREBASE_SERVICE_ACCOUNT_JSON, FIREBASE_SERVICE_ACCOUNT_PATH`. Markaz: `src/config/app-config.service.ts` (270 qator), admin — `admin-config.ts`.

**Veb**: `VITE_API_URL`, `VITE_API_V2`, `VITE_API_PASSPORT`, `VITE_MOCK`, `BACKEND_URL` (Vite proksi). Fayllar: `.env`, `.env.example`, `.env.localtest`, `.env.mock` — repoda faqat `.env.example`. Dev port 5190, preview 4190. `vercel.json` da backend domeni hali `BACKEND_DOMAIN_NI_YOZING` (to'ldirilmagan).

**Mobil**: `--dart-define-from-file=env/prod.json` → `API_BASE_URL`, `WEB_URL` (`api_config.dart:16`, `app_info.dart:10`). `prod.json` repoda, qiymatlari bo'sh. Firebase konfig fayllari (`google-services.json`, `GoogleService-Info.plist`) yo'q. Android: `applicationId uz.avtohisob.mobile`, SDK — Flutter default'lari, release kaliti bo'lmasa **debug imzo bilan** build qilinadi (`android/app/build.gradle.kts:96`, 5-bosqichda baholansin). iOS deployment target 15.0.

## 9. Build va deploy

- Backend: `pnpm build` (nest) → `node dist/main.js` (PM2). CI `backend/.github/workflows/deploy.yml`: install → prisma generate → build → `pnpm test` → SSH deploy. CI pnpm **9**, `DEPLOY.md` esa pnpm **10** va `pnpm-workspace.yaml` dagi `allowBuilds` (pnpm 10 xususiyati) — nomuvofiqlik ehtimoli (tasdiqlanmagan). CI'da lint va e2e yo'q.
- Veb: `tsc --noEmit && vite build` (2 entry: `index.html`, `q.html`). CI `frontend/.github/workflows/deploy.yml`: Node 20, typecheck + build → Vercel. **Vitest CI'da ishlamaydi.**
- Mobil: CI yo'q; `release/mobil-build.ps1`, `release/MOBIL-RELIZ.md`.
- Zaxira: `backend/scripts/backup/` (`db-backup.sh`, `restore.sh`, `restore-dealer.mjs`, eksport/viewer). Diler CLI: `scripts/dealers*`, admin hash: `scripts/admin-hash.mjs`.
- Hujjatlar: `backend/DEPLOY.md` (server, nginx, zaxira, yangilash), `release/SERVERGA-CHIQARISH.md`.

## 10. Test infratuzilmasi (sanoq, ishga tushirilmagan)

| Qism | Konfig | Testlar |
|---|---|---|
| Backend unit | `vitest.config.ts` (`src/**/*.spec.ts`, `scripts/**/*.spec.mjs`) | 17 spec + `dealers.spec.mjs`; asosan sales/payments/staff/admin/hardening |
| Backend e2e | `vitest.e2e.config.ts` | 1 fayl (29 qator) — amalda yo'q darajada |
| Veb | vitest | 5 fayl (`lib/` funksiyalari); komponent testlari yo'q |
| Mobil | flutter_test + bloc_test | 52 test fayli (`test/core, data, domain, presentation, helpers, preview, support`) |

## 11. Monitoring va log

- `request-logger.middleware.ts` + `log-redact.helper.ts` (maxfiy maydonlarni yashirish), `LOG_FORMAT` (json/matn).
- PM2 loglari `backend/logs/`; `/health` (terminus: DB + disk `HEALTH_DISK_MIN_FREE_MB`).
- `AuditLog` modeli (admin amallari: `ADMIN_CREATE/BLOCK/UNBLOCK/...`).
- Tashqi APM/xato kuzatuvi (Sentry va h.k.), metrikalar — **yo'q**. Mobilda crash reporting yo'q.

## 12. Keyingi bosqichlar uchun belgilangan kuzatuvlar (tasdiqlanmagan)

1. `staff.controller.ts` — `@Roles('owner')` yo'q; xodim boshqa xodim yarata oladimi — 3-bosqich.
2. `CacheModule` ulangan, ishlatilmaydi — 2-bosqich.
3. `prisma.config.ts` default DB URL; `express.json` limiti 10mb (`main.ts:61`) — 3-bosqich.
4. Backend repo'da `uploads/` ichida 3 ta papka va `be.log` (gitignore'da, lekin diskda) — 6-bosqich (infra).
5. Android release'ning debug imzoga tushishi — 5-bosqich.
6. CI: veb testlari va backend lint/e2e ishlamaydi; pnpm 9 vs 10 — 6-bosqich.
7. Veb `api/mock.ts` + `mockSeed.ts` prod bundle'ga kirishi mumkinmi (`VITE_MOCK`) — 4-bosqich.
8. Mobil `sync` (offline import) ↔ backend `sync/import` mosligi va idempotentlik — 2/5/6-bosqich.
