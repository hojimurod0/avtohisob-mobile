# 5-faza — Xavfsizlik, performance, testlar, DevOps, kod sifati (12–16-bo'limlar)

> Sana: 2026-12-03. Asosiy hisobot: [`../TOLIQ-AUDIT-2026-12-03.md`](../TOLIQ-AUDIT-2026-12-03.md). Kuzatuv: [`HOLAT.md`](HOLAT.md).
> **Faqat audit:** loyiha fayllari o'zgartirilmadi. Veb build `frontend/dist` ga emas, scratchpad'ga yozildi (`vite build --outDir <scratch>`); qolgan buyruqlar faqat o'qiydi.
> Backend `:4000` va baza `:5433` to'xtagan edi — jonli so'rov yuborilmadi, bazaga yozuv yo'q. Tashqi tarmoqqa (npm audit, pub outdated) so'rov yuborilmadi.
> Belgilar: **[F]** fakt (fayl:qator yoki buyruq natijasi), **[T]** taxmin/xulosa, **[?]** tekshirilmagan. Sir fayllar qiymati yozilmadi.

## Qisqa xulosa

- **Xavfsizlik — umuman puxta**, Critical topilmadi. Kuchli tomonlar: har so'rovda JWT bazadan qayta tekshiriladi (blok/PIN almashishi darhol kuchga kiradi), qatlamli lockout (telefon+IP, IP, raqam — bazada atomik), production'da sirlar majburiy tekshiriladi, Swagger parolsiz o'chadi, fayl yuklash sehrli baytlar + `nosniff` + `CSP sandbox` + tenant papkasi bilan, SQL faqat parametrlangan, loglarda tana/sarlavha/query yo'q, salonlararo izolyatsiya e2e testlangan. **Asosiy zaiflik — autentifikatsiya yagona omili 4 xonali PIN** (egasi uchun ham) — SEC-01, High.
- **Performance:** hozirgi arxitektura (bitta Node jarayon + PostgreSQL bitta 2 GB serverda, klient barcha ma'lumotni yuklaydi) **~1 000 foydalanuvchigacha** yetadi. 10 000 dan oldin server tomonda agregatlar va klientda sahifalab/delta yuklash (ARX-02, BL-01), xotiradagi holatni Redis'ga ko'chirish, cron'ni navbatga o'tkazish shart; 100 000 uchun ko'p instansiyali stateless API va boshqariladigan baza kerak.
- **Testlar (haqiqatan yurgizildi):** backend `tsc` ✅, `oxlint` ✅ 0 ogohlantirish, `vitest` **249/250** (1 ta perf testi yuklamada 5 s timeout — QA-01); veb `tsc` ✅, `vitest` **58/58** ✅, build ✅ (JS 540 KB / gzip 168 KB); mobil `flutter analyze` ✅ 0 muammo, `flutter test` — natija 14.1-bo'limda. CI faqat backend unit va veb typecheck/build'ni yurgizadi; e2e, lint, veb testlari, Flutter CI'da yo'q.
- **DevOps — eng zaif soha:** uchta bir-biriga zid deploy yo'li (PM2 + git CI, systemd + paket skriptlari, Vercel) — OPS-01 High; deploy skriptlari git'da emas (OPS-02); zaxira RPO 24 soat, tashqi nusxa majburiy emas, tiklash sinalmagan (OPS-03); monitoring/alert yo'q (OPS-04).
- **Kod sifati yaxshi:** strict TypeScript, backendda `any` atigi 13 ta (vebda 0), `flutter analyze` toza, TODO/FIXME yo'q, eng katta fayl ~500 qator. Asosiy qarz — moliyaviy formulaning uch tilda takrori (ARX-01) va AvtoDiler'dan qolgan qoldiqlar.

Yangi topilmalar (34): **Critical 0**, **High 2** (SEC-01, OPS-01), **Medium 14**, **Low 13**, **Info 5** (to'liq reyestr oxirida).

---

## 12. Security

### 12.1 Autentifikatsiya va parol/PIN

| Jihat | Holat | Dalil |
|---|---|---|
| Kirish omili | Telefon + **4 xonali PIN** (egasi, xodim, admin yaratgan salon, PIN almashtirish) | [F] `auth/dto/login.dto.ts:27`, `change-password.dto.ts:7,14`, `register.dto.ts:26`, `staff/dto/staff.dto.ts:34,68`, `admin/dto/admin.dto.ts:125,165` — hammasi `/^\d{4}$/` |
| Xeshlash | bcrypt (xodim PIN: cost 10); `bcrypt.compare` | [F] `staff-auth.ts:123,248` |
| Lockout | 3 qavat: telefon+IP 5 xato (xotira), IP 20 xato (xotira), raqam bo'yicha 15 xato — bazada bitta atomik `UPDATE … RETURNING`, ketma-ket bloklar 15 daq → 1 soat → 24 soat | [F] `auth-lockout.ts:31-50,146-176` |
| Ishonchli qurilma | Refresh tokeni bor qurilma raqam blokidan ozod (egasini bloklab qo'yish hujumiga qarshi) | [F] `staff-auth.ts:107-116,147` |
| Blok xabari | Raqam bloklanganda salon egasiga bildirishnoma | [F] `staff-auth.ts:125-131` |
| Holat oshkor qilinmaydi | Salon bloklangan/obuna tugagan/xodim bloklangan — faqat PIN to'g'ri bo'lsa aytiladi | [F] `staff-auth.ts:141-152` |
| Rate limit | Global 100/daq (foydalanuvchi yoki IP bo'yicha), `/auth/*` 10/daq, nginx `/api/v1/auth/` 20 r/daq + burst 10, ochiq havola 20/daq, admin login 10/daq | [F] `app-config.service.ts:159-162`, `custom-throttler.guard.ts:17-44`, `auth.controller.ts:52`, `release/server/nginx-avtohisob.conf:5,79-84` |

**PIN kuchi hisobi [T]:** tasodifiy PIN uchun bitta raqamga hujum qiluvchi (ko'p IP bilan) 1-kunda ≈ 45 urinish (15 + 15 + 15), keyin kuniga 15 ta qiladi → 30 kunda ≈ 4,8 %, bir yilda ≈ 55 % ehtimol. Odamlar ko'p tanlaydigan PIN'lar (1234, 0000, 1111, 2580 …) birinchi 15 urinishga sig'adi — shunday PIN'li egalar birinchi soatdayoq ochilishi mumkin. Taqiqlangan PIN ro'yxati yo'q [F] (grep `1234|weak` — faqat namuna matnlar). Natija: moliyaviy daftar, mijozlar pasporti va JShShIR'iga kirish yagona 4 xonali omilga bog'liq → **SEC-01 (High)**.

### 12.2 Token va sessiya

| Jihat | Holat | Dalil |
|---|---|---|
| Access token | HS256 JWT, standart muddat **1 kun** | [F] `app-config.service.ts:132-133`; `release/server.env.template` ham `1d` |
| Refresh token | 30 kun, bazada faqat xeshi, rotatsiya (eskisi `revokedAt`), logout bekor qiladi | [F] `staff-auth.ts:56-78,186-190`; e2e `security.e2e-spec.ts:319` |
| Har so'rovda tekshiruv | Salon/xodim bazadan o'qiladi: faol emas, bloklangan, PIN almashgan (`pv`), obuna tugagan → 401/403. Kesh ataylab yo'q | [F] `jwt.strategy.ts:16-19,56-150`; e2e `:328` |
| Production sirlari | `JWT_*` ≥ 32 belgi, dev zaxirasiga teng emas, access ≠ refresh — aks holda server ishga tushmaydi | [F] `app-config.service.ts:106-143` |
| Admin | Alohida kalit (`ADMIN_JWT_SECRET` ≥ 32, diler kalitlaridan farqli), `aud=avtohisob-admin`, 12 soat, ixtiyoriy IP ro'yxati, sozlanmasa 404. Server tomonda bekor qilish (logout) yo'q, 2FA yo'q | [F] `admin-config.ts:3-52`, `admin-auth.service.ts:87-104` |
| Throttler kaliti | Imzosi to'g'ri token → `user:<id>`, aks holda IP | [F] `custom-throttler.guard.ts:19-43` |

Kamchiliklar: access token chiqishdan keyin ham 24 soatgacha yaroqli (o'g'irlangan bo'lsa) — lekin blok/PIN almashishi uni darhol o'chiradi (SEC-04, Low). Refresh rotatsiyasida qayta ishlatishni aniqlash yo'q — DB-05 (2-faza). Veb tokenlarni `localStorage` da saqlaydi — WEB-04.

### 12.3 Avtorizatsiya va tenant izolyatsiyasi

- Har servisda `dealershipId` filtri, raw SQL'da ikki tomonlama (2-faza, 8-bo'lim) [F]. Xodim uchun `validateStaff` token ichidagi `dealership_id` ni bazadagisi bilan solishtiradi [F] `jwt.strategy.ts:128-135`.
- E2e (33 test) salonlararo kirishni amalda tekshiradi: A egasi/xodimi B resurslariga 2xx olmaydi, ro'yxatlarda B id/nomi yo'q, body/query'dagi `dealership_id` ta'sir qilmaydi, soxta JWT 401, salon tokeni admin API'ga o'tmaydi [F] `test/security.e2e-spec.ts:186-296` (bugun 33/33 ×2 o'tgan — foydalanuvchi ma'lumoti).
- Ochiq kamchiliklar (oldingi fazalar): **BL-04** (xodim `is_legacy` orqali OwnerOnly'ni chetlab o'tadi — Medium), API-05 (qurilma tokeni), WEB-11/MOB-07 (UI rol tekshiruvi fail-open — faqat ko'rinish, server himoyalaydi), API-07, API-10.
- Bazada RLS yo'q — izolyatsiya faqat ilova kodida [F]; bitta unutilgan filtr butun izolyatsiyani buzadi [T] (Low, ARX/8-bo'limda qayd etilgan).

### 12.4 Injection, XSS, CSRF

- **SQLi:** `$queryRawUnsafe`/`$executeRawUnsafe` yo'q; yagona `Prisma.raw` — ikki qiymatli oq ro'yxatdan jadval nomi [F] `auth-lockout.ts:150`. Qolgani Prisma so'rov quruvchisi va teg-shablon `$queryRaw`. **Topilma yo'q.**
- **XSS:** vebda `dangerouslySetInnerHTML`/`innerHTML` yo'q (3-faza). Pasport rasmi `image/*` + `nosniff` + `Content-Security-Policy: default-src 'none'; sandbox` bilan beriladi — polyglot fayl skript bajarmaydi [F] `passport-storage.service.ts:141-149`; e2e `:366`. Lekin veb hostingda CSP yo'q va tokenlar `localStorage` da — XSS topilsa 30 kunlik refresh o'g'irlanadi (WEB-04, SEC-03).
- **CSRF:** autentifikatsiya `Authorization: Bearer` sarlavhasida, cookie ishlatilmaydi → klassik CSRF qo'llanilmaydi [F] `jwt.strategy.ts:50`.
- **Validatsiya:** global `ValidationPipe({whitelist:true, transform:true, enableImplicitConversion:true})` [F] `main.ts:142-152`. Ortiqcha maydonlar jim tashlanadi (`forbidNonWhitelisted:false`). Ochiq kamchiliklar: API-01/02 (filtrlarda 500), BL-05 (`type` faqat `@IsString`), API-04 (uzunlik/summa chegaralari) — hammasi hali ham kodda [F] `create-sale.dto.ts:82-83`, `get-cars.dto.ts:16-18`.

### 12.5 Fayl yuklash

[F] `passport-storage.service.ts`, `cars.controller.ts:46`, `sales.controller.ts:44`, `car-photos.controller.ts:28`:
- multer xotirada, `fileSize: 8 MB`, `files: 1`; tur klient MIME'iga emas, birinchi baytlarga qarab (`detectImageMime`) — JPG/PNG/WebP.
- Fayl nomi foydalanuvchidan emas: `<UPLOAD_DIR>/<dealershipId>/<bazadagi id>[_back].<ext>`; id faqat `findSaleOrThrow`/`findCarOrThrow` (tenant filtri bilan) muvaffaqiyatli bo'lgandan keyin ishlatiladi → **path traversal yo'li yo'q** [F] `sales-passport.ts:105-115,135-145`, `cars.service.ts:430-466`; e2e `:393`.
- Ochiq `/uploads/` maxfiy papka bilan ustma-ust tushsa tarqatilmaydi [F] `main.ts:116-131`, `upload-paths.helper.ts`.
- Disk amallari asinxron; papka o'qilmaydi (3 ta aniq nom tekshiriladi) [F] `:58-80`.
- Kamchilik: pasport rasmlari diskda va zaxirada shifrlanmagan (SEC-06); API-12 (galereya endpointlari — qaror bo'yicha keraksiz hujum yuzasi).

### 12.6 CORS, sarlavhalar, transport

- `helmet` (CSP o'chirilgan — API JSON beradi), `crossOriginResourcePolicy: cross-origin` [F] `main.ts:54-59`.
- CORS: `ALLOWED_ORIGINS` berilmasa yoki `*` bo'lsa **har qanday origin** qabul qilinadi, `credentials: true` bilan, production'da ham [F] `app-config.service.ts:43-48`, `main.ts:79-92`. Shablon `ALLOWED_ORIGINS` ni to'ldiradi, cookie yo'q — amaliy xavf past (SEC-02, Low).
- nginx: HTTP→HTTPS, TLS 1.2/1.3, session tickets o'chiq, HSTS (1 yil, `includeSubDomains`siz), `X-Frame-Options DENY`, `nosniff`, `Referrer-Policy`, `Permissions-Policy`; **CSP yo'q**. `location /assets/`, `/fonts/`, `= /index.html`, `= /sw.js` o'z `add_header` lariga ega — nginx qoidasiga ko'ra server darajasidagi sarlavhalar u yerda meros olinmaydi (masalan `/sw.js` HSTS/nosniff'siz, `/index.html` `Permissions-Policy`siz) [F] `release/server/nginx-avtohisob.conf:68-112`. Veb CI esa Vercel'ga chiqaradi, `vercel.json` da xavfsizlik sarlavhalari yo'q (WEB-04) → SEC-03.
- Backend production'da faqat `127.0.0.1` ni tinglaydi (`X-Forwarded-For` soxtalashtirishga qarshi), `TRUST_PROXY=1`, nginx `X-Forwarded-For $remote_addr` bilan almashtiradi [F] `app-config.service.ts:42`, `avtohisob-proxy.conf:4`.
- Mobil: HTTPS majburiy, `networkSecurityConfig`, ATS (4-faza) [F].

### 12.7 Sezgir ma'lumot va env

- PII: xaridor/sotuvchi pasporti (raqam + rasm), JShShIR, telefon — bazada ochiq matn, rasmlar diskda shifrlanmagan; klientlarda offline nusxa shifrlanmagan (WEB-12, MOB-04) [F]. Kunlik zaxira (`release/server/avtohisob-zaxira.sh`) dump'ni shifrlamaydi (faqat `umask 077`, `chmod 700`) [F] `:60-66`; `backend/scripts/backup/db-backup.sh` esa gpg bilan shifrlaydi (DEPLOY.md §5a) — ikki tizim farqli (OPS-01).
- **Qonunchilik [T]:** O'zbekiston "Shaxsga doir ma'lumotlar to'g'risida"gi qonuni (2021-yil tahriri) fuqarolar shaxsiy ma'lumotlarini O'zbekiston hududidagi serverlarda saqlashni talab qiladi — hosting (Vercel, xorijiy VPS) tanlashda yuristga tekshirtirish kerak (SEC-08, Info).
- Loglar: tana, sarlavhalar (`Authorization`), query satri va uzun yo'l segmentlari yozilmaydi; tashqi `X-Request-Id` faqat `[A-Za-z0-9._-]{8,64}` bo'lsa qabul qilinadi [F] `request-logger.middleware.ts:6-14,27-31`. Istisno — API-06 (ochiq havola tokeni yo'lda).
- Firebase: xizmat hisobi env/JSON/fayl yo'li orqali, sozlanmasa push jim o'tkaziladi; loglarga faqat `messageId`/xato kodi yoziladi, token yozilmaydi [F] `firebase.service.ts:26-64,123-135`. Push `data` maydonida summa va kvitansiya raqami bor [F] `payments-push.ts:114-121` (Info — qulf ekranida ko'rinishi sozlamaga bog'liq).
- Env: `.env`, `key.properties`, `release/` git'dan tashqarida [F] (`git check-ignore`); hech bir repo'da sir fayl kuzatilmaydi [F] (`git ls-files` — faqat `.env.example`, `backup.env.example`). Lekin `backend/uploads/` ignore qilinmagan va unda 4 ta salon papkasi bor (SEC-07). Default `DATABASE_URL` zaxirasi `postgres:postgres@localhost` [F] `app-config.service.ts:69-71` — production'da ulanmasdan yiqiladi, xavfsiz.
- Swagger production'da faqat `SWAGGER_PASSWORD` ≥ 12 bo'lsa, Basic auth `timingSafeEqual` bilan [F] `main.ts:192-245`. `POST /auth/register` — API-11 (shablon `ALLOW_REGISTRATION=false`).

### 12.8 Baza ruxsatlari

- Ilova bazaga `avtohisob` roli bilan ulanadi va **u bazaning egasi** (`createdb --owner=avtohisob`) — migratsiya ham, ishchi jarayon ham bitta rolda; ilova `DROP TABLE` qila oladi [F] `release/server/o-rnatish.sh:67-75` (SEC-09, Low).
- PostgreSQL faqat `localhost` da tinglaydi, ufw faqat SSH/80/443 [F] `postgresql-avtohisob.conf:14`, `o-rnatish.sh:121-124`. `statement_timeout` 30 s, pool 10 [F] `app-config.service.ts:83-101`.

### 12.9 Mobil va mijoz tomoni (qisqa)

4-fazadan tasdiqlangan: `flutter_secure_storage` da tokenlar, HTTPS majburiy, release'da demo himoyasi (Android). Ochiq: MOB-04 (`allowBackup` default, offline kesh va pasport rasmlari shifrlanmagan), MOB-03 (chiqishda xotira holati qoladi), ARX-09 (demo kodi binarda). Demo APK eski `CN=AvtoDiler` kaliti bilan imzolangan (foydalanuvchi ma'lumoti) — OPS-08.

### 12.10 Bog'liqlik zaifliklari

`npm audit`/`pnpm audit`/`flutter pub outdated` yurgizilmadi (tashqi tarmoq) [?]. Versiyalar yangi (NestJS 12.1, Prisma 7.10, Express 5, React 18.3, Flutter 3.41) [F] 1-faza. `scripts/backup/viewer/vendor/openpgp.min.js` — vendored, versiyasi kuzatilmaydi. Tavsiya: CI'ga `pnpm audit --prod` va Dependabot/Renovate (SEC-10, Info).

---

## 13. Performance/Scalability

### 13.1 O'lchangan ma'lumot (oldingi sessiyadan, [F] `ses2-perf/results/bench-after.json`, 2026-12-02)

Lokal, bitta jarayon, salon B = 5 000 mashina (sotuv/to'lovlar bilan), median:

| Endpoint | Salon A (1 000) | Salon B (5 000) | Javob hajmi (B) |
|---|---|---|---|
| `/reports/cash` | 113 ms | 290 ms | 2 KB |
| `/reports/month`, `month_left`, `overdue` | 82–122 ms | 295–358 ms | 183–217 KB |
| `/clients` | 128 ms | **487 ms** | **680 KB** |
| `/reports/debtors` | 85 ms | 414 ms | 222 KB |
| `/sales?page=1&limit=100` | 78 ms | 108 ms | 214 KB |
| `/cars?page=1` / qidiruv / bitta sotuv | 18–41 ms | 18–66 ms | ≤ 54 KB |

Xulosa [T]: sahifalangan ro'yxatlar hajmga deyarli bog'liq emas; hisobot/`clients` salondagi barcha faol sotuvlarni JS'da yig'adi va chiziqli o'sadi. Klientlar esa bundan ham og'irroq — **har yangilanishda** salonning barcha mashina/sotuv/to'lovini sahifalab yuklaydi (ARX-02: 500 dan, 200 sahifagacha, undan oshsa `TOO_MANY_RECORDS`).

### 13.2 Joriy arxitektura chegaralari

[F] dalillar:
- **Bitta jarayon majburiy:** lockout xaritalari, throttler (xotira storage), `remindedOn` xotirada; izoh "PM2 `instances: 1` bilan ishlatiladi" [F] `auth-lockout.ts:28`, `notifications.service.ts:162-195`, `app.module.ts:31-41`, `ecosystem.config.cjs:6`.
- **Cron har 5 daqiqada, salonlar ketma-ket, ustma-ust ishga tushishdan himoya yo'q** [F] `notifications.service.ts:162-195`; har salonda barcha faol sotuvlar to'lovlari bilan, qarzdorga 2 so'rov (DB-08).
- **Fayllar lokal diskda** (`/var/lib/avtohisob/uploads`) — ikkinchi server ularni ko'rmaydi [F] `upload-paths.helper.ts:4-6`.
- **Server:** 2 GB RAM, PostgreSQL + Node + nginx bitta mashinada, Node heap 512 MB, `MemoryMax=800M`, pool 10, `max_connections=40` [F] `avtohisob-backend.service:14-20`, `postgresql-avtohisob.conf`.
- Har so'rovda JWT tekshiruvi uchun 1 ta bazaviy so'rov (ataylab keshsiz) [F] `jwt.strategy.ts:16-19`.
- Hisobotlar uchun kesh yo'q (global `CacheModule` ulangan, ishlatilmaydi — INV-02).

### 13.3 Bosqichlar bo'yicha baho (load-test emas, [T])

Taxmin: 1 salon ≈ 1 egasi + 2–3 xodim → foydalanuvchi soni / 3 ≈ salonlar soni.

| Bosqich | Salonlar | Hozirgi arxitektura | Shu bosqichdan **oldin** nima o'zgarishi kerak |
|---|---|---|---|
| **100** foydalanuvchi | ~30 | ✅ Yetadi. Kuniga bir necha ming so'rov; eng og'ir nuqta — klientning to'liq yuklashi (katta salonda sekundlar). | OPS-01…OPS-04 (yagona deploy, git, tashqi zaxira, uptime monitoring); SEC-01 (PIN siyosati); BL-01 bo'yicha klientlar bir xil raqam ko'rsatishi. |
| **1 000** | ~300 | ✅ Yetadi, ehtiyot bilan. Cron 300 salonni ketma-ket — bir necha soniya–daqiqa; katta salonlarda klient yuklashi sezilarli. | Cron uchun `pg_try_advisory_lock` va partiyalash (PERF-02); WAL arxiv/PITR (OPS-03); xato kuzatuvi (Sentry) va metrikalar; `/clients` va hisobotlarga qisqa kesh yoki materiallashtirilgan agregat; 4 GB server yoki bazani alohida. |
| **10 000** | ~3 000 | ❌ Yetmaydi. Cron 5 daqiqaga sig'maydi; bitta event loop hisobot hisoblari bilan band bo'ladi; klientlarning to'liq yuklashi tarmoq va baza yukini ko'paytiradi; bitta jarayon — bitta nosozlik nuqtasi. | **ARX-02/BL-01:** server tomonda agregatlar (kassa, foyda, qarz) + klientda sahifalab/delta (`updated_since`) yuklash; lockout/throttler/`remindedOn` → Redis; 2+ API instansiya (stateless) + nginx balans; fayllar → S3-mos obyekt saqlash; cron → navbat (BullMQ) salon bo'yicha ishlar; alohida boshqariladigan PostgreSQL + replika; JWT tekshiruviga qisqa TTL kesh + invalidatsiya. |
| **100 000** | ~30 000 | ❌ Tubdan qayta qurish kerak. | Yuqoridagilar + `payments`/`notifications`/`audit_log` partitsiyalash va arxivlash; o'qish replikalari; push/eslatma alohida worker xizmati; CDN; kuzatuv (metrics + tracing + log agregatsiya); avtomatik masshtab; RLS yoki tenant bo'yicha shardlash rejasi; SLA va DR (boshqa hududda zaxira). |

### 13.4 Klient tomoni

- Veb: dastlabki JS 394 KB + 146 KB = **540 KB (gzip 168 KB)** — bugungi build [F] (WEB-15 tasdiqlandi); admin (28 KB) va mijoz sahifasi (5 KB) alohida chunk.
- Mobil: `release/AvtoHisob-1.0.0.apk` **62 MB**, ichida 3 ABI (`arm64-v8a`, `armeabi-v7a`, `x86_64`) — universal APK [F] `unzip -l`. 1.5.3 versiya 22 MB edi. AAB yoki `--split-per-abi` bilan ~20 MB bo'ladi (PERF-05).
- Ikkala klient har yangilanishda barcha yozuvlarni yuklab, barcha sotuvga `summarizeSale` qiladi (ARX-02, 4-faza) — 5 000+ sotuvli salonda sekin telefonda sezilarli [T].

---

## 14. Testing Results

### 14.1 Haqiqiy natijalar (2026-12-03, shu kompyuterda yurgizildi)

| Repo | Buyruq | Natija | Vaqt | Izoh |
|---|---|---|---|---|
| backend | `npx tsc --noEmit -p tsconfig.json` | ✅ exit 0, xato yo'q | ~23 s | birinchi urinish fayl qulfi tufayli yozilmadi, alohida qayta yurgizildi |
| backend | `npx oxlint src/ test/` | ✅ exit 0, 0 ogohlantirish | <5 s | `scripts/` bilan ham 0 |
| backend | `npx vitest run` | ⚠️ **249/250**, 21 fayldan 1 tasi yiqildi | 206 s | `tashkent-date.perf.spec.ts:18` — "Test timed out in 5000ms" (parallel Flutter testlari CPU'ni band qilgan paytda); "Timeout terminating forks worker" ogohlantirishi. Alohida qayta yurgizish: ⟨PERF_RERUN⟩ |
| backend | `vitest run --coverage` | ⟨COV⟩ | | hisobot scratchpad'ga, loyiha papkasiga yozilmadi |
| backend | e2e (`test/*.e2e-spec.ts`, 35 test) | ⏭️ yurgizilmadi (baza to'xtagan) | | foydalanuvchi ma'lumoti: bugun 33/33 ×2 o'tgan [F-tashqi] |
| veb | `npx tsc --noEmit` | ✅ exit 0 | | |
| veb | `npx vitest run` | ✅ **58/58**, 11 fayl | 27 s | |
| veb | `npm run build` ekvivalenti (`tsc` + `vite build --outDir <scratch>`) | ✅ 1 677 modul, 2 daq 18 s | | `dist/` o'zgartirilmadi |
| mobil | `flutter analyze` | ✅ "No issues found!" | 240 s | |
| mobil | `flutter test --concurrency=1` | ⟨FL_TEST⟩ | ⟨FL_TIME⟩ | |

### 14.2 Qamrov (nima testlangan, nima yo'q)

- **Backend unit (250):** sale-summary, sana yordamchilari (P-12 perf), auth/lockout, admin, staff v3, public-links, legacy, hardening, `scripts/dealers` [F] fayl ro'yxati. **E2e (35):** tenant izolyatsiyasi, JWT, admin ajratish, refresh rotatsiyasi, bloklangan xodim, fayl yuklash (tur, hajm, polyglot, traversal, limit), parallel to'lov/void/bekor qilish/sotish, kvitansiya raqamlari, xodim CRUD, rang/probeg [F] `security.e2e-spec.ts:186-786`.
- **Testlanmagan ma'lum buglar [F]:** API-01/API-02 (filtrlarda 500), BL-04 (`is_legacy` xodimda), BL-05 (`type`) — na unit, na e2e'da (grep `is_legacy|status=foo|q=40000` — e2e'da 0; unitlarda legacy faqat egasi yo'lida). Bu buglar hali ham kodda (`create-sale.dto.ts:82-83`, `get-cars.dto.ts:16-18`).
- **Veb:** 11 fayl/58 test — http 429, mapCar, sellValidation, PDF, rang/probeg, kassa (`reportWindow`), admin obuna, sana, bildirishnoma. Moliyaviy yadro (`summarizeSale`, `calculatePlan`, `computeCash`, `costs.ts`) testsiz — WEB-05 tasdiqlandi.
- **Mobil:** 56 fayl (≈298 test) — domen (installment, SMS, jadval/validatsiya), DTO, blok/cubit, widgetlar [F] `test/`.
- **Uch implementatsiya mosligi** (backend ↔ veb ↔ Flutter formulasi) uchun umumiy fixture/golden test yo'q (QA-05).

### 14.3 CI

| Repo | Workflow | Nimani yurgizadi | Muammo |
|---|---|---|---|
| backend | `.github/workflows/deploy.yml` | `pnpm install` → `prisma generate` → `nest build` (tip tekshiruvi shu orqali) → `pnpm test` (unit) | lint, e2e (PostgreSQL servisi yo'q), coverage yo'q; triggerlar `production`/`test`/`abdulboriy-mahamatjanov` — repo `avtohisob` branchida va remote yo'q → **hech qachon ishlamagan** [F] (INV-01, INV-03) |
| veb | `.github/workflows/deploy.yml` | `npm ci` → `typecheck` → `build` → Vercel | **`vitest` yurgizilmaydi**; Node 20 (backend 22); `main/master` trigger, remote yo'q [F] |
| mobil | — | — | **CI yo'q** (ildiz repo'da `.github/` yo'q) [F] |

---

## 15. DevOps

### 15.1 Deploy yo'llari — uchtasi bir-biriga zid (OPS-01)

> **Holat (2026-12-09): hal qilindi.** Tanlangan yo'l — A (PM2 + `production` CI + cheklangan kalit + `avtohisob-ci-gate`),
> zaxira — `scripts/backup/db-backup.sh` (GPG) + `scripts/ops/install-ops.sh`. Vercel workflow/`vercel.json` olib tashlangan,
> B yo'li (`release/server`, paket) lokal `release/ESKIRGAN-systemd-paket/` ga ko'chirilib ESKIRGAN deb belgilangan.
> Yagona manba: `backend/DEPLOY.md`. Quyidagi jadval audit vaqtidagi holat.

| | A: `backend/DEPLOY.md` + backend CI | B: `release/server/*` (`SERVERGA-CHIQARISH.md`) | C: veb CI |
|---|---|---|---|
| Kod serverga | `git fetch/reset --hard origin/production` serverda | `paket-yasash.ps1` → `backend.tar.gz` → `yangilash.sh` | Vercel `--prod` |
| Build | `pnpm run build` (nest) | `pnpm run build:tsc` | `npm run build` |
| Jarayon menejeri | **PM2** (`ecosystem.config.cjs`, `instances: 1`) | **systemd** (`avtohisob-backend.service`) | — |
| Zaxira | `scripts/backup/db-backup.sh` + `/etc/avtohisob/backup.env` (gpg) | `avtohisob-zaxira.sh` + `/etc/avtohisob/zaxira.env` (shifrsiz dump, rsync snapshot) | — |
| Veb | — | nginx `/opt/avtohisob/web` | Vercel (CSP/sarlavhasiz) |
| pnpm | 9 (CI) | 10 (server) | npm |

Oqibat [T]: B bilan o'rnatilgan serverga A (CI) deploy qilsa — `backup.env` yo'q → faqat ogohlantirish bilan **zaxirasiz migratsiya** [F] `deploy.yml:73`; PM2 ikkinchi jarayonni 4000-portda ishga tushirishga urinadi (systemd ham ishlayapti) → port to'qnashuvi yoki ikki jarayon (xotiradagi lockout buziladi). Hujjatlar ham ikki xil (DEPLOY.md PM2'ni, SERVERGA-CHIQARISH.md systemd'ni o'rgatadi).

### 15.2 B yo'lining sifati (eng to'liq va puxta) [F]

- `o-rnatish.sh`: idempotent; Ubuntu 24.04; swap 2 GB; journald 300 MB; Node 22; tizim foydalanuvchisi `avtohisob` (nologin); papka huquqlari 750; Postgres paroli `openssl rand`; JWT/Swagger sirlari serverda yaratiladi; eski AvtoDiler domeni/IP'si rad etiladi; certbot webroot + avtomatik yangilanish va nginx reload hook; ufw; unattended-upgrades; cron 03:30 zaxira.
- systemd qattiqlashtirish: `NoNewPrivileges`, `PrivateTmp`, `ProtectSystem=strict`, `ProtectHome`, faqat `/var/lib/avtohisob` ga yozish; `Restart=always`.
- `yangilash.sh`: avval zaxira → yangi papkada yig'ish → migratsiya → almashtirish → 60 s `/health` → o'tmasa eski backend qaytariladi; veb `web.old` saqlanadi.
- `avtohisob-zaxira.sh`: `flock`, bo'sh joy ogohlantirishi, `pg_dump -Fc` + `pg_restore --list` bilan tekshirish, rasmlar `rsync --link-dest` snapshot, 14 kun / 7 snapshot, ixtiyoriy tashqi nusxa (rsync/rclone), xato bo'lsa Telegram.

### 15.3 Kamchiliklar

- **Rollback** faqat kod uchun: migratsiya qaytarilmaydi, eski kod yangi sxema bilan ishga tushadi; `/health` funksional smoke emas (DB ulanish, xotira, disk) [F] `yangilash.sh:8-9,46-60`, `health.controller.ts:67-90`. CI deploy'da rollback umuman yo'q; `concurrency.cancel-in-progress: true` production deploy'ini migratsiya o'rtasida to'xtatishi mumkin [F] `deploy.yml:14-16` (OPS-05).
- **Zaxira:** RPO 24 soat (kuniga bir marta), WAL arxiv/PITR yo'q; tashqi nusxa majburiy emas (`zaxira.env.example` da bo'sh); tiklash sinalmagan ("Windows'da to'liq sinalmagan" — DEPLOY.md:176) [F] (OPS-03).
- **Monitoring/alert:** faqat journald; tashqi uptime tekshiruvi, xato kuzatuvi (Sentry), metrika (Prometheus), disk/sertifikat muddati alerti yo'q; Telegram faqat zaxira xatosi uchun [F] (OPS-04). Postgres sekin so'rovlar logi ≥ 1 s yoqilgan [F] `postgresql-avtohisob.conf:16`.
- **Loglar:** backend JSON (production) journald'ga; `logrotate-avtohisob` `/var/log/avtohisob/*.log` ni aylantiradi — u yerda faqat `zaxira.log` [F]. Markaziy log yig'ish yo'q.
- **Versiya nazorati:** `release/` butunlay `.gitignore` da — server skriptlari, nginx, systemd, mobil build skriptlari hech qayerda versiyalanmaydi [F] (`git ls-files release` = 0); uchala repo'da 12-noyabrdan beri commit va remote yo'q (INV-01) (OPS-02).
- **Bitta nosozlik nuqtasi:** bitta 2 GB VPS (app + baza + nginx); DR rejasi yo'q [T] (OPS-07).
- **Mobil reliz:** `env/prod.json` bo'sh (MOB-09); demo APK eski `CN=AvtoDiler` kaliti bilan; universal 62 MB APK; Play App Signing qarori hujjatlanmagan [F] (OPS-08). `release/MOBIL-RELIZ.md` va `mobil-build.ps1` himoyalari 1-fazada ijobiy baholangan.
- **TLS:** HSTS `includeSubDomains`/`preload`siz, OCSP stapling yo'q (Info, OPS-09).

---

## 16. Code Quality

### 16.1 Metrikalar [F]

| | Backend | Veb | Flutter |
|---|---|---|---|
| Kod hajmi | 14 797 qator `.ts` (spec'siz) | 14 628 qator `.ts/.tsx` | 27 896 qator `.dart` |
| Test fayllari | 20 spec + 1 `scripts` + 2 e2e | 11 | 56 |
| Statik tahlil | `tsc` strict ✅, `oxlint` 0 | `tsc` strict ✅ | `flutter analyze` 0 |
| `any` | 13 (asosan `catch (error: any)`) | 0 | — |
| Bostirish | 0 `ts-ignore`/`eslint-disable` | 4 | 3 `// ignore` |
| TODO/FIXME | 0 | 0 | 0 |
| Eng katta fayl | `cars.service.ts` 499, `auth.service.ts` 495 | `remote.ts` 454, `mock.ts` 447 | `car_form_screen.dart` 470 |

### 16.2 Kuchli tomonlar (aniq misollar)

- Izohlar "nega"ni tushuntiradi va xavfsizlik qarorlariga havola beradi: `jwt.strategy.ts:16-19` (kesh nega yo'q), `main.ts:255-256` (S-4: nega `127.0.0.1`), `passport-storage.service.ts:58-61,143-146`.
- Atomiklik bazada: lockout bitta `UPDATE … RETURNING` (`auth-lockout.ts:146-176`), parallel to'lov/void/sotish shartli yozuv + `FOR UPDATE` + advisory lock (2-faza) va e2e bilan isbotlangan.
- Backend servislar mayda fayllarga bo'lingan (`sales-create.ts`, `sales-legacy.ts`, `payments-format.ts` …), modul darajasida sikl yo'q (1-faza).
- Flutter: feature-first Clean Architecture, domen qatlami toza (4-faza).

### 16.3 Zaif tomonlar (aniq misollar)

- **Moliyaviy formula uch tilda** — `backend/src/common/services/sale-summary.service.ts` (342 qator), `frontend/src/lib/installment.ts` + `kassa.ts` + `costs.ts`, `lib/features/sales/domain/logic/installment.dart`; agregatlar allaqachon farqlanadi (BL-02/03/09, MOB-01) — CQ-01 (ARX-01 ning sifat tomoni).
- **Shablon/AvtoDiler qoldiqlari:** `backend/package.json:4-5` — "Enterprise AvtoHisob / Auto Dealer platform … Pure ESM", muallif "Antigravity Architecture Team"; CI branchi `abdulboriy-mahamatjanov`; ishlatilmaydigan `CacheModule` (INV-02); ikki jarayon menejeri (CQ-02).
- **"Sehrli satr" biznes qoida:** tannarx "Mashina olingan narxi" sarlavhali xarajat (ARX-04/BL-06) — CQ-03.
- **O'lik kod:** `currency`/`UZS` yo'llari, `promiseDate`, `VITE_API_V2=0` tarmoqlari, `OverheadStore`, mashina rasmi qo'shish kodi (BL-11, WEB-14, MOB-11, MOB-12) — CQ-04.
- **Ikki rol mexanizmi** `@OwnerOnly` va `@Roles('owner')` (API-08); UI'da noma'lum rol → `owner` (WEB-11/MOB-07) — CQ-05.
- **Testlanmaydigan vaqtga bog'liq test:** `tashkent-date.perf.spec.ts` ~6,7 mln hisobni standart 5 s timeout ichida qiladi (QA-01).
- Backend `strictPropertyInitialization: false` [F] `backend/tsconfig.json:20` (DTO'lar uchun odatiy, Info).

---

## 5-faza topilmalari

Format: ID | Severity | Tavsif | Fayl:qator | Dalil | Ta'sir | Tavsiya | Prioritet

| ID | Severity | Tavsif | Fayl:qator | Dalil | Ta'sir | Tavsiya | Prioritet |
|---|---|---|---|---|---|---|---|
| SEC-01 | **High** | Egasi va xodim uchun yagona autentifikatsiya omili — 4 xonali PIN (10 000 variant); taqiqlangan oddiy PIN ro'yxati yo'q; ikkinchi omil/yangi qurilma tasdig'i yo'q | `auth/dto/login.dto.ts:27`; `register.dto.ts:26`; `staff/dto/staff.dto.ts:34,68`; `admin/dto/admin.dto.ts:125,165`; `auth-lockout.ts:31-50` | [F] regex `^\d{4}$`; lockout hisobi 12.1: 30 kunda ≈5 %, yilda ≈55 % (tasodifiy PIN), oddiy PIN — birinchi soatda | Salonning butun moliyaviy daftari va mijozlar pasporti/JShShIR'iga kirish | Egasi uchun kamida 6 xona (yoki parol); `1234/0000/1111/…/tug'ilgan yil` taqiqi; yangi qurilmadan kirishda egasiga xabar yoki SMS-OTP; raqam bo'yicha urinishlar 24 soatda jami chegarasi | P1 |
| SEC-02 | Low | `ALLOWED_ORIGINS` berilmasa (yoki `*`) production'da ham har qanday origin `credentials:true` bilan qabul qilinadi | `config/app-config.service.ts:43-48`; `main.ts:79-92` | [F] | Cookie yo'qligi sababli amaliy xavf past; noto'g'ri sozlangan serverda boshqa sayt API'ni brauzer orqali chaqira oladi | Production'da `ALLOWED_ORIGINS` majburiy (bo'sh yoki `*` → ishga tushmasin) | P2 |
| SEC-03 | Medium | Veb uchun CSP yo'q (nginx ham, Vercel ham); nginx `location` bloklaridagi `add_header` server darajasidagi xavfsizlik sarlavhalarini bekor qiladi; tokenlar `localStorage` da (WEB-04) | `release/server/nginx-avtohisob.conf:68-112`; `frontend/vercel.json`; `frontend/src/api/http.ts:107-132` | [F] | XSS topilsa 30 kunlik refresh token o'g'irlanadi; `/sw.js`, `/assets/` HSTS/nosniff'siz | `Content-Security-Policy: default-src 'self'; connect-src 'self' <API>; frame-ancestors 'none'`; umumiy sarlavhalarni `include` snippet'ga olib har `location` ga qo'shish; refresh tokenni `HttpOnly; Secure; SameSite=Strict` cookie'ga | P1 |
| SEC-04 | Low | Access token 1 kun; chiqish (logout) uni bekor qilmaydi; admin token 12 soat, server tomonda bekor qilinmaydi, 2FA yo'q | `app-config.service.ts:132-133`; `admin-config.ts:19`; `admin-auth.service.ts:87-104` | [F] | O'g'irlangan token 24 soat (admin — 12 soat) ishlaydi; blok/PIN almashishi esa darhol o'chiradi | Access 15–60 daqiqa (refresh allaqachon bor); admin uchun TOTP va `ADMIN_ALLOWED_IPS` ni majburiy qilish | P2 |
| SEC-05 | Low | Lockout (telefon+IP, IP) va throttler hisoblari jarayon xotirasida — qayta ishga tushganda nolga tushadi, ko'p instansiyada bo'linadi | `auth-lockout.ts:28,59-62,178`; `app.module.ts:31-41` | [F] | Restart/deploy'dan keyin hujumchi qo'shimcha urinish oladi (raqam bo'yicha bazadagi hisob saqlanadi) | Redis storage (`@nestjs/throttler` storage, lockout) — 10 000 bosqichidan oldin | P3 |
| SEC-06 | Medium | PII (pasport raqami/rasmi, JShShIR) bazada ochiq, rasmlar diskda shifrlanmagan; `avtohisob-zaxira.sh` dump'i shifrlanmaydi | `common/services/passport-storage.service.ts:95-107`; `release/server/avtohisob-zaxira.sh:60-66` | [F] | Server yoki zaxira diski sizsa barcha mijozlar pasporti ochiq | Zaxirani `age`/`gpg` bilan shifrlash (A yo'li allaqachon shunday); diskni LUKS; rasmlarni ilova darajasida shifrlash ko'rib chiqilsin | P1 |
| SEC-07 | Low | `backend/uploads/` `.gitignore` da emas va lokal salon papkalari bor | `backend/.gitignore`; `backend/uploads/` (4 papka) | [F] `git check-ignore uploads` → yo'q | `git add .` mashina rasmlarini repo'ga qo'shadi | `uploads/` ni ignore qilish | P2 |
| SEC-08 | Info | Shaxsiy ma'lumotlarni O'zbekistonda saqlash talabi (lokalizatsiya) hosting tanlovida hisobga olinmagan | `frontend/.github/workflows/deploy.yml` (Vercel); `release/server/*` | [T] qonun talabi — yurist tasdig'i kerak | Huquqiy xavf | Server va zaxiralarni O'zbekiston hududida; Vercel'dan voz kechish yoki faqat statik qobiq | P2 |
| SEC-09 | Low | Ilova bazaga ega (owner) roli bilan ulanadi; migratsiya va ishchi jarayon bir rolda | `release/server/o-rnatish.sh:67-75` | [F] `createdb --owner=avtohisob` | SQLi/RCE bo'lsa `DROP`/`ALTER` mumkin | Migratsiya uchun egasi roli, ishchi uchun faqat DML huquqli rol | P3 |
| SEC-10 | Info | Bog'liqliklar zaiflik skaneri yurgizilmagan va CI'da yo'q | `backend/.github/workflows/deploy.yml`; `frontend/.github/workflows/deploy.yml` | [?] tashqi tarmoq ishlatilmadi | Ma'lum CVE'lar aniqlanmaydi | `pnpm audit --prod`, `npm audit`, Dependabot/Renovate | P2 |
| PERF-01 | Medium | Ilova holati jarayon xotirasida (lockout, throttler, `remindedOn`) va fayllar lokal diskda — gorizontal kengayish imkonsiz, bitta jarayon | `auth-lockout.ts:28`; `notifications.service.ts:162-195`; `upload-paths.helper.ts:4-6`; `ecosystem.config.cjs:6` | [F] | ~10 000 foydalanuvchidan oldin to'siq; bitta jarayon — bitta nosozlik nuqtasi | Redis + obyekt saqlash (S3-mos) + stateless instansiyalar | P2 |
| PERF-02 | Medium | Eslatma cron'i har 5 daqiqada, barcha salonlar ketma-ket, ustma-ust ishga tushishdan himoya yo'q (DB-08 ning kengayish tomoni) | `notifications/notifications.service.ts:162-195`; `notifications-reminders.ts:81-91` | [F] | ~1 000+ salonda bir yugurish 5 daqiqadan oshadi → parallel yugurishlar, takroriy ishlov, baza yuki; ko'p instansiyada ikki marta | `pg_try_advisory_lock` bilan bitta yugurish; salonlarni partiyalab; keyinchalik navbat (BullMQ) | P2 |
| PERF-03 | Medium | Hisobot va `/clients` har so'rovda salonning barcha faol sotuvlarini JS'da yig'adi, keshsiz | `reports.service.ts`; `clients` servisi; `app.module.ts` (`CacheModule` ishlatilmaydi) | [F] bench: 5 000 mashinali salonda `/clients` 487 ms / 680 KB, hisobotlar 290–414 ms | Bir vaqtda ko'p katta salon event loop'ni band qiladi | SQL agregatlar yoki materiallashtirilgan jadval + qisqa kesh; BL-01 bilan birga server agregatlariga o'tish | P2 |
| PERF-04 | Info | Har so'rovda JWT tekshiruvi uchun bazaga 1 so'rov (ataylab keshsiz) | `common/strategies/jwt.strategy.ts:16-19,72-75` | [F] | Hozir arzon (PK bo'yicha); 100 000 bosqichida sezilarli | Qisqa TTL kesh + blok/PIN almashishda invalidatsiya | P3 |
| PERF-05 | Low | Mobil APK universal (3 ABI) — 62 MB; veb dastlabki JS 540 KB (WEB-15) | `release/AvtoHisob-1.0.0.apk`; `frontend/src/App.tsx:7-24` | [F] `unzip -l`, `vite build` | Sekin tarmoqda o'rnatish/birinchi ochilish | Play uchun AAB (`flutter build appbundle`) yoki `--split-per-abi`; vebda sahifalarni `lazy` | P3 |
| QA-01 | Medium | Backend unit testlari to'liq yashil emas: `tashkent-date.perf.spec.ts` ~6,7 mln hisobni standart 5 s ichida qiladi va yuklangan mashinada yiqiladi (flaky) | `backend/src/common/helpers/tashkent-date.perf.spec.ts:18` | [F] `vitest run` 249/250, "Test timed out in 5000ms"; ⟨PERF_RERUN_SHORT⟩ | CI ishonchsiz bo'ladi, haqiqiy regressiya shovqinda yo'qoladi | Testga aniq `timeout` yoki kichikroq namunaviy oraliq; perf testlarni alohida konfiguratsiyaga | P1 |
| QA-02 | Medium | CI'da e2e (PostgreSQL servisi), lint, veb `vitest`, Flutter testlari yo'q; triggerlar mavjud bo'lmagan branchlarda, remote yo'q — CI hech qachon ishlamagan | `backend/.github/workflows/deploy.yml:4-12,40-48`; `frontend/.github/workflows/deploy.yml`; ildiz `.github` yo'q | [F] | Regressiya deploydan oldin ushlanmaydi | Uchala repo uchun CI: backend `tsc+oxlint+vitest+e2e (services: postgres)`, veb `tsc+vitest+build`, Flutter `analyze+test`; branch nomlarini tuzatish | P1 |
| QA-03 | Medium | Ma'lum buglar testlanmagan va tuzatilmagan: API-01/02 (500), BL-04, BL-05 | `get-cars.dto.ts:16-18`; `get-sales.dto.ts:16`; `create-sale.dto.ts:82-83`; `sales.controller.ts:80-107` | [F] grep testlarda 0; kod o'zgarmagan | Xodim OwnerOnly'ni chetlab o'tadi; nasiya naqd bo'lib yozilishi mumkin; 500 xatolar | Har biri uchun avval yiqiladigan e2e, keyin `@IsIn` tuzatish | P1 |
| QA-04 | Low | Coverage o'lchanmaydi va CI'da chegara yo'q (backendda `@vitest/coverage-v8` bor, vebda yo'q) | `backend/package.json:31,76`; `frontend/package.json` | [F] ⟨COV_SHORT⟩ | Qamrov kamayishi sezilmaydi | CI'da coverage hisoboti va minimal chegara (moliyaviy modullar uchun ≥ 80 %) | P3 |
| QA-05 | Medium | Backend, veb va Flutter moliyaviy formulasi uchun umumiy (golden) test to'plami yo'q; vebning moliyaviy yadrosi testsiz (WEB-05) | `sale-summary.service.ts`; `frontend/src/lib/installment.ts`; `lib/features/sales/domain/logic/installment.dart` | [F] | Uch implementatsiya jim ajralib ketadi (BL-02/03/09, MOB-01 allaqachon) | JSON fixture (kirish → kutilgan qarz/jadval/kassa) va uchala tilda bir xil test | P1 |
| OPS-01 | **High** | Uchta zid deploy yo'li: PM2 + git (DEPLOY.md, backend CI), systemd + paket (`release/server`), Vercel (veb CI); ikki xil zaxira tizimi va env fayli | `backend/DEPLOY.md:6,62,184-190`; `backend/.github/workflows/deploy.yml:61-85`; `release/server/*.sh`; `frontend/.github/workflows/deploy.yml` | [F] 15.1 jadval | Zaxirasiz migratsiya (`backup.env` yo'q → faqat ogohlantirish), 4000-portda ikki jarayon, veb ikki joyda turli sarlavhalar bilan | Bitta yo'lni tanlash (tavsiya: B — systemd + paket); DEPLOY.md, CI va `ecosystem.config.cjs` ni moslash yoki o'chirish; CI deploy B skriptini chaqirsin | P0 |
| OPS-02 | Medium | Deploy va server konfiguratsiyasi (`release/`) git'da emas; uchala repo'da commit/remote yo'q (INV-01) | ildiz `.gitignore:57`; `release/server/*` | [F] `git ls-files release` = 0 | Server qanday sozlangani tarixi yo'q, kompyuter yo'qolsa skriptlar ham yo'qoladi | `release/server/`, `*.md`, `*.ps1` ni versiyalash (APK va `lokal-*.txt` ni ignore'da qoldirib); remote + commit | P0 |
| OPS-03 | Medium | Zaxira: RPO 24 soat, WAL arxiv/PITR yo'q, tashqi nusxa ixtiyoriy va sukut bo'yicha sozlanmagan, tiklash sinalmagan | `release/server/avtohisob-zaxira.sh:22-25`; `zaxira.env.example`; `backend/DEPLOY.md:176-177` | [F] | Server yo'qolsa — bir kunlik to'lovlar va (tashqi nusxasiz) butun tarix yo'qoladi | Tashqi nusxani majburiy qilish (o'rnatishda tekshirish); `archive_mode`/pgBackRest yoki WAL-G; oylik tiklash mashqi | P0 |
| OPS-04 | Medium | Monitoring/alert yo'q: tashqi uptime, xato kuzatuvi, metrika, sertifikat/disk alerti | `release/server/*`; `health.controller.ts` | [F] faqat journald + zaxira Telegram'i | Nosozlik foydalanuvchi shikoyatigacha bilinmaydi | `/health` uchun tashqi uptime (UptimeRobot/healthchecks.io), Sentry (backend+veb+Flutter), disk/sertifikat alerti | P1 |
| OPS-05 | Medium | Rollback cheklangan: migratsiya qaytarilmaydi, CI deploy'da rollback yo'q, `cancel-in-progress: true` production deploy'ini migratsiya o'rtasida to'xtatishi mumkin | `release/server/yangilash.sh:8-9,46-60`; `backend/.github/workflows/deploy.yml:14-16` | [F] | Buzuq reliz yoki yarim migratsiya — qo'lda tiklash | Faqat oldinga mos (expand/contract) migratsiyalar; `cancel-in-progress: false`; smoke test (`/auth/me` + `/cars?limit=1`) | P1 |
| OPS-06 | Low | Muhit nomuvofiqligi: CI pnpm 9 / server pnpm 10; veb CI Node 20 / backend 22; `logrotate` journald'dagi backend loglarini qamramaydi | `deploy.yml:30-33`; `o-rnatish.sh:41`; `frontend/.github/workflows/deploy.yml`; `logrotate-avtohisob` | [F] | "CI'da o'tdi, serverda yiqildi" | Versiyalarni `packageManager`/`.nvmrc` bilan qotirish | P3 |
| OPS-07 | Low | Bitta 2 GB VPS (API + baza + nginx) — bitta nosozlik nuqtasi; DR rejasi yo'q | `avtohisob-backend.service`; `postgresql-avtohisob.conf` | [F]/[T] | Server nosozligida to'liq to'xtash | 1 000 bosqichidan oldin bazani alohida yoki boshqariladigan; DR hujjati (RTO/RPO) | P2 |
| OPS-08 | Low | Mobil reliz tayyor emas: `env/prod.json` bo'sh, demo APK eski `CN=AvtoDiler` kaliti bilan, universal APK, Play App Signing qarori yo'q | `env/prod.json`; `release/AvtoHisob-1.0.0-demo.apk`; `android/app/build.gradle.kts:17-50` | [F] (kalit — foydalanuvchi ma'lumoti) | Do'konga birinchi yuklashdagi kalit butun umrga qoladi | AvtoHisob uchun yangi upload kaliti + Play App Signing; AAB | P1 |
| OPS-09 | Info | TLS: HSTS `includeSubDomains`/`preload`siz, OCSP stapling yo'q | `release/server/nginx-avtohisob.conf:63`; `avtohisob-ssl.conf` | [F] | Kichik | Domen barqaror bo'lgach qo'shish | P3 |
| CQ-01 | Medium | Moliyaviy formula va agregatlar uch tilda alohida (ARX-01 ning sifat tomoni) | `backend/src/common/services/sale-summary.service.ts`; `frontend/src/lib/{installment,kassa,costs}.ts`; `lib/features/sales/domain/logic/installment.dart` | [F] | Har o'zgarish 3 joyda; farqlar allaqachon bor | Server — yagona manba (BL-01); klientlar faqat ko'rsatadi; o'tish davrida QA-05 | P1 |
| CQ-02 | Low | Shablon/AvtoDiler qoldiqlari: `package.json` tavsifi va muallifi, CI branchi, ikki jarayon menejeri, ishlatilmaydigan `CacheModule` | `backend/package.json:4-5`; `deploy.yml:9`; `ecosystem.config.cjs`; `app.module.ts:42-49` | [F] | Chalkashlik, noto'g'ri deploy | Tozalash | P3 |
| CQ-03 | Low | Tannarx "Mashina olingan narxi" sarlavhasiga bog'langan (ARX-04/BL-06) | `staff-access.helper.ts:56-63` | [F] | Matn o'zgarsa hisob buziladi | `cars.purchase_price` ustuni yoki `expense.kind` enum | P2 |
| CQ-04 | Info | O'lik kod klientlarda (BL-11, WEB-14, MOB-11, MOB-12) | 2–4-faza fayllari | [F] | Kod o'qilishi, hujum yuzasi | Olib tashlash | P3 |
| CQ-05 | Low | Ikki rol mexanizmi va UI'da fail-open rol (API-08, WEB-11, MOB-07) | `roles.guard.ts:37-48`; `api/mappers.ts:176`; `app_user.dart:9-12` | [F] | Chalkashlik | Faqat `@OwnerOnly`; noma'lum rol → `staff` | P3 |

**Jami (5-faza):** High 2 (SEC-01, OPS-01); Medium 14 (SEC-03, SEC-06, PERF-01…PERF-03, QA-01…QA-03, QA-05, OPS-02…OPS-05, CQ-01); Low 13 (SEC-02, SEC-04, SEC-05, SEC-07, SEC-09, PERF-05, QA-04, OPS-06…OPS-08, CQ-02, CQ-03, CQ-05); Info 5 (SEC-08, SEC-10, PERF-04, OPS-09, CQ-04).

### Oldingi faza savollariga javoblar (HOLAT.md)

- **`scripts/dealers.mjs` da salon o'chirish (DB-02):** CLI'da o'chirish buyrug'i yo'q [F] `scripts/dealers/dealers-cli.mjs` (grep `delete` — yo'q); admin API'da ham `DELETE` yo'q [F] `admin.controller.ts:66-132`; DEPLOY.md §4 qo'lda SQL'ni tavsiflaydi ("qaytarib bo'lmaydi; panelda ataylab yo'q"). DB-02 xavfi faqat qo'lda SQL orqali — Medium saqlanadi.
- **Cron ko'p instansiya/ustma-ust (DB-08):** himoya yo'q — PERF-02.
- **Lockout xaritalari xotirada:** tasdiqlandi — SEC-05 (raqam bo'yicha hisob bazada, shuning uchun asosiy himoya saqlanadi).
- **`prisma db push` triggerni yo'qotadimi:** `prisma:push` skripti mavjud [F] `package.json:24`; `db push` migratsiya SQL'idagi triggerlarni yaratmaydi [T] — production yo'llarida ishlatilmaydi (ikkala deploy `migrate deploy`), lekin skriptni olib tashlash tavsiya (CQ-02 ga qo'shimcha).
- **e2e API-01/02, BL-04, BL-05 ni qamraydimi:** yo'q — QA-03.
- **`passport-storage` yo'l xavfsizligi:** xavfsiz (12.5).
- **Ochiq havola tokeni loglarda (API-06):** hali ham — `request-logger` `safeLogPath` ga tayanadi [F] `request-logger.middleware.ts:49`.
- **Veb testlar/build/bundle:** 14.1 va 13.4; **hosting CSP:** SEC-03; **egasi PIN'i ham 4 xonali — lockout yetarlimi:** yo'q, SEC-01; **lokal disk 98 %:** bugun C: da ~5,9 GB bo'sh [F] `df`.
- **Mobil:** `flutter analyze`/`test` — 14.1; `allowBackup` — MOB-04 saqlanadi; R8/APK hajmi — PERF-05; `key.properties`/`*.jks` git'dan tashqarida [F]; Flutter CI yo'q — QA-02; `env/prod.json` — OPS-08.

### Ijobiy tomonlar
Production sirlari va Swagger uchun "xavfsiz bo'lmasa ishga tushmaydi" yondashuvi; har so'rovda bazadan sessiya tekshiruvi; atomik lockout; fayl yuklashda chuqur himoya; tenant izolyatsiyasi va parallel moliyaviy amallar e2e bilan isbotlangan; `o-rnatish.sh`/`yangilash.sh`/`avtohisob-zaxira.sh` sifatli, idempotent va eski AvtoDiler manzillaridan himoyalangan; statik tahlil uchala repo'da toza.
