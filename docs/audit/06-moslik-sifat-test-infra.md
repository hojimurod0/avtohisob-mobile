# 6-bosqich — Moslik, kod sifati, test, infratuzilma (PART 5–8)

Sana: 2026-12-02. Asos: ishchi daraxtlar (backend `0b35189`, frontend `421462e`, mobil `4b0d988` + commit qilinmagan o'zgarishlar). Faqat o'qish: loyiha fayllari, konfiguratsiya va loyiha bazasiga hech narsa yozilmadi. Jonli sinovlar faqat scratchpad'dagi **vaqtinchalik** PostgreSQL'da (port 5444, `persistent:false`) bajarildi.

> Bu fayl ikki qismda: **A qism** (shu sessiya) — testlar, drift, moslik matritsasi, kod sifati, infra. **B qism** (davom sessiyasi, pastda §9) — seed bilan jonli yuklama/poyga/IDOR testlari va `build_runner` qayta tiklanuvchanligi.

## 0. Bajarilgan buyruqlar (haqiqiy natija)

| Buyruq | Joy | Natija |
|---|---|---|
| `npx vitest run` | `backend/` | **17 fayl, 194 test — hammasi o'tdi** (15.3 s). `dealers.spec.mjs` ham shu 17 ichida |
| `npx oxlint src/ test/ scripts/` | `backend/` | 0 ogohlantirish, exit 0 |
| `npx tsc -p tsconfig.json --noEmit` | `backend/` | 0 xato |
| `npx vitest run` | `frontend/` | **5 fayl, 15 test — o'tdi** (2.2 s). Komponent testi yo'q |
| `flutter test --concurrency=1 --reporter=compact` | mobil | **264 test — hammasi o'tdi** (4 daq 39 s; o'tkazib yuborilgan yo'q) |
| `prisma migrate diff --from-migrations … --to-schema … --exit-code` (shadow — vaqtinchalik baza) | `backend/` | **"No difference detected"** — 20 migratsiya ↔ `schema.prisma` drift yo'q |
| `prisma migrate deploy` (vaqtinchalik `audit_db`) | — | 20 migratsiya, shu jumladan `20261202100000_staff_and_public_links`, toza bazaga xatosiz qo'llandi |
| `vitest run --config vitest.e2e.config.ts` (vaqtinchalik baza, test env) | `backend/` | **1/1 o'tdi** (`/health` 200). Izoh: `UPLOAD_DIR` mavjud bo'lmasa e2e'da health 503 qaytaradi — `main.ts:126` papkani yaratadi, test esa `main.ts` ni chetlab o'tadi (test muhiti xususiyati, prod xatosi emas) |
| Bog'liqliklar skaneri (import grep) | 3 repo | Haqiqiy ishlatilmagan bog'liqlik topilmadi (`cache-manager`, `multer`, `reflect-metadata`, `dotenv` — peer/yon-effekt importlari; mobil `cupertino_icons` — standart) |

**Ishga tushirilmagan:** zaxiradan tiklash (`restore.sh` — Windows'da `pg_dump`/`gpg` yo'q, D-9 ochiq), prod domenlarda `curl -I` (sarlavhalar, W-5) va serverda `ss -tlnp` (S-4) — server/domen kirish huquqi yo'q; B qismdagi jonli testlar.

## 1. Qisqa xulosa
- **P0 yo'q.** Testlar uch platformada yashil, migratsiya drifti yo'q, lint/typecheck toza.
- Moliyaviy yadro (nasiya jadvali, qarz, kechikish, kamomad, FIFO taqsimot) **uch platformada formula bo'yicha bir xil** — kod satrma-satr solishtirildi (§2). Pul bazada `BigInt` butun dollar, DTO `@IsMoney` → `IsInt` (`money.decorator.ts:10`) — tiyin muammosi yo'q (04-veb §9 savoli yopildi).
- Tasdiqlangan nomuvofiqliklar: **C-1** mobil "bugun" qurilma vaqti bo'yicha (Toshkent emas); **C-2** foyda: xarajatlar yuklanmaganda veb "ma'lum" deb hisoblaydi, mobil — yo'q; **C-3** uch platformada umumiy fixture testi yo'q (formulalar mos, lekin buni hech narsa kafolatlamaydi).
- Infra: deploy joyida (in-place) `git reset --hard → install → migrate → build → reload`, migratsiyadan oldin zaxira va keyin health tekshiruvi yo'q (**I-1, P2**); CI'da veb testlari, backend lint/e2e, mobil CI yo'q (**I-2, P2**); tashqi xato kuzatuvi/metrikalar yo'q (**I-3, P2**).

## 2. Moslik matritsasi (PART 5)

Belgilar: ✅ mos (kod bilan tasdiqlangan), ⚠️ nomuvofiqlik, ❌ yo'q. Joylar: backend `sale-summary.service.ts`/`.calc.ts`, veb `frontend/src/lib/installment.ts`/`costs.ts`, mobil `lib/features/sales/domain/logic/installment.dart`, `lib/features/costs/domain/logic/costs.dart`.

| Mavzu | Backend | Veb | Mobil | Holat / izoh |
|---|---|---|---|---|
| Pul turi va aniqlik | `BigInt` (12 maydon), `IsInt` DTO | `number` (butun) | `int`; `intFrom` → `num.toInt()` (`json_parsers.dart:60`) | ✅ (server butun qaytaradi; mobil kesish faqat noto'g'ri ma'lumotda ta'sir qiladi) |
| Valyuta | `currency:'USD'` qattiq (`sales-create.ts`) | $ | `calculatePlan(currency='UZS')` default, `somScale` shoxi (`installment.dart:31-46`) | ✅ amalda (USD'da shox ishlamaydi; `sell_cubit.dart:78` valyutani uzatadi). P3: o'lik so'm shoxi — §5 |
| Nasiya oyligi | `floor(financed/months)`, qoldiq oxirgi oyga | bir xil (`installment.ts:16-24`) | `financed ~/ months` (USD) | ✅ |
| Ustama (`ratePercent`) | doim `0` (`sales-create.ts`) | yo'q | parametr bor, chaqiruvlarda `0` (`sales_usecases.dart:131`, `sell_cubit.dart:78`) | ✅ (mobil `markup` getter o'lik — §5) |
| Qo'lda jadval | uzunlik = `months` majburiy (`sales-schedule.ts:95`), `financed` = yig'indi | `customSchedule` yig'indisi | `installmentAmount(i)` + `sale.months` sikli, `contractTotal = down + financed` | ✅ (backend tekshiruvi tufayli mos; mobil `months ≠ length` bo'lsa IndexError — faqat eski/buzuq ma'lumotda) |
| Shartnoma jami (`total`) | `down + financed` (nasiya) / `price` | bir xil | bir xil | ✅ |
| To'langan / qoldiq | bekor qilinmagan, `contractAmount ?? amount`, turi bo'yicha | bir xil | bir xil | ✅ |
| Boshlang'ich kamomad → oylikdan yopish | `downPaymentShortfall` | bir xil | bir xil | ✅ |
| Jadval holati (paid/overdue/partial/upcoming) | `due < today` → overdue | bir xil | `due.isBefore(now)` | ✅ formula; ⚠️ "today" manbai — C-1 |
| Kechikish kunlari | `diffInDays` (UTC, `floor`) | `daysBetween` (UTC, `round`) | `daysBetween` (UTC) | ✅ (sana-faqat qiymatlarda bir xil) |
| Oy qo'shish (31-yanvar → 28/29-fevral) | `addMonthsClamped` | `addMonths` (oy oxiriga qisish) | `addMonths` | ✅ |
| "Bugun" | `getTashkentToday()` (UTC+5) | `Intl … Asia/Tashkent` (`dates.ts:8`) | `DateTime.now()` qurilma vaqti (`dates.dart:5`, `installment.dart:110`) | ⚠️ **C-1** |
| To'lov taqsimoti (FIFO, kamomad birinchi) | `previewPaymentDistribution` | bir xil | bir xil | ✅ |
| Tannarx: "Mashina olingan narxi" sarlavhasi | `PURCHASE_EXPENSE_TITLE` (`staff-access.helper.ts:53`) | `PURCHASE_TITLE` | `purchaseExpenseTitle` | ✅ matn bir xil (L-2 ildizi saqlanadi) |
| Foyda = `price − (olingan + qo'shimcha)` | ❌ backendda yo'q (L-2) | `costs.ts` | `costs.dart` | ✅ formula; ⚠️ "ma'lum" sharti — **C-2** |
| Daromad (revenue) | — | `sale.price` | `sale.price` | ✅ (ustama 0, shuning uchun `price = down + financed`) |
| Olingan narxni o'zgartirish | DELETE + POST (atomik emas) | bir xil (W-4) | bir xil (M-4) | ⚠️ ma'lum: L-2/W-4/M-4/S-2 — yangi topilma emas |
| Idempotentlik (to'lov) | `Idempotency-Key` qo'llaydi | yubormaydi (W-3) | yuboradi | ⚠️ ma'lum: W-3 |
| Portfel yuklash / pagination | sahifalash + throttle 100/daq salon bo'yicha | butun portfel (W-1) | butun portfel (M-1) | ⚠️ ma'lum: W-1/M-1; jonli takrorlash — B qism |
| Rol/ruxsat (owner/staff) | `@OwnerOnly`, `staff-access.helper` maydon kesish | UI yashiradi | UI yashiradi | ✅ (backend — haqiqat manbai; S-2 istisno, ma'lum) |
| Sotuv validatsiyasi (sana, oylar 1–120, jadval) | `sales-schedule.ts` | `sellValidation.ts` (+test) | `sell_cubit` | ✅ backend oxirgi so'z; klient faqat UX |

### Tasdiqlangan nomuvofiqliklar

**C-1. Mobil "bugun" — qurilma vaqti, Toshkent emas — P3**
- Joy: `lib/core/utils/dates.dart:5` (`today() => dateOnly(DateTime.now())`), `installment.dart:110`. Backend `tashkent-date.helper.ts:5`, veb `dates.ts:8` — `Asia/Tashkent`.
- Ildiz: mobil vaqt mintaqasini hisobga olmaydi (faqat eslatmalar `local_reminder_scheduler.dart:37` da `Asia/Tashkent`).
- Ta'sir: telefon boshqa mintaqada (masalan, chet elda yoki noto'g'ri sozlangan) bo'lsa, kun chegarasida mobil "kechikdi"/"kutilmoqda" va kechikish kunini server/vebdan ±1 kun farq bilan ko'rsatadi. O'zbekistondagi telefonlarda (UTC+5) farq yo'q — shuning uchun P3.
- Tavsiya: mobil `today()` ni `DateTime.now().toUtc().add(Duration(hours: 5))` asosida qurish (O'zbekistonda yozgi vaqt yo'q) yoki `timezone` paketidan `Asia/Tashkent` (allaqachon bog'liqlikda).
- Tekshirish: `summarizeSale(..., asOf:)` bilan unit test + qurilma TZ'ni o'zgartirib qo'lda sinov.

**C-2. Foyda: xarajatlar yuklanmaganda "ma'lum" sharti farq qiladi — P3**
- Joy: veb `frontend/src/lib/costs.ts` `carCost()` — `expenses` yo'q bo'lsa `known: purchasePrice + totalExpenses > 0`; mobil `costs.dart:54,79` — yuklanmagan va `totalExpenses > 0` bo'lsa `CarCost.unknown`.
- Ildiz: backend `formatCar` `purchase_price` qaytarmaydi (`cars-format.ts:29-45`), shuning uchun vebda `purchasePrice` doim 0, `totalExpenses` esa olingan narx + qo'shimchalar yig'indisi. Faqat qo'shimcha xarajati bor (olingan narxi kiritilmagan) mashina vebda "foyda ma'lum" bo'lib, foyda oshirib ko'rsatiladi; mobil uni "olingan narx kiritilmagan" deb chiqaradi.
- Ta'sir: veb xarajatlarni bulk yuklab ulgurmaguncha (yoki yuklash xatosida) hisobot foydasi mobil bilan farq qiladi; yuklangandan keyin ikkalasi bir xil (`purchase > 0`). Tasdiqlanmagan: amalda qancha vaqt ko'rinadi.
- Tavsiya: vebda yuklanmagan holatni `known:false` qilish (mobil qoidasi) yoki — to'g'ri yechim — L-2: foydani backendda hisoblash.
- Tekshirish: `carCost(car, undefined)` uchun Vitest holati.

**C-3. Uch platforma uchun umumiy moliyaviy fixture yo'q — P2**
- Joy: backend `sale-summary.service.spec.ts` (445 qator), veb — `installment.ts` uchun test yo'q (5 test faylida yo'q), mobil — o'z testlari.
- Ta'sir: hozir formula mos (yuqoridagi jadval), lekin bir platformadagi o'zgarish boshqasini jimgina ajratib yuboradi (W-2, M-5 — qarz klientda qayta hisoblanadi).
- Tavsiya: `docs/fixtures/sale-summary.json` (kirish: sotuv + to'lovlar + `asOf`; chiqish: `total/paid/remaining/overdueAmount/overdueDays/schedule[].state`) — 10–15 holat: oddiy, kamomad, qo'lda jadval, bekor qilingan to'lov, 31-yanvar, kabisa yili, oxirgi oy qoldig'i, ortiqcha to'lov. Uch platformada bitta fayldan o'qiydigan test. Uzoq muddatda — mijozlar server `summary` sini ishlatsin (W-2/M-5).

## 3. Kod sifati (PART 6)
Oldingi bosqichlar fayl-darajada ko'rib chiqqan (02 §2, 04 §6, 05 §10); bu yerda faqat yangi/kesishuvchi kuzatuvlar:
- **Q-1 (P3) Mobil o'lik shoxlar:** `calculatePlan` dagi `ratePercent`/`somScale`/`roundTo` (`installment.dart:25-46`) va `Sale.markup` — mahsulot qarori bo'yicha valyuta faqat dollar, ustama 0. Xato emas, lekin moslik matritsasini murakkablashtiradi. Tavsiya: keyingi refaktorda olib tashlash (avval chaqiruvlar `ratePercent: 0` ekanini test bilan qotirish).
- **Q-2 (P3) `CacheModule` ulangan, ishlatilmaydi** (`app.module.ts:43`) — 02-bosqichda qayd etilgan; `cache-manager` bog'liqligi faqat shu uchun.
- **Q-3 (P3) E2E to'plami amalda yo'q:** `test/app.e2e-spec.ts` — bitta `/health` testi (29 qator). Xavfsizlik va moliyaviy oqimlar faqat mock'li unit testlarda.
- **Q-4 (P3) CI trigger shaxsiy shoxda:** `backend/.github/workflows/deploy.yml` — `abdulboriy-mahamatjanov` shoxi; deploy faqat `production` da, shuning uchun xavfsiz, lekin tozalash kerak.
- Ishlatilmagan bog'liqliklar: topilmadi (§0). `oxlint`/`tsc`/`flutter analyze` (05) toza.

## 4. Test qamrovi (PART 7)

| Tur | Holat | Bo'shliq |
|---|---|---|
| Backend unit (194) | ✅ sales/payments/staff/admin/hardening/sale-summary | Mock'li; tranzaksiya/poyga (L-3) sinalmaydi |
| Backend integratsiya/e2e | ⚠️ 1 test | Haqiqiy bazada sotuv→to'lov→void, IDOR, rol, throttle yo'q |
| Veb unit (15) | ⚠️ `lib/` ning 5 funksiyasi | `installment.ts`, `costs.ts` testsiz (W-2); komponent testi yo'q |
| Mobil (264) | ✅ domain/data/bloc/widget | Fixture bilan backendga moslik testi yo'q (C-3) |
| E2E (UI) | ❌ | Playwright/integration_test yo'q |
| Decimal aniqlik | ✅ dizayn bo'yicha (butun dollar) | `MAX_MONEY` chegarasi testlanganmi — tasdiqlanmagan |
| Takroriy tranzaksiya | ✅ backend unit (Idempotency) | Veb kalit yubormaydi (W-3) |
| Bir vaqtdagi so'rov | ❌ | L-3 — B qismda jonli |
| Katta ma'lumot / pagination | ❌ | W-1/M-1/P-1 — B qismda jonli |
| Tarmoq uzilishi | ⚠️ mobil offline testlari bor (05) | Veb yo'q |

## 5. Infratuzilma (PART 8)

**I-1. Deploy joyida, oldindan zaxira va keyin tekshiruvsiz — P2**
- Joy: `backend/.github/workflows/deploy.yml` deploy skripti: `git reset --hard origin/production → pnpm install --frozen-lockfile → prisma:generate → prisma:deploy → build → pm2 startOrReload`.
- Ildiz: bitta katalogda ishlayotgan jarayon ostida `node_modules` va `dist` almashtiriladi; migratsiya build'dan **oldin**; zaxira faqat cron (kunlik) va qo'lda tavsiya (`DEPLOY.md:181`); reload'dan keyin `/health` tekshiruvi va orqaga qaytarish yo'q.
- Ta'sir: build xato bersa (`script_stop`) baza yangi sxemada, eski `dist` ishlayveradi; additive migratsiyalarda odatda zararsiz, buzuvchi migratsiyada — ishlamay qolish. `pnpm install` vaqtida jonli jarayon lazy-import qilsa — kutilmagan yiqilish (tasdiqlanmagan).
- Tavsiya: (1) migratsiyadan oldin `scripts/backup/db-backup.sh`; (2) build'ni yangi katalogda (`releases/<sha>`) yoki CI'da qilib artefakt yuborish, keyin migratsiya va symlink almashtirish; (3) reload'dan keyin `curl -fsS localhost:4000/health` va xatoda oldingi relizga qaytish.
- Tekshirish: staging'da buzilgan build bilan deploy sinovi.

**I-2. CI qamrovi to'liq emas — P2**
- Backend CI: build + unit test bor; lint (`oxlint`), `tsc --noEmit` (build qiladi), e2e yo'q. Veb CI: typecheck + build; **Vitest yo'q** (W-14). Mobil: CI yo'q, reliz `release/mobil-build.ps1` qo'lda (M-14).
- Tavsiya: backend CI'ga `pnpm lint` va Postgres service bilan `test:e2e`; veb CI'ga `npm test`; mobil uchun `flutter analyze && flutter test` (GitHub Actions, Linux runner).
- pnpm 9 (CI) vs 10 (`DEPLOY.md`): lockfile `9.0` ikkalasiga mos, build ruxsatlari `package.json` `pnpm.onlyBuiltDependencies` da ham bor (pnpm 9 o'qiydi), `pnpm-workspace.yaml` `allowBuilds` pnpm 9 da e'tiborsiz — **amalda muammo emas (P3)**, lekin versiyani `packageManager` maydoni bilan qotirish tavsiya. 01 §12.6 savoli yopildi.

**I-3. Kuzatuv va ogohlantirish yo'q — P2**
- Bor: `/health` (DB, heap, baza hajmi, disk — `HEALTH_DISK_MIN_FREE_MB`), PM2 loglari, `request-logger` + redaksiya, `AuditLog` (admin amallari).
- Yo'q: Sentry/xato kuzatuvi (backend, veb, mobil crash), metrikalar (so'rov vaqti, 429/5xx soni, pool), log rotatsiyasi tasdiqlanmagan (`pm2-logrotate` hujjatda bormi — tekshirilmagan), tashqi uptime monitor.
- Tavsiya (minimal, bitta server uchun): UptimeRobot/Healthchecks → `/health`; cron zaxira muvaffaqiyatini Healthchecks ping bilan; Sentry (backend + veb + Flutter) bepul tarifi; `pm2 install pm2-logrotate`; Nginx `$request_time` logi. Ogohlantirish: 5xx > 1%/5 daq, 429 keskin o'sishi (W-1/M-1 belgisi), disk < 2 GB, zaxira 26 soatdan beri yo'q.

**Boshqa infra kuzatuvlari**
- **Kengayish:** PM2 `instances: 1`, `max_memory_restart: 1G` (`ecosystem.config.cjs`). Throttler xotirada (`app.module.ts:32-41`, storage berilmagan) — bitta jarayon uchun to'g'ri; cluster/ikkinchi serverga o'tishda chelaklar bo'linadi va restartda nollanadi (Redis storage kerak bo'ladi). Lockout bazada (`auth-lockout.ts`) — kengayishga tayyor. Hisobotlar xotirada (P-1) — vertikal tor joy.
- **Throttle strategiyasi (05 §13 savoli):** chelak salon bo'yicha (`custom-throttler.guard.ts:20`) — 5 xodimli salonda 100/daq hammaga umumiy, W-1/M-1 to'liq yuklash bilan birga bitta qurilma chelakni tugatadi. Tavsiya: kalit `dealershipId:userId` (yoki staffId) + salon uchun yuqoriroq umumiy chegara; o'qish (GET) va yozish (POST) uchun alohida chelak; asosiy yechim — W-1/M-1 (inkremental yuklash).
- **Zaxira/tiklash:** `db-backup.sh` (pg_dump + uploads tar + gpg), `restore.sh`, `restore-dealer.mjs` mavjud va hujjatlashgan (`DEPLOY.md:148-155`); tiklash sinovi bu kompyuterda bajarilmagan (`DEPLOY.md:173` ham shuni aytadi) — **D-9 ochiq**: serverda oyiga bir marta bo'sh bazaga tiklash mashqi tavsiya.
- **Muhitlar:** prod/test shoxlari bor (`production`, `test`), lekin alohida staging server hujjatlanmagan; veb Vercel (`vercel.json` da backend domeni hali `BACKEND_DOMAIN_NI_YOZING`, W-11) — qaysi deploy yo'li haqiqiy ekani serverga kirmasdan aniqlanmaydi.
- **Indekslar:** 25 ta `@@index/@@unique` (01 §7); drift yo'q. Yuklama ostida `EXPLAIN` — B qism (P-1).
- Diskdagi artefaktlar (01 §12.4): `backend/be.log`, `uploads/`, `storage/` — `.gitignore` da, repoga tushmaydi; serverda `UPLOAD_DIR` repodan tashqarida bo'lishi kerak (`DEPLOY.md:150`), aks holda `git reset --hard` ga chidamli, lekin zaxira yo'lini chalkashtiradi.

## 6. Oldingi bosqich savollariga javoblar (yopilganlari)
- 02 §7 L-2 (costs.ts ↔ mobil) — formula bir xil, "ma'lum" sharti farq qiladi (C-2). `prisma migrate diff` — drift yo'q.
- 04 §9 tiyinli summalar — yo'q: backend `BigInt` + `IsInt`. Vitest ishga tushirildi (15/15); CI'ga qo'shilmagan (I-2).
- 05 §13 `flutter test` — 264/264. Sana — C-1. Throttle strategiyasi — §5. Olingan narx oqimi — uch platformada bir xil DELETE+POST (ma'lum L-2/W-4/M-4).
- 01 §12.6 pnpm 9/10 — amalda muammo emas (I-2).
- **Ochiq (server/domen kirishi kerak):** S-4 (`ss -tlnp`, firewall, `TRUST_PROXY`), prod `.env` qiymatlari, W-5 sarlavhalar (`curl -I`), W-11 deploy yo'li, D-9 tiklash. Yakuniy hisobotda "tekshirilmagan" deb ko'rsatilsin.

## 7. Topilmalar jadvali (A qism)

| ID | Jiddiylik | Qisqacha | Joy |
|---|---|---|---|
| C-3 | P2 | Uch platforma uchun umumiy moliyaviy fixture/test yo'q | `installment.ts` testsiz; `sale-summary.service.spec.ts`; mobil testlar |
| I-1 | P2 | Deploy joyida, zaxirasiz, health/rollback'siz | `backend/.github/workflows/deploy.yml` |
| I-2 | P2 | CI: veb test, backend lint/e2e, mobil CI yo'q | ikkala `deploy.yml`, mobil |
| I-3 | P2 | Xato kuzatuvi/metrika/ogohlantirish yo'q | butun tizim |
| C-1 | P3 | Mobil "bugun" qurilma vaqti bo'yicha | `lib/core/utils/dates.dart:5` |
| C-2 | P3 | Foyda "ma'lum" sharti veb ↔ mobil farqi (yuklanmagan holat) | `frontend/src/lib/costs.ts` `carCost`, `costs.dart:54,79` |
| Q-1 | P3 | Mobil o'lik so'm/ustama shoxlari | `installment.dart:25-46`, `sale.dart:110` |
| Q-2 | P3 | `CacheModule` ishlatilmaydi | `app.module.ts:43` |
| Q-3 | P3 | E2E bitta test | `test/app.e2e-spec.ts` |
| Q-4 | P3 | CI shaxsiy shoxda trigger | `backend/.github/workflows/deploy.yml` |
| I-4 | P3 | pnpm versiyasi qotirilmagan (9 vs 10) | `package.json`, CI |

## 8. Kuchli tomonlar
- Moliyaviy formula uch platformada aynan bir xil, izohlarda o'zaro havola bor; pul — butun dollar `BigInt`, `IsInt` validatsiya.
- Migratsiyalar toza bazaga to'liq qo'llanadi, drift yo'q.
- Testlar tez va barqaror: 194 + 15 + 264, flaky yo'q (bir martalik yugurish).
- Zaxira/tiklash skriptlari va diler bo'yicha tiklash mavjud va hujjatlashgan.

## 9. B qism — davom sessiyasi uchun (jonli testlar)
Vaqtinchalik baza: `C:\Users\user\AppData\Local\Temp\claude\f53902446af4c67e\281ea38a-9f5c-4f9b-916c-7f732f093d3d\scratchpad\epg` → `node start.mjs` (port 5444, `audit`/`audit`, bazalar `audit_db`, `audit_shadow`; `persistent:false` — to'xtatilganda ma'lumot o'chadi, keyin `npx prisma migrate deploy --config <epg>/prisma.audit.config.ts` qayta). Backend'ni shu bazaga test env bilan ko'tarish mumkin (`DATABASE_URL`, `JWT_*_SECRET_KEY`, `ADMIN_JWT_SECRET`, `UPLOAD_DIR` — scratchpad). Loyiha `.env` va lokal 5433 bazasiga tegmang.

Qilinadigan (har biri — buyruq va haqiqiy natija bilan shu faylga "§10. B qism natijalari" sifatida qo'shilsin):
1. **L-3 poygasi:** bitta to'lovni parallel 2–5 marta `void` qilish → `payments` holati, qoldiq, audit yozuvlari.
2. **IDOR/rol to'plami:** 2 salon + owner/staff; har `:id` endpointga boshqa salon id'si bilan so'rov → 404 kutiladi; xodim bilan `@OwnerOnly` yo'llar → 403; guard'siz yo'l yo'qligi (S-3).
3. **W-1/M-1:** seed (masalan, 1 salon, 3 000 mashina, 3 000 sotuv, 30 000 to'lov) → veb/mobil yuklash ketma-ketligini (`limit`/`page` bilan GET'lar) skriptda takrorlab so'rovlar soni va 429 paydo bo'lish nuqtasi; keyin to'lov POST'i 429 oladimi.
4. **P-1:** shu seed bilan hisobot endpointlari vaqti va backend RSS xotirasi.
5. **`build_runner` qayta tiklanuvchanligi:** mobil loyihani `build/`, `.dart_tool/` siz scratchpad'ga nusxalab, `dart run build_runner build --delete-conflicting-outputs`, so'ng `*.g.dart` ni asl bilan `diff`.
6. Imkon bo'lsa: S-1 (PIN brute-force) va S-2 (xodim olingan narx) uchun jonli so'rov bilan tasdiq.
Disk ~8 GB: og'ir buyruqlarni bittadan; seed hajmini disk holatiga qarab tanlang.

## 10. B qism natijalari (jonli testlar, 2026-12-02)

**Muhit.** Vaqtinchalik PostgreSQL (scratchpad, port 5444, `persistent:false`) → `npx prisma migrate deploy --config <epg>/prisma.audit.config.ts` ("All migrations have been successfully applied"). Backend ishchi daraxtdan **scratchpad'ga** kompilyatsiya qilindi (`npx tsc -p tsconfig.json --outDir <scratch>/be/dist --incremental false` — loyiha `dist/` ga tegilmadi), `node_modules` junction orqali; cwd = scratchpad (loyiha `.env` yuklanmadi), env: `DATABASE_URL` (5444), `JWT_*_SECRET_KEY`, `ADMIN_JWT_SECRET`, `UPLOAD_DIR` (scratch), `NODE_ENV=development`, `PORT=4555`, `THROTTLE_*` — standart (100/60 s). Generatsiya qilingan Prisma klient sxemasi ishchi `schema.prisma` bilan bir xil (diff bo'sh). Test skriptlari — scratchpad `t/*.mjs` (Node 22 `fetch`, `pg`). Tugagach backend va baza to'xtatildi, vaqtinchalik ma'lumotlar o'chirildi. Loyiha fayllari, `.env` va 5433 bazasi o'zgartirilmadi.

### 10.1. L-3 — `void` poygasi (`l3.mjs`)
| Senariy | Natija |
|---|---|
| (a) bitta to'lovni **5 ta parallel** `POST /payments/:id/void` | `200, 409, 409, 409, 409` (`PAYMENT_ALREADY_VOIDED`); `audit_log` da `payment.void` = **1**; `payments` qatori `is_voided=true`, sabab — birinchi so'rovniki; qoldiq to'g'ri (3000). **Ikki marta bekor qilish yo'q** ✔ |
| (b) `void(X)` ‖ oxirgi to'lov — **deterministik**: tashqi ulanishda `SELECT 1 FROM dealerships WHERE id=$1 FOR NO KEY UPDATE` bilan `createPayment` ni `receiptCounter` qadamida (sotuv qulfi va qoldiq hisobidan **keyin**) to'xtatib turib, shu payt `void(X)` | boshlang'ich: `active, remaining=1000`; `void` → 200; oxirgi to'lov → 201; **yakuniy holat: `status=closed`, `remaining=1000`** (X bekor qilingan, qarz 1000 qoldi). Xaridor `/debtors` da **yo'q** — qarz hisobotlardan "yo'qoladi". **L-3 tasdiqlandi** |
| (c) qulfsiz tabiiy poyga: 30 marta `void` ‖ oxirgi to'lov `Promise.all` (localhost) | `CLOSED + qoldiq>0` = **0/30** — oyna tor (bir necha ms); amalda kam uchraydi, lekin (b) mexanizm mavjudligini isbotlaydi |

Xulosa: L-3 — **P2, tasdiqlandi**. Tuzatish 02 §L-3 dagidek: `void` tranzaksiyasida `SELECT … FROM sales … FOR UPDATE` va holatni qayta hisoblangan qoldiqdan chiqarish. Regressiya testi uchun (b) usuli (tashqi qator qulfi) tayyor retsept.

### 10.2. IDOR / rol to'plami (`fixture.mjs`, `idor.mjs`, `idor2.mjs`, `roles.mjs`)
Fixture: 2 salon (A, B), har birida owner + staff (PIN), 2 mashina, xarajat, nasiya sotuv, to'lov, bildirishnoma.

| Tekshiruv | Natija |
|---|---|
| A egasi tokeni bilan B'ning **34 ta** `:id` yo'li (GET/PUT/POST/DELETE: cars, expenses, photos, passport-photo ×4, sales, report-text, passport, payments, preview, receipt, void, public-link ×2, notifications read, staff PATCH/reset-pin, cancel, car DELETE) + 5 ta multipart yuklash (`photo` maydoni, haqiqiy PNG) | hammasi **404** (`CAR_NOT_FOUND`, `SALE_NOT_FOUND`, `PAYMENT_NOT_FOUND`, `STAFF_NOT_FOUND`, `EXPENSE_NOT_FOUND`, `NOTIFICATION_NOT_FOUND`, `CAR_PHOTO_NOT_FOUND`); `GET /expenses?car_ids=<B>` → 200, **bo'sh ro'yxat**; `POST /sales {car_id:<B>}` → 404. Nazorat: A→A rasm yuklash 201. Keyin B tokeni bilan: sotuv `active`, to'lovlar 2 ta / 0 bekor, public_link yo'q, mashina/xarajat/xodim/bildirishnoma o'zgarmagan ✔ |
| Xodim tokeni → **18 ta** `@OwnerOnly` yo'l (car/expense DELETE, void, legacy, cancel, overheads ×3, reports cash/today/month, settings ×2, staff ×4, sync/import) | hammasi **403 `FORBIDDEN_FOR_STAFF`** ✔ |
| Xodim → ruxsat etilgan 9 yo'l (cars, sales, payments, clients, debtors, reports/overdue, notifications, me, sale) | hammasi 200 ✔ |
| **Tokensiz 67 yo'l** (barcha controller'lar) | 401, faqat: `DELETE /devices/:token` → 200 (`OptionalJwtAuthGuard`, ma'lum S-10, P3), `GET /public/sales/:token` → 404 (`@Public`, niyat), `/admin/*` → 404 (`ADMIN_LOGIN` berilmagan — admin o'chiq). **Guard'siz qolgan yo'l topilmadi** — S-3 (fail-open) xavfi hozircha nazariy ✔ |

### 10.3. S-1, S-2, S-12 — jonli tasdiq (`s1.mjs`, `s12.mjs`)
- **S-1 (PIN):** bitta IP (127.0.0.1) dan noto'g'ri PIN: 1–4 → 401, **5-dan 429** `TOO_MANY_ATTEMPTS`; to'g'ri PIN ham → 429. Boshqa loopback IP'lar (`localAddress` 127.0.0.2/3/4) dan har biri 5 tadan: .2 va .3 — 4×401 + 429; **.4 — birinchi urinishdan 429** (telefon qavati: 15 xato barcha IP'lardan); yangi IP .9 dan **to'g'ri PIN → 429**. Tasdiqlandi: (1) 15 daqiqalik oynada tarqatilgan hujum ~12–15 ta PIN tekshira oladi (≈1 150–1 440/sutka, 03 §S-1 hisobi bilan mos); (2) begona odam 15 ta so'rov bilan egasini **15 daqiqaga bloklaydi** (DoS) — hech qanday IP'dan kirib bo'lmaydi. 429 javobida `Retry-After` sarlavhasi yo'q. **S-1 — P1, tasdiqlandi.**
- **S-2:** xodim `POST /cars/:id/expenses {title:"Mashina olingan narxi"}` → **201**; registr/bo'shliq varianti `" mashina OLINGAN narxi "` → ham **201**. Egasi ikkala yozuvni ko'radi (tannarx +2), xodim ko'rmaydi (javob filtri ikkala variantni ham yashiradi). **S-2 — P2, tasdiqlandi.**
- **S-12:** xodim `POST /sales {is_legacy:true, sale_date:"2025-01-10"}` → **201**, `is_legacy=true` (`/sales/legacy` esa xodimga 403). **Tasdiqlandi** (P3, mahsulot qarori kerak).

### 10.4. W-1 / M-1 — seed bilan yuklama (`seed.mjs`, `w1.mjs`)
Seed (salon E): API orqali shablon (mashina + 2 xarajat + nasiya 12 oy + 10 to'lov), so'ng SQL `INSERT … SELECT` bilan klonlash → **3 000 mashina, 3 000 sotuv, 33 000 to'lov, 6 000 xarajat** (4,9 s; baza 28 MB).

**Muhim tuzatish (yangi, T-1):** throttle chelagi **salon bo'yicha umumiy emas**. `@nestjs/throttler` 6.7.1 standart `generateKey` = `sha256("<Controller>-<handler>-default-<tracker>")` (`node_modules/@nestjs/throttler/dist/throttler.guard.js:165-167`), tracker = `user:<JWT sub>` (`custom-throttler.guard.ts:20-35`; global guard JWT guard'dan oldin ishlaydi, shuning uchun `sub` ishlatiladi), xodim tokenida `sub` = xodim id. Demak limit **100/60 s — har foydalanuvchi × har endpoint bo'yicha alohida**. Jonli dalil quyida.

| Senariy | Natija |
|---|---|
| **Veb** `loadAll` (`limit=100`, 3 zanjir parallel, 429 da GET ≤5 s kutib 1 marta qayta — `http.ts:225-230` dagidek) | cars 30 + sales 30 sahifa o'tdi, **429 #161-so'rovda** — `/payments … page=101` (ya'ni `/payments` handler'ining 101-chaqiruvi); qayta urinish ham 429 (`reset=55`) → **`loadAll` rad etildi, 13,4 s**. Shu zahoti egasi `POST …/payments/preview` → 200, xodim `GET /cars` → 200 |
| **Mobil** yuklash #1 (`limit=500`, `api_client.dart` dagidek) | **78 so'rov, 10,4 s, 429 yo'q**: cars 6 sahifa (o'rt. 499 ms), sales 6 (o'rt. 529 ms, max 843), payments 66 (o'rt. 144 ms) |
| **Mobil** yuklash #2 shu daqiqada (har yozuvdan keyingi `DataChanges` reload) | **429 #47-so'rovda** — `/payments page=35` (66+34=100) → yuklash muvaffaqiyatsiz |
| GET `/payments` chelagi tugagandan keyin haqiqiy `POST /sales/:id/payments` | **201** (boshqa handler — boshqa chelak); egasi `GET /payments` → 429, `GET /sales` → 200 |

Xulosa:
- **W-1 — P1 qoladi, chegarasi aniqlashtirildi:** veb birinchi yuklashi biror ro'yxat (amalda to'lovlar) **>10 000 yozuv** (100 sahifa × 100) bo'lganda **har safar** muvaffaqiyatsiz (33 000 to'lovda tasdiqlandi). 04-veb dagi "≈9 500 yozuv jami" bahosi o'rniga "har bir ro'yxat bo'yicha 10 000". "20 000 dan keyin jim kesish" amalda yetib bo'lmaydi — undan oldin 429 bilan butunlay yiqiladi. "Reload'dan keyin to'lov POST 429" (W-1 band 2) — **tasdiqlanmadi** (POST alohida chelak). Bir daqiqada 2 reload esa `/payments` >5 000 bo'lganda yiqiladi.
- **M-1 — P1 qoladi, mexanizm tuzatildi:** bitta yuklash 50 000 to'lovgacha (100 × 500) o'tadi, lekin **bir daqiqada ikkinchi reload** `/payments` sahifalari yig'indisi >100 bo'lganda (masalan, 33 000 to'lovda 66+66) 429 bilan yiqiladi — mobil har yozuvdan keyin reload qilgani uchun bir daqiqada 2 ta to'lov kiritish yetarli. Chelak "salon bo'yicha umumiy" emas: egasining veb + telefoni (bir `sub`) bitta chelakda, har xodim — o'z chelagida. To'lov POST'i 429 olmaydi (05 dagi da'vo tasdiqlanmadi).
- **T-1 (yangi, P3):** handler bo'yicha chelak umumiy suiiste'mol himoyasini zaiflashtiradi (bitta token barcha endpointlar bo'yicha ~100 × N so'rov/daq), xodimlar soni bilan ko'payadi. Tavsiya: `generateKey` ni tracker bo'yicha (handler'siz) qilish yoki o'qish/yozish uchun ikki nomli throttler; W-1/M-1 tuzatilmaguncha global limitni pasaytirmang.

### 10.5. P-1 — hisobot tezligi va xotira (`p1.mjs`, `p1b.mjs`, `p1c.mjs`)
Backend RSS — `Get-Process` `WorkingSet64`/`PeakWorkingSet64` (Windows, localhost; prod Linux'da raqamlar farq qilishi mumkin, nisbat muhim). Boshlang'ich RSS ~101 MB.

| Endpoint | Kichik salon A, ms | Salon E (3 000/33 000), ms (3 marta) | Javob | RSS keyin |
|---|---|---|---|---|
| `/reports/cash?date=` | 318 (isinish) | 1 226 / 1 081 / 1 505 | <1 KB | 420 MB |
| `/reports/today-payments` | 20 | 25 / 19 / 19 | 3 KB | 98 MB |
| `/reports/month?month=` | 403 | 1 949 / 1 512 / 1 564 | 552 KB | 423 MB |
| `/reports/month?mode=left` | 20 | 1 765 / 1 640 / 1 615 | <1 KB | 468 MB |
| `/reports/overdue` | 22 | 1 566 / 1 653 / 1 577 | 549 KB | 493 MB |
| `/clients` | 18 | 1 843 / 1 756 / 1 728 | 645 KB | 495 MB |
| `/debtors` | 36 | 1 665 / 1 562 / 1 580 | 549 KB | 493 MB |
| `/sales?page=1&limit=100` (nazorat) | 26 | 119 / 116 / 84 | 215 KB | 109 MB |
| `/payments?from&to&limit=100` (nazorat) | 19 | 36 / 39 / 32 | 42 KB | 112 MB |

Parallel yuklama (bitta salon E):
- 10 ta parallel `/reports/month` → jami **17,0 s** (har biri ~17 s), RSS 111 → **661 MB**.
- 10 ta parallel `/clients` → **16,6 s**, RSS **943 MB**; 15 ta parallel → 24,1 s, eng yuqori working set **944 MB** (`ecosystem.config.cjs:9` `max_memory_restart: '1G'` ga juda yaqin — oshsa PM2 butun jarayonni, ya'ni **barcha salonlarni** qayta ishga tushiradi; oshishi tasdiqlanmadi).
- 5 ta parallel `/reports/overdue` paytida: **`/health` → 503** (2,1 s; `memory_heap` 300 MB chegarasi — `health.controller.ts:64`), **boshqa salon A** `GET /cars?limit=1` → 353 ms (odatda ~20 ms); og'ir so'rovlar max 8,2 s. Yuklamasiz `/health` → 200.

Xulosa: **P-1 — P2, tasdiqlandi va kuchaytirildi**: 3 000 shartnomali salonda har bir hisobot/`clients`/`debtors` ~1,5–1,9 s va sahifalashsiz 0,5–0,65 MB javob; bir salonning parallel hisobotlari (masalan, egasi + xodimlar + veb oynalar) event loop'ni band qilib, **boshqa salonlarni sekinlashtiradi** va health'ni 503 ga tushiradi ("shovqinli qo'shni", ko'p salonli bitta server uchun muhim). Agar monitoring/qayta ishga tushirish health'ga bog'lansa (I-1/I-3 tavsiyasi), bu yolg'on nosozlik signallari beradi. Tavsiya (02 §P-1 ga qo'shimcha): agregatlarni SQL'da (`SUM … GROUP BY`), `clients/debtors/overdue` ga sahifalash, hisobot endpointlariga qisqa kesh (CacheModule allaqachon ulangan — Q-2), heap chegarasini real yuklama asosida tanlash.

### 10.6. `build_runner` qayta tiklanuvchanligi (`br/` nusxa)
| Buyruq (scratchpad nusxa: `lib/`, `pubspec.*`, `analysis_options.yaml`, `assets/`; `build/`, `.dart_tool/` siz) | Natija |
|---|---|
| `flutter pub get --offline` (Flutter 3.41.6) | "Got dependencies!" (2 daq 38 s); `pubspec.lock` o'zgarmadi |
| 6 ta `*.g.dart` o'chirildi → `dart run build_runner build --delete-conflicting-outputs` | 3 daq 29 s, "Built with build_runner/aot in 180s; wrote 12 outputs", xatosiz; 6 ta fayl qayta yaratildi |
| Bo'shliqlarsiz solishtirish (`tr -d ' \t\r\n'` + `md5sum`) | 5/6 aynan bir xil; `expense_dto.g.dart` — faqat oxirgi vergul (trailing comma) farqi. **Mazmunan 6/6 bir xil** ✔ |
| Matn bo'yicha `diff` | 2/6 bir xil (`auth_dto`, `car_photo_dto`), 4/6 — faqat formatlash (qator uzunligi) |
| `dart format` (page_width 140) dan keyin `diff` | 4/6 bir xil; `auth_dto`, `sale_dto` — baribir formatlash farqi |

Xulosa: kod generatsiyasi **mazmunan qayta tiklanadi**. **R-1 (yangi, P3):** commit qilingan `*.g.dart` lar turli formatda (bir qismi generator standarti, bir qismi `dart format` 140) → har qayta generatsiyada shovqinli diff. Tavsiya: bitta qoida (`build_runner build -d && dart format lib`) README/CI'da, CI'da `git diff --exit-code` tekshiruvi. Eslatma: `car_photo_dto.dart` va `car_photo_dto.g.dart` ishchi daraxtda **kuzatilmagan** (`??`) — commit paytida ikkalasini birga qo'shish kerak, aks holda toza klonda yig'ilmaydi.

### 10.7. Topilmalar jadvali (B qism)
| ID | Jiddiylik | Holat | Qisqacha | Dalil |
|---|---|---|---|---|
| S-1 | P1 | tasdiqlandi (jonli) | PIN: tarqatilgan ~12–15 urinish/15 daq; 15 so'rov bilan egasini bloklash (DoS) | §10.3 |
| W-1 | P1 | tasdiqlandi, chegara aniqlandi | Veb: biror ro'yxat >10 000 → birinchi yuklash 429 bilan yiqiladi; POST 429 — yo'q | §10.4 |
| M-1 | P1 | tasdiqlandi, mexanizm tuzatildi | Mobil: 2-reload/daqiqa `/payments` >100 sahifa → 429; chelak salon emas, foydalanuvchi × endpoint | §10.4 |
| L-3 | P2 | tasdiqlandi (deterministik) | `void` ‖ oxirgi to'lov → `CLOSED` + qarz 1000, `/debtors` dan yo'qoladi | §10.1 (b) |
| P-1 | P2 | tasdiqlandi, kuchaytirildi | 3k/33k da hisobotlar 1,5–1,9 s, 0,5–0,65 MB; parallel → RSS 944 MB, `/health` 503, boshqa salon sekinlashadi | §10.5 |
| S-2 | P2 | tasdiqlandi (jonli) | Xodim "Mashina olingan narxi" (va registr varianti) qo'sha oladi → 201 | §10.3 |
| T-1 | P3 | yangi | Throttle kaliti foydalanuvchi × handler — umumiy limit zaif; xodim alohida chelak | §10.4 |
| R-1 | P3 | yangi | `*.g.dart` formatlash nomuvofiq (mazmun bir xil); `car_photo_dto*` kuzatilmagan | §10.6 |
| S-12 | P3 | tasdiqlandi | Xodim `is_legacy` sotuv yarata oladi | §10.3 |
| S-10 | P3 | tasdiqlandi (ma'lum) | `DELETE /devices/:token` tokensiz 200 | §10.2 |
| IDOR | — | **topilmadi** | 39 ta salonlararo so'rov — 404/bo'sh; 18 `@OwnerOnly` — 403; 67 yo'l tokensiz — 401 (istisnolar niyatli) | §10.2 |

**Tekshirilmagan (B qismda ham):** prod server/domen talab qiladiganlar (S-4, W-5, W-11, D-9), mijoz ilovalarining 429 ga real UI javobi (faqat so'rov ketma-ketligi skriptda takrorlandi), Linux'dagi xotira raqamlari.
