# AvtoHisob — to'liq texnik audit: yakuniy hisobot (PART 10)

Sana: 2026-12-02. Asos: `docs/audit/01…06-*.md` (har bir topilmaning to'liq tafsiloti — joy, ildiz sabab, tavsiya, tekshirish usuli — o'sha fayllarda; bu yerda yig'ma va ustuvorlik). Ko'rilgan holat: uchala repoda **ishchi daraxt** — backend `0b35189`, veb `421462e`, mobil `4b0d988`, ustiga commit qilinmagan o'zgarishlar (veb ~30, mobil 122 o'zgargan + ~54 yangi fayl).
Audit faqat o'qish rejimida bajarildi: loyiha kodi, `.env`, loyiha bazasi o'zgartirilmadi, commit qilinmadi. Jonli testlar faqat scratchpad'dagi vaqtinchalik bazada (6-bosqich B).

Jiddiylik: **P0** — kritik, darhol; **P1** — MVP/production'dan oldin; **P2** — relizdan keyin tez orada; **P3** — kelajak/yaxshilash.
Topilma ID'lari: `A/B/D/L/P` — backend arxitektura/baza/mantiq (02), `S` — xavfsizlik (03), `W` — veb (04), `M` — mobil (05), `C/Q/I/T/R` — moslik/sifat/infra/jonli (06).

---

## A. Qisqa xulosa

| Ko'rsatkich | Baho |
|---|---|
| Umumiy sog'lik | **Yaxshi.** P0 yo'q. 473 test yashil (194 + 15 + 264), lint/typecheck/`flutter analyze` toza, migratsiya drifti yo'q, IDOR jonli testda topilmadi |
| MVP tayyorligi | **Tayyor — kichik va o'rta salonlar uchun** (taxminan bir ro'yxatda 5 000 yozuvgacha), **S-1 tuzatilgach** va ishchi daraxtlar commit qilingach |
| Production tayyorligi (ko'p salonli bitta server, o'sish bilan) | **Hali yo'q.** Katta ma'lumotga tayyorlik past (W-1, M-1, P-1 jonli tasdiqlangan), monitoring va xavfsiz deploy yo'q (I-1, I-3), server darajasidagi tekshiruvlar bajarilmagan (S-4, W-5, D-9) |

**Asosiy xavflar (jonli dalil bilan):**
1. **S-1 (P1)** — egasi/xodim 4 xonali PIN bilan kiradi: tarqatilgan hujum ~1 150–1 440 PIN/sutka tekshiradi (butun maydon ~7 kunda), begona odam 15 so'rov bilan egasini 15 daqiqaga bloklaydi (DoS). Jonli tasdiqlangan.
2. **W-1 (P1)** — veb har yuklashda butun portfelni oladi; biror ro'yxat (amalda to'lovlar) **>10 000** bo'lsa ilova **har safar** 429 bilan ochilmaydi (33 000 to'lovda tasdiqlangan).
3. **M-1 (P1)** — mobil har yozuvdan keyin butun portfelni qayta yuklaydi; to'lovlar >5 000 bo'lsa bir daqiqada ikkinchi yuklash 429 bilan yiqiladi.
4. **B-1 (P1)** — `POST /sync/import` barcha biznes qoidalarini chetlab o'tadi (mashina holati, ortiqcha to'lov, mijoz yuborgan `status`), hech bir klient ishlatmaydi — o'lik, lekin ochiq yo'l.
5. **P-1 (P2, kuchaygan)** — hisobotlar butun portfelni xotirada hisoblaydi: 3 000 shartnomada 1,5–1,9 s, parallel so'rovlarda RSS 944 MB (PM2 limiti 1 GB), `/health` 503 va **boshqa salonlar sekinlashadi**.
6. **L-3 (P2)** — `void` ‖ oxirgi to'lov poygasi: qarzi bor shartnoma `CLOSED` bo'lib, qarzdorlar ro'yxatidan "yo'qoladi" (deterministik takrorlangan).

**Kuchli tomonlar:** moliyaviy yadro (BigInt butun dollar, foizsiz nasiya, qoldiq oxirgi oyga, oy oxiri qisqartirish, Toshkent sanasi, FIFO) uch platformada formula bo'yicha aynan bir xil; to'lovda qator qulfi + `Idempotency-Key`; tenant izolatsiyasi izchil; refresh token faqat xeshi bilan; production'da zaif sozlama bilan server ishga tushmaydi; mobil — Clean Architecture + BLoC, faqat HTTPS, secure storage.

---

## B. To'liq stek

| Qatlam | Texnologiya |
|---|---|
| **Backend** | Node 22, NestJS 12, Express 5, TypeScript 6 (Pure ESM), pnpm; `@nestjs/jwt` + `passport-jwt`, `bcrypt` 6; `helmet`, `compression`, `@nestjs/throttler` 6.7, `@nestjs/schedule` (cron), `@nestjs/terminus` (health), `@nestjs/swagger`, `multer`, `exceljs` + `officecrypto-tool`, `firebase-admin` (FCM). Test: Vitest 4, supertest, oxlint, prettier |
| **Veb** | React 18.3, React Router 6.26, TypeScript 5.5 (strict), Vite 5.4 (2 entry: `index.html`, `q.html`), `lucide-react`; state — React Context, HTTP — o'z `fetch` o'rami, CSS — oddiy fayllar, PWA (`sw.js` + IndexedDB). Test: Vitest 2.1 |
| **Flutter** | Flutter 3.41.6, Dart ≥3.8; `flutter_bloc` 9 + `equatable`, `get_it` 9 (qo'lda DI), `dio` 5, `json_serializable` (6 ta `.g.dart`), `flutter_secure_storage`, `shared_preferences`, `firebase_messaging`, `flutter_local_notifications`, `image_picker`. Test: `flutter_test`, `bloc_test`; lint `flutter_lints` 6 + `strict-casts/raw-types` |
| **Baza** | PostgreSQL 15+, Prisma 7.10 (`@prisma/adapter-pg`), 13 model, 8 enum, 25 indeks/unique, 20 migratsiya |
| **Infra** | Bitta server: nginx (HTTPS) → PM2 (`instances: 1`, `max_memory_restart: 1G`) → Node `:4000`; disk: `UPLOAD_DIR`, `storage/passports`; Firebase FCM; veb — nginx yoki Vercel (qaysi biri haqiqiy — tasdiqlanmagan) |
| **DevOps** | GitHub Actions: backend (install → prisma generate → build → unit test → SSH deploy `git reset --hard` + `migrate deploy` + `pm2 reload`), veb (typecheck + build → Vercel). Mobil — CI yo'q, `release/mobil-build.ps1` qo'lda. Zaxira — `scripts/backup/db-backup.sh` (pg_dump + uploads + GPG + sha256, cron) |

---

## C. Arxitektura

```
                         ┌──────────────────────── bitta server ─────────────────────────┐
 Flutter mobil ──┐       │                                                                │
 (BLoC, Dio,     │       │  nginx (TLS) ──► NestJS /api/v1  (PM2, 1 jarayon, 1 GB limit)  │
  offline JSON)  │ HTTPS │     │  requestLogger → helmet → CORS → ValidationPipe          │
 React veb ──────┼──────►│     │  → global Throttler (100/daq, foydalanuvchi × handler)   │
 (Context,       │       │     │  → JwtAuthGuard/@OwnerOnly (har controller'da) | Admin   │
  IndexedDB)     │       │     │  → servislar (Prisma to'g'ridan) → sale-summary (yadro)  │
 /admin panel ───┤       │     │  → StaffResponseInterceptor (tannarx/foydani kesish)     │
 /q/<token> ─────┘       │     ├──► PostgreSQL (multi-tenant: har jadvalda dealershipId)  │
 (loginsiz)              │     ├──► disk: uploads/, storage/passports/                    │
                         │     └──► cron */5 daq → eslatmalar → Firebase FCM ──► telefon  │
                         └────────────────────────────────────────────────────────────────┘
```

- **Backend:** modul-per-domen (17 modul), repository qatlamisiz (shu hajm uchun maqbul), katta servislar sof funksiyali fayllarga bo'lingan (`sales-create.ts`, `payments-create.ts`). Moliyaviy hisob bitta joyda — `common/services/sale-summary.*`, hamma hisobot shundan foydalanadi. Sirkulyar bog'liqlik yo'q.
- **Veb:** `pages → components → store (Context) → api (Repository: remote | mock) → lib (sof hisob)`. Arxitektura "hammasini yukla va klientda hisobla" (W-1, W-2).
- **Mobil:** feature-first Clean Architecture (`features/<f>/{data,domain,presentation}`), use case'lar, 17 BLoC/Cubit, global `DataChanges` signali har yozuvdan keyin to'liq qayta yuklaydi (M-1).
- **Asosiy arxitektura kamchiligi:** qarz/kechikish/foyda **uch joyda** (backend, veb, mobil) mustaqil hisoblanadi; mijozlar server `summary`, `/reports/*`, sahifalashdan foydalanmaydi → katta ma'lumot muammolarining (W-1, M-1) ildizi va drift xavfi (C-3).

---

## D. Fayl tuzilishi

```
AvtoHisob/                         ← mobil repo (Flutter), branch docs/qollanma-video
├── lib/
│   ├── app/                       ← ilova qobig'i, lifecycle, push ro'yxatdan o'tish
│   ├── core/                      ← network (ApiClient, interceptor'lar, OfflineCache, IdRegistry),
│   │                                di/injection.dart, demo/, widgets, theme, utils/dates.dart
│   └── features/{auth,cars,clients,costs,notifications,reminders,reports,sales,settings,staff}/
│       └── {data,domain(logic,usecases,entities),presentation(bloc,screens,widgets)}
├── test/                          ← 52 test fayli (264 test)
├── android/ ios/ web/ …           ← platformalar; env/prod.json (dart-define, qiymatlar bo'sh)
├── docs/                          ← rejalar, API hujjati, audit/
├── release/                       ← APK'lar, reliz qo'llanmalari (gitga kirmaydi)
├── backend/                       ← alohida repo (NestJS), branch avtohisob
│   ├── src/modules/{auth,admin,staff,cars,sales,payments,clients,reports,overheads,
│   │               notifications,devices,firebase,public-links,settings,sync,health}
│   ├── src/common/                ← guard/filter/interceptor/helper, sale-summary, passport-storage
│   ├── src/config/                ← app-config.service.ts, admin-config.ts
│   ├── prisma/                    ← schema.prisma, 20 migratsiya
│   ├── scripts/                   ← backup/, dealers*, admin-hash
│   └── test/                      ← e2e (1 test)
└── frontend/                      ← alohida repo (React), branch avtohisob
    ├── src/{pages,components,store,api,lib,admin,public}/
    ├── src/__tests__/             ← 5 fayl (15 test)
    └── deploy/ (nginx*.conf), vercel.json, public/sw.js
```

---

## E. Backend topilmalari

| ID | Jiddiylik | Qisqacha | Joy | Holat |
|---|---|---|---|---|
| B-1 | **P1** | `sync/import` qoidalarni chetlab o'tadi (holat, ortiqcha to'lov, `status/financed` mijozdan), qulfsiz idempotentlik xaritasi; klientlar ishlatmaydi | `src/modules/sync/sync.service.ts` | kod; eski APK'lar chaqirmasligi tasdiqlangan (05) |
| L-3 | P2 | `void` sotuv qatorini qulflamaydi → qarzli shartnoma `CLOSED`, `/debtors` dan yo'qoladi | `payments.service.ts:117-189` | **jonli tasdiqlangan** (06 §10.1b) |
| P-1 | P2 | Hisobotlar, `clients`, `debtors`, cron butun portfelni xotirada hisoblaydi; `clients` sahifalashsiz | `reports.service.ts`, `clients.service.ts` | **jonli: 1,5–1,9 s, RSS 944 MB, health 503** |
| L-2 | P2 | Foyda backendda yo'q; tannarx `CarExpense.title === "Mashina olingan narxi"` matni bo'yicha | `staff-access.helper.ts:52-58` | kod |
| A-3 | P2 | Sotuv yaratishning 3 yo'li (`/sales`, `/sales/legacy`, `/sync/import`), invariantlar har xil | `sales-create.ts`, `sales-legacy.ts`, `sync.service.ts` | kod |
| D-1 | P2 | Bazada `CHECK` cheklovlar yo'q (summa > 0, boshlang'ich ≤ narx, oylar 0–120) | `prisma/migrations/*` | kod |
| D-3 | P2 | `AuditLog` da actor yo'q; xarajat/umumiy xarajat o'chirish jurnalsiz hard-delete; diler bilan cascade | `schema.prisma`, `cars-expenses.ts:110-129`, `overheads.service.ts:46-58` | kod |
| D-2 | P3 | Kvitansiya raqami va `Idempotency-Key` uchun unique indeks yo'q | `schema.prisma` `Payment` | kod |
| D-4 | P3 | O'lik ustunlar (`ratePercent`, `exchangeRate`, `contractAmount`, `currency`, `shortPlanMonths`, telegram chat id) | `schema.prisma` | kod |
| D-5…D-8 | P3 | Mijoz alohida obyekt emas; raqam yagonaligi check-then-insert; `created_at`/`sent_at`/trigram indekslari yo'q; refresh token/bildirishnoma/audit tozalanmaydi | 02 §3.2 | kod |
| A-1/Q-2 | P3 | `CacheModule` ulangan, ishlatilmaydi | `app.module.ts:43-50` | tasdiqlangan |
| A-2 | P3 | Xavfsizlik uchun muhim global interceptor `StaffModule` ichida | `staff.module.ts:14` | kod |
| A-4 | P3 | `isActive` + `status` ikki holat manbai; `Role.ADMIN` ishlatilmaydi | `schema.prisma`, `auth.service.ts:233` | kod |
| L-1, L-4…L-6 | P3 | Xarajatda `Max` yo'q; `sold_this_month`/`sold_total` legacy qoidasi; legacy `price ≠ total`; legacy dublikat 2 daqiqa oyna, actor yo'q | 02 §4 | kod |
| P-2 | P3 | Cron ko'p instansiyada push'ni ikki marta yuboradi (hozir 1 instansiya) | `notifications.service.ts:146-185` | kod |
| — | P3 | Mashinani o'chirishda holat tekshiruvi tranzaksiyadan tashqarida | `cars.service.ts:270-300` | tasdiqlanmagan |

## F. Veb topilmalari

| ID | Jiddiylik | Qisqacha | Joy | Holat |
|---|---|---|---|---|
| W-1 | **P1** | Har reload'da butun portfel (`limit=100`, ketma-ket); biror ro'yxat >10 000 → yuklash 429 bilan yiqiladi, offline nusxa ham ko'rsatilmaydi | `api/http.ts:310-324`, `api/remote.ts:84-95`, `store/app.tsx:117-233` | **jonli tasdiqlangan** (06 §10.4) |
| W-2 | P2 | Qarz/kechikish/foyda/hisobotlar klientda (backend dublikati), testsiz; `getCashReport` har xatoni yutadi | `lib/installment.ts:89`, `lib/costs.ts`, `remote.ts:97` | kod |
| W-3 | P2 | To'lovda `Idempotency-Key` yuborilmaydi → timeout'dan keyin takroriy to'lov | `remote.ts:345`, `http.ts:202` | kod |
| W-4 | P2 | Olingan narx DELETE+POST atomik emas (tannarx 0 yoki ikki baravar); S-2 tuzatishi xodim oqimini buzadi | `components/CarCosts.tsx:14`, `pages/CarFormPage.tsx:121` | kod |
| W-5 | P2 | CSP/HSTS/frame-ancestors yo'q; access+refresh `localStorage` da; admin token bir origin'da | `deploy/nginx*.conf`, `vercel.json`, `http.ts:76`, `admin/api.ts:11` | kod; prod sarlavhalari tekshirilmagan |
| W-6…W-16 | P3 | Rasmlar refresh/kesh/eskizsiz; to'liq render; Context memo yo'q; code-splitting yo'q; SW `/q/` keshlash (tasdiqlanmagan); deploy konfiglari nomuvofiq; eski `VITE_API_V2/PASSPORT` tarmoqlari; noma'lum rol → owner; 15 test; ko'p tab refresh; offline nusxada pasport/JSHSHIR | 04 §6 | kod |
| C-2 | P3 | Foyda "ma'lum" sharti veb ↔ mobil farqi (xarajatlar yuklanmagan holat) | `lib/costs.ts` `carCost` | kod |

## G. Flutter topilmalari

| Yo'nalish | Holat | Topilmalar |
|---|---|---|
| **Arxitektura** | Feature-first Clean Architecture 10 feature'da, use case'lar, `get_it` (154 qator, `Injectable` kerak emas), mantiq `domain/logic` da sof funksiyalar | M-11 (P3) `IdRegistry` UUID↔int global holat; M-14 (P3) iOS'da demo-yig'ma himoyasi yo'q, faqat arm64 |
| **BLoC/state** | 17 BLoC/Cubit (eng kattasi 335 qator), murakkab oqim — Bloc, oddiy — Cubit, aralash yechim yo'q, `Equatable` 12/13, `SharedLoad` takroriy so'rovlarni birlashtiradi, `close()` da obunalar bekor | M-1 (**P1**) global `DataChanges` → to'liq reload; M-7 (P3) `onTokenRefresh` obunasi abadiy; M-12 (P3) `NotificationsState` Equatable emas |
| **Kod generatsiyasi** | `json_serializable` 6 DTO, `part` to'g'ri, qo'lda tahrir yo'q; **mazmunan qayta tiklanadi** (06 §10.6). Freezed/Injectable — joriy qilish tavsiya etilmaydi (foyda kam, build vaqti oshadi) | R-1 (P3) `.g.dart` formatlash nomuvofiq, `car_photo_dto*` git'da kuzatilmagan; M-15 (P3) 3 DTO qo'lda; CI'da generatsiya tekshiruvi yo'q |
| **API/Data** | Bitta `ApiClient`, `AuthInterceptor` single-flight refresh, `RateLimitRetryInterceptor` (GET), turlangan xatolar, to'lovda `Idempotency-Key` + `_findWritten`, yozuvlar offline navbatga qo'yilmaydi (to'g'ri) | M-2 (P2) foyda sahifasi N+1 (`GET /expenses?car_ids=` ishlatilmaydi, xatolar yutiladi); M-5 (P2) qarz/preview klientda, `UZS` qoldiqlari; M-9 (P3) idempotentlik holati faqat xotirada |
| **Tezlik** | Ishga tushish tez, `context.select`, rasm 1600 px/85 sifat | M-6 (P3) eskiz to'liq o'lchamda dekod, disk kesh yo'q; M-13 (P3) `OfflineCache` katta JSON UI izolyatida |
| **Katta ma'lumot** | Asosiy ro'yxatlar `LazySliverList`; server pagination faqat bildirishnomalarda | M-1 (**P1**) butun portfel (2000-yildan barcha to'lovlar); M-12 qarzdorlar/foyda ro'yxati lazy emas |
| **Xavfsizlik** | Tokenlar secure storage'da, faqat HTTPS (Android/iOS/Gradle), release debug kalit/demo bilan yig'ilmaydi, log faqat debug'da | M-3 (P2) offline nusxa (pasport raqami/JSHSHIR) va pasport rasmlari shifrlanmagan, sessiya tugaganda/bloklanganda o'chmaydi, auto-backup; M-4 (P2) olingan narx atomik emas; M-8 (P3) PIN klientda qattiq 4 xona; M-10 (P3) noma'lum rol → egasi; C-1 (P3) "bugun" qurilma vaqti |

---

## H. Xavfsizlik hisoboti

**Tekshirilgan va muammo topilmagan (dalil bilan):**
- **IDOR / tenant izolatsiyasi:** 34 ta `:id` yo'l + 5 multipart yuklash boshqa salon id'si bilan → hammasi 404; bulk `car_ids` → bo'sh ro'yxat (06 §10.2, jonli).
- **Rol:** xodim tokeni → 18 ta `@OwnerOnly` yo'l → hammasi 403 `FORBIDDEN_FOR_STAFF`; ruxsat etilgan 9 yo'l → 200.
- **Autentifikatsiya:** tokensiz 67 yo'l → 401 (istisnolar niyatli: `/public/sales/:token`, admin o'chiq bo'lsa 404, `DELETE /devices/:token` — S-10).
- **SQL injection:** xom SQL 4 joyda, hammasi parametrlangan; `$queryRawUnsafe`, `eval`, `child_process` yo'q.
- **XSS:** vebda `dangerouslySetInnerHTML/innerHTML/eval` yo'q; Word eksport escaping bilan.
- **Tokenlar:** refresh — bazada SHA-256 xesh; parol almashganda `pv` bilan darhol bekor; uch alohida JWT kaliti, prod'da zaif/bir xil kalit bilan server ishga tushmaydi; admin — alohida kalit + `aud` + `typ`, timing-safe.
- **Maxfiy ma'lumot:** loglarda PIN/token/pasport/JSHSHIR yashiriladi; 500 da stack yo'q; git tarixida sir topilmadi; veb sourcemap o'chiq; mock prod bundle'da yo'q.
- **Fayl yuklash:** MIME baytlar bo'yicha, path traversal yo'q, 8 MB limit.

**Topilmalar:**

| ID | Jiddiylik | Qisqacha | Holat |
|---|---|---|---|
| S-1 | **P1** | 4 xonali PIN; telefon bo'yicha ~1 440 urinish/sutka, blok o'smaydi, ogohlantirish yo'q; 15 so'rov bilan egasini bloklash (DoS); 429 da `Retry-After` yo'q | **jonli tasdiqlangan** |
| S-2 | P2 | Xodim "Mashina olingan narxi" (registr variantlari bilan) xarajatini qo'sha oladi → egasining tannarxi buziladi, xodim ko'rmaydi | **jonli tasdiqlangan** |
| S-3 | P2 | `JwtAuthGuard` global emas (fail-open dizayn); `CurrentDealershipId` undefined bo'lsa Prisma filtrsiz | kod; hozir guard'siz yo'l yo'q (jonli) |
| S-4 | P2 | Node `0.0.0.0:4000` + `trust proxy=1` → port ochiq bo'lsa XFF soxtalash, `ADMIN_ALLOWED_IPS` chetlab o'tiladi | **tekshirilmagan** (server kirishi yo'q) |
| S-5 / M-7 | P2 | Bloklangan xodim qurilmasi push olishda davom etadi (mijoz ismi, summa) | kod (mobil tomondan tasdiqlangan) |
| W-5 | P2 | Brauzer xavfsizlik sarlavhalari yo'q, tokenlar `localStorage`, admin bir origin | kod; prod tekshirilmagan |
| M-3 | P2 | Telefonda pasport ma'lumoti/rasmlari shifrlanmagan, sessiya tugaganda o'chmaydi, auto-backup | kod |
| S-6…S-14, S-12, W-15, W-16, M-8, M-10, W-13, T-1 | P3 | Access token 1 kun; refresh rotatsiya poygasi; telefon mavjudligi vaqtdan; enum filtri 500; `devices`; ikki xil rol tekshiruvi; xodim `is_legacy` sotuv (jonli); yuklash kvotasi yo'q; CORS default `*`, 10 MB tana; ko'p tab refresh; UI rol fail-open; throttle kaliti foydalanuvchi × handler | 03 §4, 06 §10 |

---

## I. Biznes mantiq hisoboti

**To'g'ri (kod + testlar bilan):**
- Pul — butun dollar, bazada `BIGINT`, DTO `@IsMoney` (`IsInt`, `Max 1e9`) → `Number` aniqligi yetarli; tiyin yo'q (mahsulot qarori).
- Nasiya foizsiz: `monthly = floor(financed/months)`, qoldiq oxirgi oyda — yig'indi har doim `financed` ga teng.
- Sana: Toshkent kuni (`getTashkentToday`), `DATE` siljishsiz, oy qo'shish birinchi sanadan qisqartirish bilan (31-yanvar → 28/29-fevral → 31-mart).
- Qarz: `total = down + financed`, `paid` — bekor qilinmaganlar, `remaining = max(0, total − paid)`, boshlang'ich kamomad oylikdan oldin yopiladi, FIFO.
- Tranzaksiyalar: sotuvda mashina atomar (`updateMany status:'STOCK'`), to'lovda `sales FOR UPDATE` + qulf ostida qayta tekshiruv + `Idempotency-Key` (24 soat), kvitansiya hisoblagichi atomar; 5 parallel `void` → bitta 200, to'rtta 409 (jonli).

**Muammolar:**

| ID | Jiddiylik | Mantiq xatosi / xavfi |
|---|---|---|
| L-3 | P2 | `void` ‖ oxirgi to'lov → `CLOSED` + qarz 1000 (jonli) — qarz hisobotlardan yo'qoladi |
| B-1 | P1 | `sync/import` — moliyaviy invariantlarni buzadigan yo'l |
| L-2 / S-2 / W-4 / M-4 | P2 | Tannarx — xarajat sarlavhasi; foyda faqat klientda; olingan narxni almashtirish atomik emas (uch platformada bir xil DELETE+POST); xodim tannarxni o'zgartira oladi |
| W-3 | P2 | Veb to'lovda takroriy yozuv xavfi (mobil himoyalangan) |
| D-1 | P2 | Invariantlar faqat ilovada, bazada `CHECK` yo'q |
| L-4, L-5, L-6, L-1 | P3 | Legacy hisob nomuvofiqliklari, xarajat summasida chegara yo'q |

Soliq, komissiya, chegirma, ko'p valyuta — tizimda yo'q (mahsulot qarori: faqat dollar, trade-in/komissiya rejada yo'q); o'lik ustunlar (D-4, Q-1) shu qarordan qolgan.

---

## J. Platformalar mosligi

To'liq matritsa — `06-moslik-sifat-test-infra.md` §2 (20 mavzu). Yig'ma:

| Mavzu | Backend | Veb | Mobil | Holat |
|---|---|---|---|---|
| Pul turi/aniqlik | BigInt | number (butun) | int | ✅ |
| Nasiya jadvali, qo'lda jadval, oy qo'shish | ✔ | ✔ | ✔ | ✅ formula aynan bir xil |
| To'langan/qoldiq/kamomad/FIFO/kechikish | ✔ | ✔ | ✔ | ✅ |
| "Bugun" | Toshkent | Toshkent | **qurilma vaqti** | ⚠️ C-1 (P3) |
| Foyda | **yo'q** | `costs.ts` | `costs.dart` | ⚠️ L-2 (P2), C-2 (P3) |
| Olingan narxni o'zgartirish | DELETE+POST | DELETE+POST | DELETE+POST | ⚠️ W-4/M-4/S-2 |
| To'lov idempotentligi | qo'llaydi | **yubormaydi** | yuboradi | ⚠️ W-3 (P2) |
| Portfel yuklash | sahifalash + throttle | butun portfel | butun portfel | ⚠️ W-1/M-1 (P1) |
| Rol/ruxsat | haqiqat manbai | UI yashiradi | UI yashiradi | ✅ (S-2 istisno) |
| Umumiy test fixture | — | — | — | ❌ C-3 (P2) |

**Asosiy xulosa:** formulalar bugun mos, lekin moliyaviy hisob **uch nusxada** va ularni bog'laydigan test yo'q (C-3). Muhim amallarda backend haqiqat manbai bo'lishi printsipi yozish amallarida bajariladi, lekin **o'qish/ko'rsatishda emas** — mijozlar qarzni o'zi hisoblaydi (W-2, M-5). Yechim: ro'yxat javobida server `summary` + uch platforma uchun bitta JSON fixture.

---

## K. Kod sifati

- **Static analiz toza:** backend `oxlint` 0, `tsc` 0; veb `tsc --noEmit` 0; mobil `flutter analyze` — "No issues found" (qat'iy rejim).
- **Ishlatilmagan bog'liqlik topilmadi** (import skaneri, 3 repo).
- Fayllar o'rtacha hajmda (eng kattasi 459 qator), sirkulyar bog'liqlik yo'q, ortiqcha abstraksiya yo'q.
- **Kamchiliklar (hammasi P3):** o'lik ustunlar va shoxlar (D-4, Q-1, mobil so'm/ustama), `CacheModule` (A-1/Q-2), veb eski moslik tarmoqlari va parallel mock mantiq (W-12), mobil 3 qo'lda DTO (M-15), PIN regex 5 joyda takrorlangan (M-8), CI trigger shaxsiy shoxda (Q-4), pnpm versiyasi qotirilmagan (I-4).
- **Jarayon xavfi:** uchala repoda katta hajmdagi commit qilinmagan ish (mobil 122 + ~54 fayl, veb ~30) — APK/bundle qaysi koddan yig'ilgani aniqlanmaydi, toza klonda `car_photo_dto*` yo'q (M-14, R-1).

---

## L. Test natijalari

**Bajarilgan (haqiqiy natija):**

| Buyruq | Natija | Bosqich |
|---|---|---|
| `prisma validate` | sxema yaroqli | 02 |
| `npx tsc --noEmit` (veb) | 0 xato | 04 |
| `vite build` (scratchpad) | muvaffaqiyatli; main 116 KB gzip + 47 KB umumiy chunk; mock bundle'da yo'q | 04 |
| `flutter analyze --no-pub` | No issues found | 05 |
| `npx vitest run` (backend) | **17 fayl, 194/194** | 06 A |
| `npx oxlint`, `tsc --noEmit` (backend) | 0 / 0 | 06 A |
| `npx vitest run` (veb) | **5 fayl, 15/15** | 06 A |
| `flutter test --concurrency=1` | **264/264** | 06 A |
| `prisma migrate diff --from-migrations` | No difference detected (drift yo'q) | 06 A |
| `prisma migrate deploy` (toza vaqtinchalik baza) | 20 migratsiya xatosiz | 06 A |
| backend e2e | 1/1 (`/health`) | 06 A |
| Jonli: L-3, IDOR (39), rol (18+9), tokensiz (67), S-1, S-2, S-12, W-1/M-1 (seed 3 000/33 000), P-1, `build_runner` | §10 natijalari (yuqoridagi bo'limlarda) | 06 B |

**Yetishmayotgan:**
- Haqiqiy bazada integratsiya/e2e to'plami (sotuv → to'lov → void, poyga, IDOR, rol) — hozir faqat bir martalik audit skriptlari (`side-session-notes/…/audit6b-skriptlar`), loyiha testlariga kiritilmagan.
- Veb `installment.ts`, `costs.ts`, `http.ts` (refresh/429) testlari; komponent testlari.
- UI E2E (Playwright / `integration_test`) — yo'q.
- Uch platforma moliyaviy fixture testi (C-3).
- Zaxiradan tiklash sinovi (D-9), prod sarlavhalari (W-5), server port/firewall (S-4) — kirish huquqi yo'q.
- CI'da: veb Vitest, backend lint/e2e, mobil hech narsa (I-2).

---

## M. Tezlik va kengayish

| Yo'nalish | O'lchov / holat | Topilma |
|---|---|---|
| Hisobotlar (3 000 shartnoma, 33 000 to'lov) | `cash` 1,1–1,5 s; `month`, `overdue`, `clients`, `debtors` 1,5–1,9 s; javob 0,5–0,65 MB sahifalashsiz. Nazorat: `/sales?limit=100` ~100 ms | P-1 (P2) |
| Parallel yuklama | 10 × `/clients` → 16,6 s, RSS 943 MB (PM2 limiti 1 GB → oshsa **barcha salonlar** qayta ishga tushadi); 5 × `/overdue` paytida `/health` 503, boshqa salon so'rovi 20 → 353 ms | P-1 ("shovqinli qo'shni") |
| Veb birinchi yuklash | biror ro'yxat >10 000 → 429, ilova ochilmaydi | W-1 (P1) |
| Mobil yuklash | 33 000 to'lovda 78 so'rov / 10,4 s; bir daqiqada 2-yuklash → 429 | M-1 (P1) |
| Throttle | 100/daq har **foydalanuvchi × handler** (salon bo'yicha emas) | T-1 (P3) |
| Kengayish | PM2 1 instansiya; throttler va cron `remindedOn` xotirada (cluster'ga tayyor emas, P-2); lockout bazada (tayyor); indekslar asosiy yo'llarda bor, `created_at`/trigram yo'q (D-7) | — |
| Klient tezligi | veb: Context memo yo'q, to'liq render, code-splitting yo'q (W-7…W-9); mobil: eskiz dekod, OfflineCache UI izolyatida (M-6, M-13) | P3 |

**Tor joylar tartibi (o'sish bilan birinchi yiqiladigan):** (1) veb/mobil to'liq yuklash → 429 (to'lovlar ~5 000–10 000 da); (2) xotirada hisobotlar → event loop va RAM (bir necha ming shartnoma); (3) yagona jarayon (PM2 1 GB) — barcha salonlar uchun umumiy nosozlik nuqtasi.

---

## N. Ustuvorlik rejasi

### P0 — kritik
**Yo'q.**

### P1 — MVP/production'dan oldin
| # | ID | Ish | Bog'liqlik / tartib |
|---|---|---|---|
| 1 | **S-1** | O'sib boruvchi blok (15 daq → 1 soat → 24 soat), blokda egasiga push, ishonchli qurilma (refresh token bor) blokdan ozod, 429 da `Retry-After` | PIN uzunligini o'zgartirish kerak bo'lsa — **avval M-8** (mobil 4–6 xona qabul qiladigan reliz), keyin backend |
| 2 | **B-1** | `POST /sync/import` va `sync` modulini olib tashlash (klientlar ishlatmasligi tasdiqlangan) | A-3 ni soddalashtiradi |
| 3 | **W-1** | Tez yechim: `getAll` `limit=500`, 200 sahifada jim kesish o'rniga xato, 429 ni "keyinroq qayta urinish" deb qarash; keyin inkremental yuklash | backend `updated_since` / ro'yxatda `summary` (W-2, M-5) bilan birga |
| 4 | **M-1** | Yozuvdan keyin faqat ta'sirlangan obyektni yangilash; qayta ochilish oralig'ini 5–10 daqiqaga; 200 sahifada ogohlantirish | W-1 bilan bir backend o'zgarishi |

**P1 bilan bir relizda qilish tavsiya etiladigan arzon P2'lar:** L-3 (`void` da `FOR UPDATE` + holatni qayta hisoblash — bir necha qator, tasdiqlangan moliyaviy xato), W-3 (veb `Idempotency-Key`), S-4 ni serverda tekshirish (`ss -tlnp`, `ufw`; `app.listen(port, '127.0.0.1')`), I-1 (migratsiyadan oldin zaxira + reload'dan keyin health), ishchi daraxtlarni commit qilish (M-14, R-1 — `car_photo_dto*` bilan).

### P2 — relizdan keyin tez orada
| Guruh | ID'lar | Yagona yechim yo'nalishi |
|---|---|---|
| Olingan narx / foyda | L-2, S-2, W-4, M-4, C-2 | `Car.purchasePrice` (yoki `CarExpense.kind`) + atomik `PUT /cars/:id/purchase-price` + backendda `GET /reports/profit`; xodim siyosati: faqat yaratishda; veb va mobil bitta chaqiruvga o'tadi |
| Server haqiqat manbai | W-2, M-5, C-3 | Ro'yxat javobida server `summary`; uch platforma uchun `docs/fixtures/sale-summary.json` testi |
| Backend tezligi | P-1, M-2 | SQL agregatlar / denormallashtirilgan `paidTotal/remaining/nextDueDate`, `clients/debtors/overdue` sahifalash, qisqa kesh; mobil bulk `expenses?car_ids` |
| Ma'lumot yaxlitligi | D-1, D-3, A-3 | `CHECK` cheklovlar, `AuditLog.actor*`, xarajat amallarini jurnalga, umumiy sotuv invariantlari funksiyasi |
| Xavfsizlik | S-3, S-5, W-5, M-3 | Global `APP_GUARD`; `DeviceToken.staffId` va bloklashda o'chirish; CSP/HSTS/frame-ancestors + admin alohida host; mobil sessiya tugaganda kesh/rasmlarni tozalash, `allowBackup=false` |
| Infra | I-1, I-2, I-3 | Xavfsiz deploy (relizlar katalogi, health, rollback); CI: veb test, backend lint+e2e (Postgres service), mobil analyze+test+`build_runner` diff; uptime monitor, Sentry (3 platforma), `pm2-logrotate`, ogohlantirishlar (5xx, 429, disk, zaxira) |

### P3 — kelajak / yaxshilash
Backend: D-2, D-4…D-8, A-1, A-2, A-4, L-1, L-4…L-6, P-2, S-6…S-14, T-1, Q-3, Q-4, I-4. Veb: W-6…W-16. Mobil: M-6…M-15, C-1, Q-1, R-1. Zaxiradan tiklash mashqi (D-9) — oyiga bir marta, server kirishi bilan (bu aslida jarayon ishi — production'dan oldin bir marta bajarish tavsiya etiladi).

---

## O. Yakuniy ball (0–10)

| Yo'nalish | Ball | Dalil |
|---|---|---|
| Backend arxitekturasi | **8** | Modul-per-domen, sirkulyar bog'liqlik yo'q, moliyaviy yadro bitta sof modulda, kontekst-obyekt bilan testlanadigan yordamchilar. Minus: 3 xil sotuv yo'li (A-3), o'lik `sync` (B-1), auth guard global emas (S-3), global interceptor feature modulda (A-2) |
| Backend kod sifati | **8** | 194/194 test, oxlint 0, tsc 0, yagona xato formati va mashina o'qiy oladigan kodlar. Minus: o'lik ustunlar/`CacheModule`, enum filtri 500 (S-9), e2e 1 ta |
| Baza dizayni | **7** | BigInt pul, `DATE`, FK siyosati to'g'ri (`Restrict` sotuv→mashina), 25 indeks, drift yo'q, qo'lda trigger. Minus: `CHECK` yo'q (D-1), tannarx sarlavha matnida (L-2), audit'da actor yo'q (D-3), kvitansiya unique emas (D-2), tozalash yo'q (D-8) |
| Backend xavfsizligi | **7** | IDOR 0 (39 jonli so'rov), SQLi 0, token xeshi, `pv`, prod fail-fast, log redaksiya. Minus: S-1 P1 (jonli), S-2 (jonli), fail-open guard dizayni, S-4 tekshirilmagan |
| Veb arxitekturasi | **6** | Aniq qatlamlar, `Repository` abstraksiyasi, alohida ochiq entry, yengil admin chunk. Minus: "hammasini yukla va klientda hisobla" (W-1 P1 jonli, W-2), bitta katta Context (W-8) |
| Veb kod sifati | **7** | Strict TS 0 xato, 4 runtime bog'liqlik, XSS sink yo'q, puxta `http.ts`. Minus: 15 test, moliyaviy yadro testsiz, eski moslik tarmoqlari (W-12), idempotentlik yo'q (W-3) |
| Flutter arxitekturasi | **8** | Feature-first Clean Architecture, use case'lar, qo'lda DI o'qilishi oson, mantiq UI'dan ajratilgan. Minus: `IdRegistry` (M-11), global `DataChanges` (M-1) |
| Flutter kod sifati | **8** | `flutter analyze` qat'iy rejimda toza, 264/264 test, maxfiy maydonsiz debug log. Minus: o'lik so'm/ustama shoxlari (Q-1), PIN regex 5 joyda (M-8), katta commit qilinmagan ish (M-14) |
| Flutter state | **8** | BLoC/Cubit izchil, aralash yechim yo'q, `Equatable` 12/13, loading/ready/failure, xatoda oldingi ma'lumot saqlanadi, `SharedLoad`. Minus: har yozuvdan keyin to'liq reload, `NotificationsState`, abadiy obuna (M-7) |
| Kod generatsiyasi | **8** | `json_serializable` faqat kerakli joyda, `part` to'g'ri, mazmunan qayta tiklanadi (jonli), Freezed/Injectable'ni majburlamaslik to'g'ri qaror. Minus: formatlash nomuvofiq (R-1), CI tekshiruvi yo'q, 3 qo'lda DTO, kuzatilmagan fayl |
| Katta ma'lumotga tayyorlik | **3** | Backend sahifalash va indekslar bor, lekin veb (W-1) va mobil (M-1) butun portfelni yuklaydi — 10 000 / 5 000 to'lovda 429 (jonli); hisobotlar xotirada 1,5–1,9 s, parallelda 944 MB (P-1 jonli); mobil N+1 (M-2) |
| Platformalar mosligi | **7** | Moliyaviy formula 20 mavzuda uch platformada satrma-satr bir xil, pul turi mos. Minus: hisob uch nusxada, umumiy fixture yo'q (C-3), C-1, C-2, W-3 nomuvofiqligi |
| Test qamrovi | **6** | 473 test yashil, flaky yo'q, mobil qamrovi keng, backend moliyaviy yadro testlangan. Minus: integratsiya/e2e 1 ta, poyga/IDOR/throttle avtomatik testda yo'q, veb 15 test, UI E2E yo'q, CI'da qisman |
| Tezlik | **5** | Kichik salonda tez (nazorat so'rovlari 20–120 ms, bundle 116 KB gzip). Minus: hisobotlar 1,5–1,9 s, shovqinli qo'shni va health 503 (jonli), klientda to'liq qayta hisoblash |
| Production tayyorligi | **5** | HTTPS, prod fail-fast konfiguratsiya, zaxira skripti (shifrlash, checksum), health. Minus: monitoring/ogohlantirish yo'q (I-3), deploy rollback'siz (I-1), tiklash sinalmagan (D-9), server tekshiruvlari bajarilmagan (S-4, W-5), S-1 ochiq, ishchi daraxtlar commit qilinmagan |

**O'rtacha: 6,7 / 10.** Kod sifati va arxitektura yuqori (7–8), zaif joylar tizimli: katta ma'lumot (3), tezlik va production tayyorligi (5). Ularning aksariyati bitta ildizdan — mijozlar butun portfelni yuklab o'zi hisoblaydi va backend hisobotlari xotirada. Shuning uchun bitta yo'nalishdagi ish (server `summary` + inkremental yuklash + SQL agregatlar) uchala past ballni birga ko'taradi.

---

## Cheklovlar (audit davomida tekshirilmagan)
- Prod server va domenlar: port/firewall va `TRUST_PROXY` (S-4), prod `.env` qiymatlari (`ALLOWED_ORIGINS`, `ADMIN_ALLOWED_IPS`, `JWT_ACCESS_TOKEN_EXPIRES_IN`), HTTP xavfsizlik sarlavhalari (W-5), haqiqiy veb deploy yo'li — nginx yoki Vercel (W-11), log rotatsiyasi.
- Zaxiradan tiklash (D-9) — Windows'da `pg_dump`/`gpg` yo'q.
- Klient ilovalarining 429 ga real UI javobi — faqat so'rov ketma-ketligi skriptda takrorlandi; qurilmada jonli sinov (M-3 fayllari, push) bajarilmadi.
- Xotira raqamlari Windows/localhost'da o'lchangan; Linux prod'da farq qilishi mumkin (nisbat muhim).
- AvtoDiler davridagi (bu repodan oldingi) APK'lar `sync/import` ni chaqirishi tekshirilmagan.
