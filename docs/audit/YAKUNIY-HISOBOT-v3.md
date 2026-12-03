# AvtoHisob v3 — yakuniy hisobot

Sana: 2026-12-03. Asos: `AVTOHISOB-WORK-STATE.md` (§1 talablar, §5 muammolar, §6 fayllar, §7 jurnal).
Ish 8 sessiyada bajarildi. Oldingi audit (`docs/audit/YAKUNIY-HISOBOT.md`) qayta ko'rilmadi — faqat v3 talablari va o'zgargan joylar.
**Hech narsa commit/push qilinmagan.** Server/domen/deploy/APK — bu bosqichda qilinmadi (talab bo'yicha).

---

## A. Topilgan muammolar va holati

Jami 29 band (P-1…P-12, S-1…S-11, X-1…X-5, A-1): **25 TUZATILDI**, **4 QAROR** (P-5, P-9, S-8, X-5) (o'lchov/sabab bilan o'zgartirilmadi), **0 OCHIQ** kod muammosi. Ochiq qolgan ish (kod emas) — G bo'limida.

| ID | Muammo (qisqa) | Holat |
|---|---|---|
| P-1 | Hisobotlar/mijozlar barcha sotuv+to'lovni xotiraga yuklardi | TUZATILDI (2) — to'lovlar SQL `SUM … GROUP BY`, faqat kerakli ustunlar |
| P-2 | Kassa hisobotida 5 ta ketma-ket so'rov | TUZATILDI (2) — `Promise.all`, `aggregate` |
| P-3 | Indekslar yo'q (sales/cars/notifications sana bo'yicha) | TUZATILDI (2) — 5 composite indeks, 5 ortiqcha indeks olib tashlandi |
| P-4 | Sotuvlar ro'yxatida `car: true`, barcha to'lovlar | TUZATILDI (2) — `select` toraytirildi, javob bayt-ma-bayt bir xil |
| P-5 | Mashina ro'yxatida barcha rasm id'lari | QAROR — Prisma `_count` 5× sekinroq chiqdi, o'zgartirilmadi |
| P-6 | Veb foyda sahifasi har mashina xarajatini yuklardi | TUZATILDI (5 backend, 6 veb, 7 mobil) — serverda `cost_total`/`profit` |
| P-7 | JWT har so'rovda to'liq qatorlarni o'qirdi | TUZATILDI (3) — `select`; kesh qilinmadi (blok darhol ishlashi uchun) |
| P-8 | Pasport fayllari sinxron `fs` (event loop bloki) | TUZATILDI (3) — `fs/promises`, blok 100–285 → ≤16 ms |
| P-9 | Pagination'siz ro'yxatlar | QAROR — iste'molchi yo'q, gzip bilan 20–69 KB |
| P-10 | Admin ro'yxatida butun jadval `_count` | TUZATILDI (3) — 86 → 16 ms |
| P-11 | Sahifalashda teng sanalarda tartib aniq emas | TUZATILDI (3) — `id` tie-break, takror/yo'qolish 0 |
| P-12 | Qolgan hisobot vaqti (JS hisob, Prisma relation) | TUZATILDI (3) — xom SQL loader, tez sana yo'li; kesh — QAROR: yo'q |
| S-1 | Xodim limiti 50 va bloklanganlar ham sanalardi | TUZATILDI (5) — 10 ta FAOL |
| S-2 | Limit tekshiruvi tranzaksiyadan tashqarida (poyga) | TUZATILDI (5) — `FOR UPDATE` qulf ostida |
| S-3 | Blokdan chiqarishda limit tekshirilmasdi | TUZATILDI (5) |
| S-4 | Interceptor xodimdan tannarx/foydani yashirardi (yangi qarorga zid) | TUZATILDI (5) — faqat umumiy kalitlar yashiriladi |
| S-5 | Individual foyda backendda yo'q | TUZATILDI (5) — `purchase_price`, `expenses_total`, `cost_total`, `profit` |
| S-6 | "Mashinani olgan" maydoni yo'q | TUZATILDI (5) — `cars.created_by_*` (snapshot, FK yo'q) |
| S-7 | Kartada "sotgan" yo'q | TUZATILDI (5) — `sale.sold_by`, `status` (mavjud `Sale.createdBy*` dan) |
| S-8 | `GET /payments` xodimga ochiqmi | QAROR — ochiq (ish jarayoni), yig'indisiz |
| S-9 | Xodim qurilmasi egasining login-blok push'ini olardi | TUZATILDI (5) — `device_tokens.staff_id`, login-blok faqat egaga |
| S-10 | Veb: xodim ko'rinishi, karta, limit xabari | TUZATILDI (6) |
| S-11 | Mobil: xuddi S-10 | TUZATILDI (7) |
| X-1 | Salonlararo kirish (multi-tenancy) | TUZATILDI (4) — kod o'zgarishi kerak bo'lmadi, 28 hujum yo'li e2e bilan isbotlandi |
| X-2 | Fayl xavfsizligi (polyglot, rasm limiti poygasi) | TUZATILDI (4) — `nosniff` + CSP sandbox, `FOR UPDATE` |
| X-3 | Moliyaviy poygalar | TUZATILDI (4) — kod to'g'ri edi, 8 parallel ssenariy bilan isbotlandi |
| X-4 | Xodim mashina qo'shishi auditsiz | TUZATILDI (5) — `CAR_CREATE`/`CAR_UPDATE` audit, shaxsiy ma'lumotsiz |
| X-5 | Qurilma tokenini o'chirish salon bilan cheklanmagan | QAROR — FCM token maxfiy qiymat, xavf past |
| A-1 | Admin: obuna oyi va narxi qo'lda | TUZATILDI (5 backend, 6 veb) |

Tafsilotlar: `AVTOHISOB-WORK-STATE.md` §5.

## B. O'zgargan fayllar (repo bo'yicha)

Hammasi commit qilinmagan (ishchi papkada). To'liq ro'yxat — `AVTOHISOB-WORK-STATE.md` §6.

**`backend/`**
- Baza: `prisma/schema.prisma`; YANGI migratsiyalar `prisma/migrations/20261202140000_report_indexes/`, `20261202160000_staff_v3_subscription/` (faqat nullable ustunlar va indekslar).
- Umumiy: `src/common/services/sale-summary.loader.ts` (YANGI), `passport-storage.service.ts`, `src/common/helpers/tashkent-date.helper.ts`, `staff-access.helper.ts`, `src/common/interceptors/staff-response.interceptor.ts`, `src/common/strategies/jwt.strategy.ts`.
- Modullar: `reports/reports.service.ts`, `clients/clients.service.ts`, `sales/sales.service.ts`, `sales-format.ts`, `sales-passport.ts`, `cars/cars.service.ts`, `cars.controller.ts`, `cars-format.ts`, `cars-expenses.ts`, `car-photos.service.ts`, `payments/payments.service.ts`, `staff/staff.service.ts`, `devices/devices.service.ts` + controller, `notifications/notifications.service.ts` + controller, `admin/admin.service.ts`, `admin.controller.ts`, `admin-dates.ts`, `dto/admin.dto.ts`.
- Testlar: YANGI `test/security.e2e-spec.ts` (29), `src/modules/staff/staff-v3.spec.ts` (19), `sale-summary.loader.spec.ts`, `tashkent-date.perf.spec.ts`; moslangan: `staff-access.spec.ts`, `admin.spec.ts`, `dealership-access.spec.ts`, `passport-storage.service.spec.ts`, `car-photos.service.spec.ts`.

**`frontend/`**
- `src/api/types.ts`, `mappers.ts`, `http.ts`, `mock.ts`, `mockSeed.ts`; `src/lib/costs.ts`, `src/lib/carHistory.ts` (YANGI); `src/components/CarCosts.tsx`; `src/pages/CarDetailPage.tsx`, `CarFormPage.tsx`, `SellPage.tsx`, `ContractPage.tsx`, `ProfitPage.tsx`, `StaffPage.tsx`.
- Admin: `src/admin/types.ts`, `api.ts`, `lib.ts`, `mock.ts`, `store.tsx`, `pages/DealershipsPage.tsx`, `components/CreateDealershipModal.tsx`, `DealershipModal.tsx`, `DealershipList.tsx`, `SubscriptionFields.tsx` (YANGI).
- Testlar: YANGI `src/__tests__/carCardV3.test.ts` (8), `adminSubscription.test.ts` (9).

**Ildiz (Flutter, `main`)**
- `lib/features/cars/…` (`car.dart`, `car_dto.dart` + `car_dto.g.dart`, `car_form_cubit.dart`, `car_form_screen.dart`, `car_detail_screen.dart`, `car_detail_widgets.dart`), `lib/features/costs/…` (`costs.dart`, `car_costs_card.dart`, `sale_profit_hint.dart`), `lib/features/sales/…` (`sell_form_cards.dart`, `contract_screen.dart`, `contract_money.dart`), `lib/features/auth/…` (`user_access.dart`, `app_user.dart`), `lib/core/network/api_exceptions.dart`, `api_client.dart`, `lib/features/staff/…` (`staff_cubit.dart`, `staff_screen.dart`), `lib/core/demo/demo_adapter.dart`, `demo_staff.dart`, `demo_routes.dart`.
- Testlar: YANGI `test/domain/car_v3_test.dart` (8), `test/presentation/staff_v3_screens_test.dart` (5); moslangan: `test/core/api_client_test.dart`, `test/data/staff_and_public_link_test.dart`.
- Hujjatlar: `docs/API-v2-xodimlar-havola.md` (v3 bo'limlari), shu hisobot, `AVTOHISOB-WORK-STATE.md`.
- Logo/ikonka fayllariga v3 ishida tegilmadi (git status'dagi ikonka o'zgarishlari — oldingi logo ishidan).

## C. Yangi imkoniyatlar

1. **Xodimlar limiti — 10 ta faol.** Bloklanganlar sanalmaydi; blokdan chiqarishda ham tekshiriladi. 11-chisi `422 STAFF_LIMIT_REACHED`. Parallel so'rovlar limitni buzmaydi (salon qatori `FOR UPDATE` bilan qulflanadi). Veb/mobil: "Faol: N / 10", to'la bo'lsa banner va aniq xabar.
2. **Xodim huquqlari (yangi qaror).** Xodim ko'radi: mashinalar, qo'shish/sotish, mijozlar, to'lov qabul qilish, **individual xarajatlar, olingan narx, tannarx, individual foyda, kim olgan/sotgan**. Ko'rmaydi (backendda 403): kassa, oylik hisobot, umumiy foyda, overheads, sozlamalar, xodimlar, admin. Bekor qilish/void/mashina o'chirish/xarajat o'chirish — faqat egasi (avvalgidek).
3. **Mashina kartasi "Kim olgan va kim sotgan".** Olgan: ism, sana (tokendagi foydalanuvchidan, frontend yuborgan ismga ishonilmaydi; ism snapshot — xodim o'chirilsa/bloklansa tarix qoladi). Sotgan: ism, sana, narx, xaridor, naqd/nasiya, faol/yopilgan. Eski yozuvlarda "—".
4. **Individual foyda serverda.** `purchase_price`, `expenses_total`, `cost_total`, `profit = sotuv narxi − (olingan narx + xarajatlar)`; faqat sotilgan, faol/yopilgan sotuv va olingan narx kiritilganda, aks holda `null`. Misol: 10 000 + 300 + 100 + 50 = 10 450, sotuv 12 000 → **1 550** (unit, e2e, jonli server, veb va mobil mapper bilan tasdiqlandi).
5. **Admin obuna (A-1).** Yangi salon ochishda "Necha oy" (1–120) va "Narx ($)"; uzaytirish `POST /admin/dealerships/:id/subscription` (muddat hozirgi `paid_until` dan, o'tgan bo'lsa bugundan), har biri `AuditLog`da. "Aniq sana" usuli saqlangan.
6. **Audit:** xodim/egasi mashina qo'shish va tahrirlash `AuditLog`ga yoziladi (pasport/PINFL qiymatlarisiz).
7. **Bildirishnomalar:** login-blok ogohlantirishi faqat egaga (push ham, ro'yxat ham).

## D. Xavfsizlik

- **Multi-tenancy (X-1):** `dealershipId` faqat auth kontekstidan. E2E (haqiqiy server + PostgreSQL): B salonning 28 ta resurs yo'li A egasi tokeni bilan — hammasi 404 (xodim bilan 404/403); 16 ta ro'yxat/hisobotda B ma'lumoti sizmaydi; body/query'dagi `dealership_id` ta'sirsiz; hujumlardan keyin B ma'lumoti o'zgarmagan. Mutatsiya sinovi: `dealershipId` filtri olib tashlansa testlar qizaradi.
- **Auth:** soxta imzo va `alg:none` → 401; salon tokeni admin API'ga va aksincha → 401; refresh rotatsiya va logout'dan keyin eski token 401; bloklangan xodim tokeni darhol rad (JWT'da kesh yo'q — ataylab).
- **Fayllar (X-2):** magic-bytes tekshiruvi; HTML/SVG `image/jpeg` niqobida → 422; 8 MB+ rad; polyglot → `nosniff` + `CSP: default-src 'none'; sandbox` + `Cache-Control: private`; path traversal (`..%2F`, `%5C`, `%2e%2e`) → 404; pasport rasmlari tokensiz 401, boshqa salon 404.
- **Moliya poygalari (X-3):** bir xil Idempotency-Key bilan 10 parallel to'lov → 1 ta; qoldiqdan oshadigan parallel to'lovlar → aniq sig'adigani o'tadi; parallel void → 1×200, 4×409; bekor qilish + to'lov parallel → izchil holat; bitta mashinani 5× parallel sotish → 1 sotuv. Kvitansiya raqamlari noyob.
- **Xodim limiti poygasi (S-2/S-3):** 3 faol + 1 blok → 12 parallel qo'shish → aynan 7×201, 5×422, faol = 10. Qulfsiz mutatsiyada faol 11 ga chiqdi — test qizaradi.
- **Rollar:** ruxsat backendda (`RolesGuard`/`@Roles` + interceptor ikkinchi qatlam). Jonli tekshiruv (8-sessiya): xodim `/reports/cash`, `/reports/month`, `/overheads`, `/settings`, `/staff` → hammasi 403.
- **Loglar:** 8-sessiyada e2e paytidagi server logi (3 263 qator) tekshirildi — admin paroli, JWT, PIN qiymatlari YO'Q. Audit yozuvlarida sotuvchi pasport/PINFL qiymatlari yozilmaydi (unit test).
- QAROR qilinganlar: X-5 (qurilma tokeni), S-8 (`GET /payments` xodimga ochiq, yig'indisiz), defense-in-depth `updateMany {id, dealershipId}` qilinmadi (har yozuvdan oldin `findFirst {id, dealershipId}` va e2e qoplaydi).

## E. Performance (o'lchovlar)

Muhit: vaqtinchalik PostgreSQL (5444), salon **A** = 1 000 mashina / 850 sotuv / ~10 600 to'lov, salon **B** = 5 000 mashina / 4 250 sotuv / ~51 000 to'lov, + C (60) va e2e salonlari. Har endpoint: 1 qizdirish + 7 o'lchov, median, ms. Bir xil seed va skriptlar (`ses2-perf`/`ses3-perf`).

| Endpoint (B salon) | Boshlang'ich (v3 dan oldin) | 2-sessiyadan keyin | 3-sessiyadan keyin | **8-sessiya (yakuniy kod)** |
|---|---|---|---|---|
| `/reports/cash` | 1 677 | 290 | 143 | **126** |
| `/reports/month` | 1 624 | 295 | 206 | **130** |
| `/reports/month?mode=left` | 2 300 | 345 | 258 | **131** |
| `/reports/overdue` | 2 019 | 358 | 187 | **138** |
| `/clients` | 2 540 | 487 | 294 | **200** |
| `/debtors` | 1 629 | 414 | 198 | **124** |
| A: `/reports/cash` | 205 | 113 | 59 | **53** |
| A: `/clients` | 356 | 128 | 90 | **47** |

- **10 parallel og'ir so'rov** (5 cash + 5 clients, B): 14,0 s → 4,5 s → 2,5 s → **1,8 s**, hammasi 200.
- **Xotira (RSS)** 32 ketma-ket so'rovdan keyin: 647 MB → 342 → 289 → **307 MB**; parallel cho'qqi 689 → **311 MB**.
- Ro'yxatlar (B): sotuvlar 1-sahifa 18 ms, 100 talik 39 ms; mashinalar 1-sahifa 18 ms, 100 talik 28 ms; qidiruv 26–30 ms; bildirishnomalar 26 ms.
- EXPLAIN (2-sessiya): ro'yxat so'rovlari Seq Scan+Sort → Index Scan (2,9→0,08 ms, 10,5→0,09 ms). Pasport 8 MB yozishda event loop bloki 100–285 → ≤16 ms. Admin ro'yxati (103 salon) 86 → 16 ms.
- **v3 narxi:** mashina javobiga yangi maydonlar qo'shildi — `/cars` 100 talik sahifa 53,6 → 65,3 KB (+22%, gzip'gacha); vaqt o'zgarmadi (`expenseTotals` bitta `groupBy`, qo'shimcha so'rov yo'q).
- Eslatma: 3→8-sessiya orasidagi qo'shimcha tezlanish asosan o'lchov shovqini/mashina holati — 4–7-sessiyalarda hisobot kodiga performance o'zgarishi kiritilmagan. Muhimi: **regressiya yo'q**.

## F. Testlar (haqiqiy, 2026-12-03, 8-sessiyada qayta yurgizildi)

| To'plam | Boshlang'ich (2026-12-02) | **Yakuniy** | Holat |
|---|---|---|---|
| Backend unit (`npx vitest run`) | 198 | **233/233** | ✅ |
| Backend e2e (`security.e2e-spec.ts`, haqiqiy server + PG) | — | **29/29** (2 marta ketma-ket) | ✅ |
| Backend `tsc --noEmit`, `oxlint src/ test/` | — | toza | ✅ |
| Veb `vitest` | 21 | **38/38** | ✅ |
| Veb `tsc --noEmit`, `npm run build` | — | toza | ✅ |
| Mobil `flutter test --concurrency=1` | 274 | **289/289** | ✅ |
| Mobil `flutter analyze` | — | No issues | ✅ |

**8-sessiya regressiya sinovlari (yangi, haqiqiy server ustida):**
1. **Moliyaviy natijalar o'zgarmagani.** Yakuniy kod javoblari 3-sessiya kodi javoblari bilan bir xil ma'lumot va bir xil sana (server soati −1 kunga siljitilgan, `shiftdate.cjs`) da solishtirildi: kassa, bugungi to'lovlar, oylik (2 rejim), muddati o'tganlar, mijozlar, qarzdorlar, sotuvlar ro'yxati (20/100), qidiruv, bitta sotuv — **A va B salonlarda 22/22 AYNAN teng** (masalan B: 3 750 mijoz, 1 452 qarzdor, 1 208 oylik qator). Ya'ni foyda/qarz/nasiya/kechikish/bekor qilinganlar mantiqi 4–7-sessiyalarda o'zgarmagan.
2. **Mashina javoblari.** 8 ta mashina ro'yxati javobida farq faqat yangi v3 maydonlar (`purchase_price`, `expenses_total`, `cost_total`, `profit`, `created_by`, `sale.status`, `sale.sold_by`) va seed'dagi `updated_at` — mavjud kalitlar va qiymatlar o'zgarmagan (API kontrakti buzilmagan). 200 mashinada formula tekshirildi: `cost_total = total_expenses = purchase_price + expenses_total`, `profit` qoidasi — **0 xato**.
3. **Jonli oqim (haqiqiy server, yangi migratsiya bilan):** egasi → xodim qo'shadi → xodim mashina qo'shadi + 10 000/300/100/50 xarajat → naqd 12 000 ga sotadi: `cost_total 10 450`, `profit 1 550`, `created_by` va `sold_by` = "Sardor sotuvchi" (egasi va xodim uchun bir xil); xodimga 5 ta umumiy bo'lim 403; 10-xodimgacha 201, 11-chisi **422 STAFF_LIMIT_REACHED** "10 tadan ortiq…".
4. **Backend ↔ veb ↔ mobil moslik:** yuqoridagi haqiqiy server JSON javoblari veb `mapCar`/`carCost`/`carHistory`/`httpRequest` (21/21 OK) va Flutter `CarDto.fromJson → toEntity`/`carCostOf`/`needsExpenses` (4/4 OK) orqali o'tkazildi — tannarx, foyda, olgan/sotgan, limit xabari to'g'ri.
5. Bildirishnomalar javobidagi farq — seed vaqtida yaratilgan yozuvlar (`now()`, yangi salon id'lari), kod farqi emas.

Skriptlar va xom natijalar: side-session-notes `local_f7d0021e-…/ses8/` (`cmpv3.mjs`, `shiftdate.cjs`, `live.mjs`, `web-compat.ts`, `out/`).

## G. Qolgan ishlar va cheklovlar

1. **Lokal muhit — BAJARILDI (2026-12-03, foydalanuvchi ruxsati bilan).** Migratsiya `20261202160000_staff_v3_subscription` lokal 5433 bazaga qo'llandi (`migrate status`: faqat shu biri kutilayotgan edi; `migrate diff` bo'sh), `backend/dist` qayta yig'ildi (`build:tsc`), 4000 portdagi eski jarayon to'xtatilib `be.sh` bilan yangi kod ishga tushirildi (health 200). Zaxira nusxa olinmadi (`pg_dump` yo'q) — migratsiya faqat nullable ustun/indeks qo'shadi, ma'lumotga tegmaydi.
2. **Jonli sinov (lokal 5433 + 4000 + veb dev) — BAJARILDI.** Alohida "Sinov v3 jonli" salonida: xodim mashina qo'shdi, xarajatlar va naqd 12 000 sotuv → API: tannarx 10 450, foyda 1 550, olgan/sotgan — xodim; xodimga 5 umumiy bo'lim 403. Eski "Sinov Avto" salonining 15 mashinasi: `created_by` null ("—"), formula xatosiz, olingan narxsiz mashinada foyda `null`; hisobot/mijoz/sotuv/bildirishnoma 200. Brauzerda (veb dev, haqiqiy backend): xodim kartasida "Kim olgan va kim sotgan" va "Tannarx va foyda" ($1 550), xodim menyusida faqat Mashinalar/Mijozlar; egasida Hisobot/Foyda, "Xodimlar — Faol: 1 / 10", foyda sahifasi $1 550; konsolda xato yo'q. Admin API: kirish 200, ro'yxatda `subscription_*` maydonlari, noto'g'ri uzaytirish 400. Mobil ilova haqiqiy qurilmada sinalmadi (JSON moslik F-4 da isbotlangan).
3. **Commit qilinmagan.** Uchala repo'da o'zgarishlar ishchi papkada (git tarixiga tegilmagan). Commit/push — faqat foydalanuvchi aytganda.
4. **Kichik kuzatuvlar (xato emas):**
   - Eski (v3 dan oldingi) mashinalarda `created_by` yo'q → kartada "—". Sotuvlarda `sold_by` faqat foydalanuvchi id'si bo'lsa chiqadi (`formatCreatedBy` — avvalgi qoida); faqat ism yozilgan import/eski sotuvlarda ham "—".
   - Bildirishnoma "o'qilgan" holati salon uchun umumiy (S-9 qarori).
   - `/clients`, `/debtors`, `/reports/overdue`, `/reports/month` — pagination yo'q (P-9 qarori; mobil ularni ishlata boshlasa ixtiyoriy `page/limit` qo'shiladi).
5. **Bu bosqichda qilinmaganlar (talab bo'yicha):** VPS, domen, DNS, deploy, GitHub Actions deploy, APK/AAB, signing key.

## H. Production tayyorligi (server/domensiz)

| Mezon | Holat |
|---|---|
| Barcha testlar yashil (unit, e2e, veb, mobil, tsc, lint, analyze, build) | ✅ |
| Migratsiya xavfsiz (nullable/default, ma'lumot o'chmaydi, eski ma'lumotda tekshirilgan, `migrate diff` bo'sh) | ✅ |
| API kontrakti — faqat qo'shimcha maydonlar, eski klientlar ishlaydi (eski server/klient fallback'lari bor) | ✅ |
| Moliyaviy hisoblar v3 dan oldingi kod bilan aynan teng | ✅ |
| Multi-tenancy, auth, fayllar, moliya poygalari — e2e bilan isbotlangan | ✅ |
| 5 000 mashina / 50 000 to'lovda og'ir hisobotlar ≤ 200 ms, 10 parallel 1,8 s, RSS ~310 MB | ✅ |
| Lokal muhitda yangi kod + migratsiya ishga tushirilgan, jonli sinov | ✅ (G-1, G-2) |
| Commit/push, deploy, mobil reliz | ⏳ foydalanuvchi qarori / keyingi bosqich |

Xulosa: kod tomondan production'ga tayyor. Deploy oldidan: (1) migratsiyani bazaga qo'llash (`prisma migrate deploy`) **backend yangilanishidan OLDIN**, (2) backend → veb → mobil tartibida yangilash (veb/mobil eski serverni ham to'g'ri ko'rsatadi), (3) admin uchun `ADMIN_LOGIN`/`ADMIN_PASSWORD_HASH` (+ ixtiyoriy `ADMIN_ALLOWED_IPS`) sozlanganini tekshirish.

## I. Sessiyalar holati

| # | Sessiya | Holat | Natija |
|---|---|---|---|
| 1 | Audit (yangi talablar) | ✅ | 24 band (§5) |
| 2 | Baza/Prisma performance | ✅ | P-1…P-4 tuzatildi, P-5 qaror; hisobotlar 5–6× tez; 201/201 |
| 3 | Backend performance | ✅ | P-7, P-8, P-10…P-12 tuzatildi, P-9 qaror; 209/209 |
| 4 | Security + multi-tenancy | ✅ | X-1…X-3 (e2e 25), X-5 qaror |
| 5 | Xodimlar + biznes mantiq + A-1 backend | ✅ | S-1…S-9, X-4, P-6, A-1; migratsiya; 233/233 + e2e 29/29 |
| 6 | Veb | ✅ | S-10, P-6 veb, A-1 UI; 38/38 |
| 7 | Flutter | ✅ | S-11, P-6 mobil; 289/289, analyze toza |
| 8 | To'liq testlar, regressiya, performance, hisobot | ✅ | Ushbu hisobot; yangi sessiya ochilmadi |
