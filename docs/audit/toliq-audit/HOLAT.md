# To'liq audit — holat kuzatuvi

Asosiy hisobot: [`../TOLIQ-AUDIT-2026-12-03.md`](../TOLIQ-AUDIT-2026-12-03.md). Har faza tugagach shu faylni yangilaydi va keyingi fazani yangi sessiyada (`start_session`, `user_asked`, `fresh`, `use_worktree: false`) ochadi.

## Qoidalar (har faza uchun)
- FAQAT audit: loyiha fayllari o'zgartirilmaydi; faqat `docs/audit/TOLIQ-AUDIT-2026-12-03.md` va `docs/audit/toliq-audit/*` yoziladi. Commit qilinmaydi.
- Lokal backend `:4000`, baza `:5433`, veb `:5190` — to'xtatilmaydi, asosiy bazaga yozilmaydi; jonli tekshiruv faqat GET so'rovlar.
- Parallel ishlayotgan sessiyalar: `be-e2e` (`backend/test/`, baza 5444, backend 4555), `mobil-jonli-apk` (`lib/`). Ular tegadigan fayllar o'zgarishi mumkin — hisobotda qayd etilsin.
- Sir fayllar qiymati hisobotga yozilmaydi: `backend/.env`, `release/lokal-sinov.txt`, `release/lokal-admin.txt`, `android/key.properties`, `*.jks`, `google-services.json`.
- Eski AvtoDiler manzillariga (avto-diler.uz, 45.151.122.12) ulanilmaydi.
- Foydalanuvchi qarorlari xato emas: faqat dollar; xodim cheklanmagan, egasi o'chira oladi; mashina rasmi qo'shish yo'q; mobilda "Avvalgi mashina qo'shish" yo'q; har salonga bitta egasi, `/admin` da yaratiladi.
- Taqqoslash uchun (lekin kodni qayta tekshirish shart): `docs/audit/YAKUNIY-HISOBOT-v3.md`, `docs/audit/HOLAT-HISOBOTI-2026-12-03.md`. `AVTOHISOB-WORK-STATE.md` tahrirlanmaydi.
- Topilma formati: ID | Severity | Tavsif | Fayl:qator | Dalil | Ta'sir | Tavsiya | Prioritet. ID prefikslari asosiy faylda.
- Belgilar: [F] fakt, [T] taxmin, [?] tekshirilmagan.

## Yakuniy natija talabi (foydalanuvchi, 2026-12-03)
- 6-faza barcha faza fayllarini (01…06) BITTA o'zi yetarli to'liq hisobotga birlashtiradi: `docs/audit/TOLIQ-AUDIT-YAKUNIY-2026-12-03.md` — asosiy hisobotdagi 20 bo'lim tartibi, barcha topilmalar yagona reyestrda, ballar; havolalar o'rniga to'liq matn.
- Tugagach 6-faza `SendMessage` bilan `local_2cd17384-4304-4575-bfe6-46e2f2ed37a3` sessiyasiga bir qatorli xabar yuboradi: fayl yo'li, umumiy ball, Critical/High soni.
- 5-faza bu talabni 6-faza brief'iga to'liq yozadi.

## Fazalar

| # | Faza | Hisobot bo'limlari | Fayl | Holat |
|---|---|---|---|---|
| 1 | Inventar va arxitektura | 2, 3, 4, 5 | [`01-inventar-arxitektura.md`](01-inventar-arxitektura.md) | ✅ Tugadi |
| 2 | Backend, baza, API, biznes mantiq (+ backend funksiyalari) | 7, 8, 9, 6 (backend qismi) | [`02-backend-baza-api-biznes.md`](02-backend-baza-api-biznes.md) | ✅ Tugadi |
| 3 | Veb frontend (+ admin panel, mijoz sahifasi; veb funksiyalari, UI→API oqimlari) | 11, 6 (veb qismi) | [`03-veb.md`](03-veb.md) | ✅ Tugadi |
| 4 | Flutter (+ mobil funksiyalari, UI→API oqimlari) | 10, 6 (mobil qismi) | [`04-flutter.md`](04-flutter.md) | ✅ Tugadi |
| 5 | Xavfsizlik, performance, testlar (yurgizish), DevOps, kod sifati | 12, 13, 14, 15, 16 | [`05-xavfsizlik-perf-test-devops-sifat.md`](05-xavfsizlik-perf-test-devops-sifat.md) | ✅ Tugadi |
| 6 | Feature inventari yakuni, buglar, ballar, xavflar, roadmap, Executive Summary | 1, 6, 17, 18, 19, 20 | `06-yakuniy.md` + asosiy fayl + **`../TOLIQ-AUDIT-YAKUNIY-2026-12-03.md`** (bitta to'liq fayl) | ⏳ Keyingi |

## Ko'rib chiqilgan papkalar

| Papka | 1-faza | 2 | 3 | 4 | 5 |
|---|---|---|---|---|---|
| `backend/src/main.ts`, `app.module.ts`, `config/` | ✅ tuzilma | | | | |
| `backend/src/common/` (guardlar, staff-access, modul) | ✅ tuzilma/auth modeli | ✅ chuqur (sale-summary, guardlar, interceptorlar, filtr, helperlar) | | | `request-logger`, `passport-storage` |
| `backend/src/modules/*` | ✅ fayl ro'yxati, bog'liqlik grafigi | ✅ chuqur (sales, payments, cars, reports, clients, overheads, settings, staff, public-links, notifications, devices, admin, auth) | | | `staff-auth.ts`, `firebase.service.ts`, `admin.dto.ts` |
| `backend/prisma/schema.prisma` | ✅ to'liq o'qildi | ✅ indeks/cheklov/cascade | | | |
| `backend/prisma/migrations/` | ✅ ro'yxat | ✅ trigger, indeks, ma'lumot migratsiyalari | | | |
| `backend/test/`, `scripts/`, `.github/`, `DEPLOY.md` | ✅ ro'yxat, CI branchlari | | | | chuqur |
| `frontend/src/main.tsx`, `App.tsx`, `api/index.ts`, `store/app.tsx`, `api/http.ts` (qisman), `api/remote.ts` (endpoint ro'yxati) | ✅ | | ✅ chuqur (`http`, `remote`, `mappers`, store) | | |
| `frontend/src/{pages,components,lib,admin,public}` | ✅ fayl ro'yxati | `lib/{installment,costs,kassa,dates}.ts`, `api/mappers.ts`, `ProfitPage`, `CarFormPage` (formula solishtirish uchun) | ✅ oqim sahifalari, `lib/{kassa,costs,legacy,sellValidation,offline,savePdf,saveWord}`, admin `api`, `public/*`; yuzaki: `ClientsPage`, `ReportAllPage`, `NotificationsPage`, UI komponentlari (ro'yxat 03-veb.md oxirida) | | |
| `frontend/vite.config.ts`, `vercel.json`, `deploy/`, `.github/` | ✅ | | `vite.config`, `vercel.json`, nginx sarlavhalari (grep), `public/sw.js`, `dist/` o'lchamlari | | chuqur |
| `lib/main.dart`, `core/di/injection.dart`, `app/app_providers.dart`, `core/network/*`, `core/services/*`, `core/utils/dates.dart`, `app/app.dart` | ✅ | | | ✅ chuqur | |
| `lib/features/*` | ✅ fayl ro'yxati, qatlam tozaligi (grep) | `sales/domain/logic/installment.dart`, `entities/sale.dart`, `costs/domain/{logic,usecases}`, `reports/domain/logic`, `sell_cubit.dart` (formula) | | ✅ auth, sales, costs, reports, cars (forma/tannarx), staff, settings, push/eslatma — chuqur; clients, notifications UI, demo, widgets — yuzaki (ro'yxat 04-flutter.md oxirida) | |
| `test/` (Flutter) | ✅ ro'yxat | | | ✅ ro'yxat (56 fayl, ≈298 test) | yurgizish |
| `android/app/build.gradle.kts`, `AndroidManifest.xml`, `ios/Runner/Info.plist` | ✅ demo himoyasi | | | ✅ himoyalar, `allowBackup`, ATS | chuqur |
| `release/` | ✅ ro'yxat, `mobil-build.ps1` himoyalari | | | | chuqur |
| `docs/` | ✅ ro'yxat (eski prompt fayllar) | | | | |

## Qolgan (hali o'qilmagan)
- Backend: 5-fazada o'qildi (`staff-auth.ts`, `firebase.service.ts`, `passport-storage.service.ts`, `app-config.service.ts`, `request-logger.middleware.ts`, `admin/dto`, `scripts/` yuzaki: `admin-hash`, `dealers-cli`). Qolgan: `scripts/backup/{db-backup.sh,restore*.{sh,mjs},export-report.mjs}` ichki tafsiloti.
- Veb (yuzaki qoldi): `ClientsPage`, `ReportAllPage`, `NotificationsPage`, `SoldPage`, `components/{ui,formFields,Skeleton,ReportDoc,SellSections,PassportCard}`, `lib/{plate,format,texts,buildReport}`; UI brauzerda jonli sinalmagan (veb `:5190` ishlamagan).
- Flutter (yuzaki qoldi): `features/clients/*`, `notifications/presentation/*`, `reminders/data/*` (eslatma matni), `settings/presentation/screens/*`, `core/demo/*`, `core/widgets/*`; ilova qurilmada ishga tushirilmagan; testlar yurgizilmagan (5-faza).
- DevOps: 5-fazada o'qildi (`release/server/*`, `DEPLOY.md`, ikkala CI, `ecosystem.config.cjs`). Serverga haqiqiy o'rnatish sinalmagan (server yo'q).

## Faza jurnali
- **1-faza (2026-12-03):** tugadi. Topilmalar: INV-01 (Critical), ARX-01, ARX-02 (High), ARX-03, ARX-04 (Medium), ARX-05…ARX-09, INV-02…INV-04 (Low/Info).
- **2-faza (2026-12-03):** tugadi → [`02-backend-baza-api-biznes.md`](02-backend-baza-api-biznes.md). Topilmalar: BL-01 (High); BL-02…BL-06, DB-02, API-01, API-02 (Medium); qolganlari Low/Info (BL-07…BL-15, DB-01, DB-03…DB-09, API-03…API-12). ARX-01 qisman tasdiqlandi (shartnoma formulasi ekvivalent, agregatlar farqli, foyda backendda yo'q); ARX-04 tasdiqlandi (BL-06). Jonli GET: 500 xatolar (`/cars?status=foo`, `/sales?status=foo`, `/cars?q=40000`), xodim 403 matritsasi, `street_money` = Σ remaining = `/clients` (28 150). Faqat GET + 2 login POST; bazaga boshqa yozuv yo'q. Asosiy faylga 6/7/8/9/17/19 havolalari qo'shildi. 3-faza sessiyasi ochildi.
- **3-faza (2026-12-03):** tugadi → [`03-veb.md`](03-veb.md). Topilmalar: WEB-01…WEB-05 (Medium), WEB-06…WEB-13 (Low), WEB-14…WEB-16 (Info); Critical/High yo'q. Javoblar: veb kassa to'liq o'z hisobi (`/reports/cash` so'raladi, ishlatilmaydi — BL-02/03 vebda tasdiqlandi); `promiseDate` o'lik; avvalgi sotuv faqat `POST /sales/legacy`, xodim UI'da `is_legacy` yo'li yo'q; `summary` e'tiborsiz; admin va `/q/` kontrakti mos; mock prod bundle'ga tushmaydi. Veb `:5190` ishlamagan — UI jonli sinalmadi; backend'ga faqat GET + 1 egasi login POST. Asosiy faylga 6/11/17/19 havolalari qo'shildi. 4-faza sessiyasi ochildi.
- **4-faza (2026-12-03):** tugadi → [`04-flutter.md`](04-flutter.md). Topilmalar: MOB-01…MOB-03 (Medium), MOB-04…MOB-10, MOB-14 (Low), MOB-11…MOB-13, MOB-15 (Info); Critical/High yo'q. Javoblar: mobilda "shu oy qolgan" ko'rsatkichi yo'q (BL-02/03 taalluqli emas), lekin "Ko'chadagi pul" legacy'siz/"Kechikkan" legacy bilan (MOB-01); `summary`, `/reports/*`, `/clients` chaqirilmaydi; BL-09 tasdiqlandi; `SellCubit.currency` o'lik; bekor qilingan sotuv ko'rinmaydi, void vaqtincha (MOB-02); offline kesh shifrlanmagan (MOB-04); BL-04 ga mobil yo'li yo'q; `car_photos_section` qo'shmaydi (fonda eski rasmlarni ko'chiradi — MOB-12). Jonli: audit boshida 1 egasi login POST + GET (legacy 0 → farq 0); oxirida backend/baza ishlamay qolgan. Sessiya bir marta uzilib, davom ettirildi; parallel mobil sessiya `car_detail_screen`/`car_photos_section` ni o'zgartirgan. Asosiy faylga 6/10/17/19 havolalari qo'shildi. 5-faza sessiyasi taklif kartasi sifatida yaratildi (avtomatik ishga tushirish bu turda rad etildi — foydalanuvchi kartani bosib boshlaydi).

- **5-faza (2026-12-03):** tugadi → [`05-xavfsizlik-perf-test-devops-sifat.md`](05-xavfsizlik-perf-test-devops-sifat.md). Topilmalar (34): High — SEC-01 (yagona omil 4 xonali PIN), OPS-01 (uchta zid deploy yo'li); Medium — SEC-03, SEC-06, PERF-01…PERF-03, QA-01…QA-03, QA-05, OPS-02…OPS-05, CQ-01; Low 13; Info 5; Critical yo'q. Testlar haqiqatan yurgizildi: backend tsc ✅, oxlint 0, vitest 249/250 (perf testi yuklamada timeout); veb tsc ✅, vitest 58/58, build ✅; flutter analyze 0; flutter test — ⟨FL_SHORT⟩. Veb build scratchpad'ga (`dist/` tegilmadi); coverage hisoboti scratchpad'ga. Backend/baza to'xtagan — jonli so'rov yo'q. Asosiy faylga 12–16/17/19 qo'shildi. 6-faza sessiyasi ochildi.

## Keyingi fazalarga savollar (2-fazadan)
- **3 (veb):** Kassa/Income sahifalari server qiymatini yoki o'z hisobini ko'rsatadimi (BL-02, BL-03); `mapSale` da `promiseDate/promiseNote` (backendda yo'q); avvalgi sotuv qaysi yo'l bilan (`API_V2`, `remote.ts:243` va `:318`) va xodim UI'da `is_legacy` ga yo'l bormi (BL-04); `summary` nega ishlatilmaydi; tannarx saqlashda ikkinchi so'rov xatosi (`CarFormPage.tsx:136`, BL-06); admin panel UI ↔ `/admin/*`; `/q/<token>` sahifasi javob maydonlari bilan mosmi.
- **4 (Flutter):** `SellCubit.currency` manbai (default `'UZS'`, BL-11); kassa "shu oy qolgan" hisobi; `car_photos_section.dart` rasm qo'shadimi (foydalanuvchi qarori — yo'q, API-12); qurilma vaqt zonasi ta'siri (BL-08); `SetPurchasePrice` xodimda 403 bilan qanday tugaydi (BL-06).
- **5 (xavfsizlik/perf/test/DevOps):** `scripts/dealers.mjs` da salon o'chirish (DB-02); cron ko'p instansiya va ustma-ust ishga tushish (DB-08); lockout xaritalari xotirada; `prisma db push` triggerni yo'qotadimi; e2e testlar API-01/02, BL-04, BL-05 ni qamraydimi; `passport-storage` yo'l xavfsizligi; ochiq havola tokeni loglarda (API-06).

## Keyingi fazalarga savollar (3-fazadan)
- **4 (Flutter):** bekor qilingan to'lov/sotuv mobilda ko'rinadimi (WEB-02); mobil kassa kechikkanni "shu oy qolgan"ga qo'shadimi va CLOSED'ni oladimi (BL-02/03); mobil `summary` yoki `/reports/cash` dan foydalanadimi; tannarx saqlash ketma-ketligi va xarajatlar yuklanmaganda dublikat (WEB-03 analogi); mobil offline keshda PII shifrlanganmi (WEB-12); xodim uchun `is_legacy` yo'li bormi (BL-04).
- **5:** veb testlari/build (`npx tsc --noEmit`, `npx vitest run`, `npm run build`) va bundle qayta o'lchash; hosting xavfsizlik sarlavhalari/CSP (WEB-04), nginx `/sw.js` keshi; egasi paroli ham 4 xonali PIN — lockout yetarlimi; UI'ni brauzerda responsive va internetsiz rejimda sinash (WEB-07); lokal diskda 98,4% band.

## Keyingi fazalarga savollar (4-fazadan)
- **5:** `flutter analyze`, `flutter test --concurrency=1` (56 fayl, ≈298 test); MOB-04 (`allowBackup`, offline kesh PII, root qurilma); FCM yoqilganda push ma'lumotida PII; ARX-02 mobil tomoni (500+ sotuvda to'liq yuklash va har yuklashda barcha `summarizeSale`); release'da R8/minify, APK hajmi; `android/key.properties`, `*.jks` git'dan tashqarimi (qiymatlarsiz); Flutter repo uchun CI yo'q (INV-03); `env/prod.json` bo'sh — reliz tartibi (MOB-09).
- **6:** MOB-01…MOB-03 ni BL-01/WEB-01/WEB-02 bilan "yagona hisob manbai va bekor qilinganlar ko'rinishi" bandiga birlashtirish.

## 6-faza uchun (5-fazadan)
- Yagona reyestrda birlashtirish: SEC-03 ↔ WEB-04; SEC-06 ↔ WEB-12/MOB-04; PERF-02 ↔ DB-08; PERF-03/CQ-01/QA-05 ↔ ARX-01/ARX-02/BL-01; QA-02 ↔ INV-03; OPS-02 ↔ INV-01; CQ-02 ↔ INV-02; CQ-03 ↔ ARX-04/BL-06; CQ-04 ↔ BL-11/WEB-14/MOB-11/MOB-12; CQ-05 ↔ API-08/WEB-11/MOB-07; QA-03 ↔ API-01/02, BL-04, BL-05.
- Ballar uchun dalil: 05-fayldagi 14.1 jadvali (haqiqiy test natijalari) va 13.3 (kengayish bosqichlari).

