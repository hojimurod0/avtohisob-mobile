# AvtoHisob — ish rejasi v2 (2026-12-01)

Bu fayl sessiyalar uchun YAGONA topshiriq manbai. Har bir sessiya shu faylni o'qiydi, o'z bosqichini bajaradi, pastdagi "Holat" bo'limini yangilaydi va keyingi bosqichni YANGI sessiyaga topshiradi.

## Umumiy qoidalar (hamma bosqich uchun)
- Til: foydalanuvchi bilan o'zbek (lotin), qisqa.
- COMMIT QILINMAYDI (foydalanuvchi aytguncha).
- Faqat o'z bosqichining papkasida ishlang: 1 — `backend/`, 2 — `frontend/`, 3 — ildiz Flutter (`lib/`, `test/`). Logo/ikonka fayllariga tegilmaydi.
- Token tejash: katta fayl/logni to'liq o'qimang (`grep`, `sed -n`, `tail`); keraksiz qayta tekshiruv qilmang; skrinshot faqat oxirida 1–2 ta.
- Kompyuter xotirasi kam: bir vaqtda faqat bitta og'ir buyruq (flutter test, build). Mobil test: `flutter test --concurrency=1`.
- Kontekst yarmiga yetsa yoki bosqich tugasa: Holat bo'limini yangilang va SHU TURNNING ICHIDA (turnni tugatmasdan) keyingi ishni yangi sessiyaga `start_session` (initiation "user_asked", context "fresh", use_worktree false) bilan topshiring; prompt: "`docs/ISH-REJA-v2.md` ni o'qing va <bosqich> ni bajaring" + qisqa holat. So'ng to'xtang.
- Yakuniy keng test OXIRIDA foydalanuvchi bilan qilinadi. Har bosqichda faqat: tip tekshiruvi, lint, unit testlar, build. Soatlik/avtomatik tekshiruv YOQILMAYDI.
- Clean Architecture: backend controller → service → helper; veb `pages` → `components` / `lib` (sof qoidalar) / `api`; mobil domain (entity, repository interfeysi, usecase) → data → presentation, DI orqali.

## Mahsulot qarorlari (o'zgartirilmaydi)
- Valyuta: FAQAT DOLLAR. So'm qo'shilmaydi.
- Admin panel (`/admin`) faqat egasida (super-admin); u har salonga EGASI akkauntini ochadi (telefon + PIN).
- Menyuda "Sotish" tabi yo'q (sotish mashina kartasidan).
- Trade-in, komissiya, bron, e'lon yuborish — QILINMAYDI.
- Server/domen — eng oxirida.

## Yangi funksiyalar

### F1. Xodimlar va rollar
- Salon EGASI Profil → "Xodimlar" bo'limida xodim qo'shadi: ism, telefon (login), 4 xonali PIN, lavozim yozuvi (masalan "Menejer", "Sotuvchi" — faqat matn). Bloklash/faollashtirish, PIN tiklash, ismni tahrirlash. Egasi bitta, xodim ko'p.
- Login hamma uchun bir xil: telefon + PIN. Telefon BUTUN tizimda yagona (egalar va xodimlar orasida ham). Token ichida: userId, dealershipId, role (`owner` | `staff`).
- XODIM QILA OLADI: mashinalar (ko'rish, qo'shish, tahrirlash, rasm, xarajat qo'shish), sotish, to'lov qabul qilish, mijozlar va qarzdorlar, bildirishnomalar, eslatma va qarz havolasini yuborish.
- XODIM QILA OLMAYDI va KO'RMAYDI: Hisobot (kassa/nasiya/naqd), Foyda va xarajat, umumiy xarajatlar, Ma'lumotlarni saqlash, Avvalgi mashinalar kiritish, mashinaning olingan narxi / tannarxi / foydasi (mashina sahifasi, ro'yxat, sotish formasidagi "shu narxda foyda"), sotuvni bekor qilish, to'lovni bekor qilish, mashinani o'chirish, Sozlamalar (salon nomi) va Xodimlar bo'limi.
- Backend bu cheklovlarni O'ZI qo'llaydi (guard + javobdan maydonlarni olib tashlash): xodim tokeni bilan taqiqlangan yo'l → 403 `FORBIDDEN_FOR_STAFF`; ruxsat etilgan javoblarda `purchase_price`, `total_expenses` (olingan narx qismi), foyda maydonlari yo'q. "Mashina olingan narxi" xarajati xodimga ko'rinmaydi.
- Har bir to'lov va sotuvda kim kiritgani saqlanadi (`created_by_user_id`, ism) — egasi ko'radi.
- Salon bloklansa yoki obunasi tugasa — xodimlar ham kira olmaydi.
- Eski boshlangan ish: `backend/` repoda `wip/staff-jamoa` branchi (Staff modeli) — g'oya uchun ko'ring, ko'r-ko'rona olmang.

### F2. Qarzdorga eslatma (QO'LDA, tugma bilan)
- Mijoz/shartnoma sahifasida va qarzdorlar ro'yxatida "Eslatma yuborish" tugmasi: SMS, Telegram yoki nusxa olish. Avtomatik yuborish YO'Q.
- Matn (o'zbekcha): salon nomi, mijoz ismi, keyingi to'lov sanasi va summasi, kechikkan bo'lsa necha kun va qancha, umumiy qoldiq, F3 havolasi (bo'lsa). Summa `$1 500` formatida.
- Veb: `frontend/src/lib/texts.ts` dagi mavjud `smsHref`, `telegramShareHref`, `copyText` ishlatiladi. Mobil: mavjud `sms_templates.dart` va SMS xizmati.

### F3. Mijozga qarz havolasi (ochiq, login'siz)
- Backend: sotuvga tasodifiy, taxmin qilib bo'lmaydigan token (≥32 belgi). Egasi/xodim: `POST /api/v1/sales/:id/public-link` (yaratadi yoki qaytaradi), `DELETE /api/v1/sales/:id/public-link` (bekor qiladi). Ochiq: `GET /api/v1/public/sales/:token` (autentifikatsiyasiz, qattiq throttle) → `{ dealership_name, buyer_name (faqat ism), car: {model, year}, sale_date, price, down_payment, schedule: [{number, due_date, amount, paid, left, status}], paid_total, remaining, next_due: {date, amount} | null, overdue: {days, amount} | null, updated_at }`. PASPORT, telefon, xarajat, foyda — HECH QACHON. Bekor qilingan yoki noma'lum token → 404. Sotuv bekor qilinsa havola ishlamaydi.
- Veb: ochiq sahifa `/q/:token` (login'siz, alohida yengil chunk, diler ilovasini yuklamaydi): salon nomi, mashina, jadval, to'langan, qoldiq, keyingi to'lov. Telefon kengligiga mos.
- Veb va mobil: shartnoma sahifasida "Qarz havolasi" — yaratish, nusxa olish, SMS/Telegram'da yuborish, bekor qilish. Havola manzili: `<WEB_URL>/q/<token>` (veb: `window.location.origin`; mobil: `AppInfo.webUrl`, bo'sh bo'lsa tugma o'rniga "Sayt manzili sozlanmagan").

## Bosqichlar
1. **Backend** (`backend/`): F1 (migratsiya, auth, xodimlar API, ruxsatlar, javob filtrlash, `created_by`), F3 (token, 3 ta yo'l). Admin API'ga xodimlar soni qo'shilsa yaxshi. Unit testlar: xodim taqiqlangan yo'lda 403, javobda olingan narx yo'q, telefon yagonaligi, bloklangan salon xodimi kira olmasligi, ochiq havola maydonlari (pasport yo'q), bekor qilingan havola 404. Tekshiruv: `npx tsc --noEmit`, `npx oxlint src/ test/`, `npx vitest run`, `npm run build:tsc`. `DEPLOY.md` va `docs/` ga API qisqa yozuvi. → 2-bosqichni topshiring.
2. **Veb** (`frontend/`): F1 UI (Xodimlar bo'limi egasida; xodimda taqiqlangan menyu va bo'laklar yashirin; 403 `FORBIDDEN_FOR_STAFF` tushunarli xabar), F2 tugmasi, F3 (havola bloki + `/q/:token` sahifasi). Mock rejim (`src/api/mock.ts`) ham. Tekshiruv: `npx tsc --noEmit`, `npm run build`. → 3-bosqichni topshiring.
3. **Mobil** (ildiz): F1 (xodim tokenida yashirish, egasida Xodimlar ekrani), F2, F3 (havola bloki), demo rejim (`lib/core/demo/`) ham yangi yo'llarni qo'llasin. Tekshiruv: `flutter analyze`, `flutter test --concurrency=1`. → Tugagach foydalanuvchiga qisqa hisobot va "yakuniy test tayyor" deb ayting (yangi sessiya ochmang).

## Holat (har sessiya yangilaydi)
- 2026-12-02 (kech): **4-bosqich (Yakuniy test) BAJARILDI**, commit yo'q. Admin panel qismi (yangi salon `/admin` orqali, admin salonni bloklashi) jonli sinalMAGAN — admin parolini o'qishga ruxsat berilmadi; foydalanuvchi o'zi `/admin` ga kirib sinashi kerak (salonlar `/auth/register` bilan ochildi).
  - Baza (5433) ishlab turgan edi; `prisma migrate deploy` — yangi migratsiya yo'q (21 ta, hammasi qo'llangan); `build:tsc` OK; port 4000 backend YANGI kod bilan qayta ishga tushirildi (`be.sh`), `/health` ok.
  - Avtomatik: backend tsc toza, oxlint 0, vitest 198/198; frontend tsc toza, vitest 21/21, build OK; mobil `flutter analyze` toza, `flutter test --concurrency=1` 274/274; `flutter build web` (API localhost:4000, WEB_URL localhost:5190) OK.
  - API (skript `scratchpad/live.mjs`): egasi/xodim roli, telefon yagonaligi (409), xodimda tannarx/foyda/"olingan narxi" yo'q, 8 ta taqiqlangan yo'l → 403 `FORBIDDEN_FOR_STAFF`, `created_by` sotuv va to'lovda, `Idempotency-Key` takrori yangi to'lov yozmaydi, havola token 43 belgi, ochiq javobda pasport/telefon yo'q, B salon A sotuvini ko'rmaydi/to'lay olmaydi (404), `POST /sync/import` → 404, bloklangan xodim → 403 `STAFF_BLOCKED`.
  - S-1: 3 IP × 5 xato → 15-chisida 429 `TOO_MANY_ATTEMPTS`, `Retry-After: 900`, to'g'ri PIN ham blokda; egasida `login_locked` ("Shubhali kirish urinishlari", vebda qizil qalqon). Veb va mobil kirish: server matni, izoh, tugma yopiq "Kirish — N daqiqadan keyin", raqam o'zgarsa ochiladi.
  - Veb jonli: xodim menyusi faqat Mashinalar/Mijozlar; owner-only manzillar (`/foyda`, `/hisobot`, `/nasiya`, `/naqd`, `/saqlash`, `/legacy`, `/xodimlar`) → `/cars`; mashina sahifasi va sotish formasida tannarx/foyda yo'q; shartnomada bekor qilish tugmalari yo'q; to'lov `Idempotency-Key` sarlavhasi bilan; eslatma matni (salon, sana, `$1 000`, qoldiq, havola) to'g'ri; `/q/<token>` login'siz — jadval/qoldiq bor, telefon/pasport yo'q; bekor qilingach "Havola topilmadi". Egasi: "Kiritgan"/"kiritdi: Xodim Ali", foyda to'g'ri ($10 000 − $7 000 = $3 000), Xodimlar → bloklash ishlaydi.
  - TUZATILDI (veb): `pages/CarsPage.tsx` — "Avvalgi mashinalar" tugmasi xodimga ko'rinardi (bosilsa `/cars` ga qaytardi) → endi faqat egasida. tsc toza.
  - Mobil jonli (5173): xodim menyusi faqat Mashinalar/Mijozlar, mashinada tannarx yo'q, Profil'da Xodimlar/salon tahriri yo'q; M-1: to'lovdan keyin faqat `GET /sales/:id` + `/payments`, xarajatdan keyin faqat `GET /cars/:id` + `/expenses` (butun ro'yxat qayta yuklanmadi). Egasida Hisobot/Foyda menyusi, "Kiritgan: Xodim Ali", havola yaratish (`localhost:5190/q/...`), eslatma matni, Profil → Xodimlar.
  - Kichik kuzatuvlar (tuzatilmadi): mobil eslatma matnida davlat raqami yo'q (vebda bor); dev serverda (`5190`, vite config o'zgarishidan oldin ishga tushgan) `/q/` `main.tsx` orqali ochiladi — build'da alohida `q.html` bor.
  - Sinov ma'lumoti lokal bazada qoldi: "Sinov Salon A/B" (+998931890322 / +998932890322, PIN 1234), xodimlar +998933890322 (5678), +998934890322 (4321, blokda).
- 2026-12-02: **3.5c Mobil TAYYOR**, commit yo'q. `flutter analyze` toza, `flutter test --concurrency=1` 274/274 (yangi `test/presentation/scoped_refresh_test.dart`; `api_client_test` va `auth_bloc_test` ga 429/200 sahifa testlari). Jonli backend bilan sinalmagan — 4-bosqichda.
  - M-1: `DataChanges.notify(DataChange)` — nima o'zgargani (`cars`/`sales` id yoki `all`). To'lov, to'lovni bekor qilish, pasport, havola → faqat shu shartnoma (`SalesRepository.reloadSale`: `GET /sales/:id` + to'lovlari); sotuv → shartnoma + mashina; mashina/xarajat/rasm/sotuvchi pasporti → faqat shu mashina (`InventoryRepository.reloadCar`, 404 → ro'yxatdan chiqadi). Qisman o'qish o'xshamasa — to'liq yuklash. To'liq: sotuvni bekor qilish, 409 (boshqa joyda sotilgan), mashina holati serverda farq qilsa, pastga tortish, yarim tun, ilovaga qaytish — endi 5 daqiqada bir (oldin 1). Eslatma: qisman yangilash `OfflineCache` dagi ro'yxat nusxasini yangilamaydi (keyingi to'liq yuklashda yangilanadi).
  - 200 sahifa: `getAll` jim kesish o'rniga `TOO_MANY_RECORDS` xatosi (banner). 429: `Retry-After`/`error.retry_after` o'qiladi (`retryAfterOf`), umumiy throttle matni o'zbekcha (`rateLimitText`), GET qayta urinish `Retry-After` bo'yicha (≤20 s, undan uzoq — kutmaydi); `AppFailure.retryAfter/code`; 429 da repozitoriy eski ro'yxatni jim qaytarmaydi — `SalesBloc`/`InventoryBloc` banner ko'rsatadi va 5 s–2 daq dan keyin o'zi qayta yuklaydi.
  - S-1: kirish ekranida 429 — server matni, "Kirish" tugmasi blok tugaguncha yopiq va qolgan vaqt ("Kirish — 1 soatdan keyin"), raqam o'zgarsa ochiladi; `TOO_MANY_ATTEMPTS` da izoh (egasiga xabar ketdi, PIN kim tiklaydi). Bildirishnomalarda `login_locked` — qizil qalqon. Ishonchli qurilma (`refresh_token` login'da) QILINMADI: mobilda PIN faqat sessiya tugaganda/chiqqanda so'raladi — u paytda token yaroqsiz.
  - W-3 mobilda oldindan bor edi (`Idempotency-Key`, qayta urinishda o'sha kalit). Demo: `/sync` taqiq ro'yxatidan olib tashlandi.
- 2026-12-02: **3.5b Veb TAYYOR**, commit yo'q. `tsc` toza, `vitest` 21/21 (yangi `src/__tests__/http429.test.ts`), `npm run build` OK. Jonli backend bilan sinalmagan (port 4000 da eski kod) — 4-bosqichda.
  - W-1: `getAll` `limit=500` (`GET_ALL_PAGE_SIZE`), 200 sahifadan oshsa jim kesish o'rniga `TOO_MANY_RECORDS` xatosi. 429 da GET `Retry-After` bo'yicha (≤20 s) 2 martagacha qayta urinadi; `AppError.retryAfter`; umumiy throttle matni o'zbekcha ("So'rovlar juda ko'p. N soniyadan keyin..."). `store/app.tsx` reload: 429 — xato emas, `rateLimited`, ma'lumot hali yo'q bo'lsa offline nusxa, `retryAfter` (5 s–2 daq) dan keyin o'zi qayta yuklaydi; Layout banneri shuni aytadi.
  - W-3: `ReceivePayment` oynasi ochilganda `newIdempotencyKey()` → `PaymentDraft.idempotencyKey` → `POST /sales/:id/payments` sarlavhasi `Idempotency-Key` (mock ham takrorni qaytaradi). Sotuv (`createSale`) uchun backendda kalit yo'q — qilinmadi (P2, backend kerak).
  - S-1: kirish sahifasida 429 — server matni ("... 1 soatga bloklandi"), "Kirish" tugmasi `retry_after` tugaguncha yopiq va qolgan vaqt yozilgan (raqam o'zgarsa ochiladi), blokda izoh (egasiga xabar ketdi, PIN kim tiklaydi). Bildirishnomalarda `login_locked` — qizil qalqon belgisi. Ishonchli qurilma (`refresh_token` login'da) vebda QILINMADI: vebda sessiya faqat refresh rad etilganda tugaydi, token yaroqsiz bo'ladi — foydasi yo'q.
- 2026-12-02: **3.5a Backend TAYYOR**, commit yo'q. tsc toza, oxlint 0, vitest 198/198, build:tsc OK; S-1 SQL lokal Postgres'da (ROLLBACK bilan) sinaldi. S-1: `lock_count` (migratsiya `20261202120000_login_lock_escalation`, lokal bazaga qo'llandi), raqam bloki 15 daq → 1 soat → 24 soat (sutkada ~45 urinish), blokda egasiga `login_locked` bildirishnoma, login'da ixtiyoriy `refresh_token` → ishonchli qurilma blokdan ozod, 429 da `Retry-After` + `error.retry_after` (API: `docs/API-v2-xodimlar-havola.md`). B-1: `sync` moduli o'chirildi. L-3: `void` da `FOR UPDATE` + qoldiqdan holat. S-4: `HOST` (prod standart 127.0.0.1). I-1: DEPLOY.md §7 + deploy.yml (zaxira → migratsiya → `/health`).
  - (Eskirgan: 4-bosqichda backend yangi kod bilan qayta ishga tushirildi.)
- 2026-12-02: **3-bosqich (Mobil) TAYYOR**, commit yo'q. Tekshiruv: `flutter analyze` toza, `flutter test --concurrency=1` 264/264 (yangi `test/data/staff_and_public_link_test.dart` — 12 ta). Jonli server bilan sinalmagan (migratsiya hali qo'llanmagan).
  - F1: `AppUser.role` = `owner|staff` (eski `manager` ham xodim), `position`; rol telefonda saqlanadi, ilova ochilganda `/auth/me` dan yangilanadi. `lib/features/auth/presentation/user_access.dart` (`context.isOwner`). Xodimda: menyuda faqat Mashinalar va Mijozlar (Hisobot/Foyda sahifalari qurilmaydi), mashina sahifasida faqat "Xarajatlar" (olingan narx, hisob, foyda, o'chirish yo'q), mashina o'chirish yo'q, tahrirda olingan narx maydoni yo'q (yangi mashinada bor), sotishda "shu narxda foyda" yo'q, shartnomada sotuvni/to'lovni bekor qilish yo'q, Profil'da salon tahriri yo'q va `/settings` so'ralmaydi. `403 FORBIDDEN_FOR_STAFF` → "Bu amal faqat salon egasiga ruxsat etilgan"; `401/403 STAFF_BLOCKED` (va salon bloklangan/obuna tugagan) → interceptor sessiyani yopadi, sabab kirish sahifasida. Egasida Profil → "Xodimlar" (`lib/features/staff/`: domain/data/presentation, DI): qo'shish, tahrirlash, PIN tiklash, bloklash. Egasi shartnomada "Kiritgan: ism" va to'lovlarda "kiritdi: ism" ni ko'radi.
  - F2: `SmsTemplates.debtReminder` (veb `reminderSms` bilan bir xil) + `widgets/share_message_sheet.dart` (SMS / Telegram / Nusxa); shartnoma (tugma va menyu) va qarzdorlar ro'yxatida "Eslatma".
  - F3: `widgets/public_link_card.dart` shartnomada (faqat nasiya): yaratish, nusxa, yuborish, bekor qilish; `AppInfo.publicDebtUrl` (`WEB_URL` bo'sh — "Sayt manzili sozlanmagan"). `POST/DELETE /sales/:id/public-link` → `PublicDebtLink` use case.
  - Demo (`lib/core/demo/demo_staff.dart`): sinov xodimi `90 111 22 33` / PIN `1111`, xodimda 403 va tannarx olib tashlanadi, `/staff` CRUD, havola yo'llari, `created_by`. Eslatma: demo xotirada — ilova qayta ochilsa demo sessiya egasiga qaytadi.
  - Keyingi qadam: **yakuniy test** foydalanuvchi bilan (backend migratsiya → veb → mobil).
- 2026-12-01 (tun): **2-bosqich (Veb) TAYYOR**, commit yo'q. Tekshiruv: `tsc` toza, `vitest` 15/15, `npm run build` OK; mock rejimda qo'lda: egasi/xodim, havola yaratish, `/q/:token`.
  - F1: `UserRole = owner|staff` (eski "manager" ham xodim), `isOwner` bo'yicha: menyu (Hisobot, Foyda, Avvalgi, Saqlash yashirin), owner-only marshrutlar `/cars` ga qaytadi, xodimda kassa/sozlamalar so'ralmaydi (salon nomi `/auth/me` dan), mashina sahifasida faqat "Xarajatlar" (olingan narx/foyda yo'q), tahrirda olingan narx maydoni yo'q, sotishda "shu narxda foyda" yo'q, Profil'da salon sozlamalari yo'q. Egasida Profil → `/xodimlar` (`pages/StaffPage.tsx`, `components/StaffModals.tsx`): qo'shish, tahrirlash, PIN tiklash, bloklash. `403 FORBIDDEN_FOR_STAFF` → "Bu amal faqat salon egasiga ruxsat etilgan"; `STAFF_BLOCKED` (401/403) → sessiya yopiladi, sabab kirish sahifasida. Egasi shartnomada "Kiritgan" va to'lovlarda "kiritdi: ism" ni ko'radi.
  - F2: `lib/texts.ts` `reminderSms(sale, s, car, {dealership, link})` — salon, keyingi to'lov, kechikish, qoldiq, havola; "Eslatma yuborish" shartnoma va qarzdorlar ro'yxatida (ShareModal: SMS/Telegram/nusxa).
  - F3: shartnomada `components/PublicLinkCard.tsx` (yaratish, nusxa, yuborish, bekor qilish; faqat nasiya). Ochiq sahifa — alohida kirish nuqtasi `q.html` → `src/public/` (~150 KB, diler ilovasi yuklanmaydi); `vite.config.ts` (dev/preview `/q/*` → q.html, build input), `vercel.json` va `deploy/nginx*.conf` ga `/q/` qoidasi qo'shildi; server sozlanmasa ham `main.tsx` `/q/` ni lazy chunk bilan ochadi.
  - Mock: sinov xodimi telefon `90 111 22 33`, PIN `1111` (boshqa raqam — egasi); xodimda 403 va tannarx olib tashlanadi; havola `mockPublic.ts`.
- 2026-12-01 (kech): **1-bosqich (Backend) TAYYOR**, commit yo'q. API to'liq: `docs/API-v2-xodimlar-havola.md` (veb/mobil shu kelishuv bo'yicha). Qisqa:
  - Login javobi va `/auth/me` da `role: "owner" | "staff"`, xodimda `position`, `dealership_name`; `401/403 STAFF_BLOCKED`. Xodimlar: `GET/POST /staff`, `PATCH /staff/:id` (`is_active` — blok), `POST /staff/:id/reset-pin` (faqat egasi).
  - Xodimga 403 `FORBIDDEN_FOR_STAFF`: reports cash/today-payments/month, overheads, settings (GET ham), sync, sales legacy/cancel, payments void, car delete, expense delete, staff. Javoblardan `total_expenses`/foyda kalitlari va "Mashina olingan narxi" xarajatlari olib tashlanadi → veb/mobil xodimda tannarx/foydani o'zi hisoblamasin, yashirsin. Salon nomi xodimga `/auth/me` dan.
  - Sotuv/to'lovda `created_by: {id,name}|null`; sotuvda `public_link: {token,created_at}|null`. `POST/DELETE /sales/:id/public-link`, ochiq `GET /public/sales/:token` (buyer_name — faqat ism).
  - Migratsiya `20261202100000_staff_and_public_links` (telefon yagonaligi uchun trigger bilan) bazaga HALI QO'LLANMAGAN — yakuniy testda `npx prisma migrate deploy`. Tekshiruv: tsc toza, oxlint 0, vitest 194/194, build:tsc OK.
  - Diqqat: C: diskda joy tugagan edi (~180 MB qoldi) — og'ir build oldidan joyni tekshiring.
- 2026-12-01: reja yozildi. "Ochiq muammolarni tuzatish" sessiyasi (A1–A10) tugash arafasida — 1-bosqich boshida `git status` va `ListAgents` bilan tekshiring; u hali ishlayotgan bo'lsa, u o'zgartirgan fayllarga tegmang, avval yangi fayllar (yangi modul, migratsiya) bilan boshlang.

## 3.5-bosqich: Audit P1 tuzatishlari (2026-12-02 audit natijasi bo'yicha)
Manba: `docs/audit/YAKUNIY-HISOBOT.md` (N bo'limi) va batafsil `docs/audit/02…06-*.md`. Har band ID bilan (S-1, B-1, W-1, M-1, L-3, W-3, S-4, I-1) — tafsilot, joy va tekshirish usuli o'sha fayllarda. Umumiy qoidalar shu faylning boshida (commit yo'q, token tejash, faqat o'z papkasi, ketma-ket, yangi sessiyaga tez-tez topshirish).

Ketma-ket uch kichik qadam, har biri YANGI sessiyada:
- **3.5a Backend** (`backend/`): S-1 (PIN brute-force: o'sib boruvchi blok 15 daq → 1 soat → 24 soat, blokda egasiga bildirishnoma (push bo'lmasa ilova ichidagi bildirishnoma), refresh tokeni bor ishonchli qurilma blokdan ozod, 429 da `Retry-After`; PIN uzunligi O'ZGARTIRILMAYDI), B-1 (`POST /sync/import` va `sync` modulini olib tashlash — avval klientlar ishlatmasligini `grep` bilan tasdiqlang), L-3 (`void` da `FOR UPDATE` + holatni qayta hisoblash), W-1/M-1 uchun backend qismi faqat audit tavsiya qilgan minimal o'zgarish bo'lsa (masalan, 429 da `Retry-After`; katta inkremental sinxron — P2, QILINMAYDI), S-4 (`app.listen` faqat kerakli interfeysda — konfiguratsiya orqali, DEPLOY.md ga izoh), I-1 (DEPLOY.md: migratsiyadan oldin zaxira). Testlar + `npx tsc --noEmit`, `npx oxlint src/ test/`, `npx vitest run`, `npm run build:tsc`. → 3.5b ni topshiring.
- **3.5b Veb** (`frontend/`): W-1 tez yechim (`getAll` `limit=500`, 200 sahifada jim kesish o'rniga aniq xato, 429 ni "keyinroq qayta urinish" deb ko'rsatish va avtomatik kechiktirib qayta urinish), W-3 (pul yozadigan so'rovlarda `Idempotency-Key`), S-1 dagi yangi 429/blok xabarlarini kirish sahifasida tushunarli ko'rsatish. `npx tsc --noEmit`, `npx vitest run`, `npm run build`. → 3.5c ni topshiring.
- **3.5c Mobil** (ildiz): M-1 (yozuvdan keyin faqat ta'sirlangan obyektni yangilash, ilova qayta ochilganda to'liq yangilash oralig'i 5–10 daqiqa, 200 sahifada ogohlantirish, 429 ni tushunarli ko'rsatish), S-1 xabarlari kirish ekranida. `flutter analyze`, `flutter test --concurrency=1`. → 4-bosqichni (Yakuniy test, pastda) yangi sessiyada boshlang.

Lokal muhit eslatmasi: lokal baza barcha migratsiyalar bilan yangilangan (2026-12-02). Backend ishga tushirish skripti endi admin o'zgaruvchilari va CORS (5190, 5173) bilan: `bash C:/Users/user/AppData/Local/Temp/claude/f53902446af4c67e/63bbaa1c-a918-4825-b25a-538d8622c4a1/scratchpad/be.sh`. Lokal admin kirish ma'lumoti: `release/lokal-admin.txt` (gitga tushmaydi). Backend kodini o'zgartirgach: `npm run build:tsc`, port 4000 dagi eski jarayonni to'xtatib skriptni qayta ishga tushiring — foydalanuvchi lokal saytni ko'rib turishi mumkin, uzoq to'xtatmang.
4-bosqich (Yakuniy test) tugagach foydalanuvchiga hisobot bering va TO'XTANG — commit (5) va server (6) faqat foydalanuvchi aytganda.

## Ertangi reja (2026-12-03) — bosqichlar 4–6
Diskda joy kam bo'lishi mumkin: har og'ir build oldidan `df -h /c` (kamida 3 GB bo'sh bo'lsin). 2026-12-02 da 5.2 GB bo'shatildi (build papkalari va gradle keshi o'chirildi — birinchi APK build sekinroq bo'ladi).

### 4-bosqich: Yakuniy test (bitta sessiya; kodni faqat xato topilsa va kichik bo'lsa tuzatadi)
1. Lokal baza: `C:\Users\user\AppData\Local\Temp\claude\0a35936c9bbab798\63bbaa1c-a918-4825-b25a-538d8622c4a1\scratchpad\pg` ichida `node start.mjs` (5433). Ishlab turgan bo'lsa qayta ishga tushirmang.
2. Backend: `backend/` da `DATABASE_URL=postgresql://avtohisob:localtest@localhost:5433/avto_hisob_db?schema=public npx prisma migrate deploy`, `npm run build:tsc`, eski backend jarayonini (port 4000) to'xtatib `bash C:/Users/user/AppData/Local/Temp/claude/f53902446af4c67e/63bbaa1c-a918-4825-b25a-538d8622c4a1/scratchpad/be.sh` bilan qayta ishga tushiring (admin env o'zgaruvchilari — `backend/DEPLOY.md`; CORS: `ALLOWED_ORIGINS=http://localhost:5190,http://localhost:5173`).
3. Avtomatik: backend `npx tsc --noEmit`, `npx oxlint src/ test/`, `npx vitest run`; frontend `npx tsc --noEmit`, `npx vitest run`, `npm run build`; mobil `flutter analyze`, `flutter test --concurrency=1`.
4. Jonli oqim (veb, `.claude/launch.json` → `web`, port 5190):
   - Admin `/admin`: yangi salon (egasi telefon + PIN).
   - Egasi kiradi → Profil → Xodimlar: xodim qo'shadi (telefon + PIN, lavozim).
   - Xodim kiradi: menyuda faqat ruxsat etilganlar; mashina sahifasida olingan narx/foyda yo'q; sotish formasida foyda yo'q; Hisobot/Foyda/Saqlash manzilini qo'lda ochsa — ruxsat yo'q; mashina qo'shadi, nasiyaga sotadi, to'lov qabul qiladi.
   - Egasi: o'sha sotuv va to'lovda "kim kiritgan" ko'rinadi; hisobot va foyda to'g'ri.
   - Shartnomada "Eslatma yuborish" matni to'g'ri (salon, sana, summa `$1 500`, qoldiq, havola); "Qarz havolasi" yaratish → `/q/<token>` ni login'siz (inkognito) ochish: jadval va qoldiq bor, pasport/telefon YO'Q; havolani bekor qilish → 404.
   - Egasi xodimni bloklaydi → xodim kira olmaydi; admin salonni bloklaydi → egasi ham, xodim ham kira olmaydi.
   - Ikkinchi salon ma'lumoti birinchisiga ko'rinmaydi.
5. Mobil: `flutter build web --dart-define=API_BASE_URL=http://localhost:4000/api/v1 --dart-define=WEB_URL=http://localhost:5190` → `.claude/launch.json` → `mobile-web` (5173): egasi va xodim bilan asosiy qadamlar (xodim cheklovlari, eslatma, havola).
6. Hisobot: jadval (qadam · natija · muammo); foydalanuvchiga 6–8 qator.

### 5-bosqich: Commit (FAQAT foydalanuvchi "commit qil" desa)
- Uch repo: ildiz (Flutter, branch `main`), `backend/` (branch `avtohisob`), `frontend/`. Har birida `git status`; maxfiy fayllar (`.env`, `android/key.properties`, `*.jks`, `release/`, `google-services.json`) commitga tushmasligini tekshiring.
- Mantiqiy bo'laklar bilan bir nechta commit (refaktor/bo'lish; mashina rasmlari; internetsiz rejim; admin panel; xodimlar va havola; dizayn). Xabar o'zbekcha, oxirida tizim ko'rsatmasidagi `Co-Authored-By` qatori.
- Push qilinmaydi (remote yo'q) — foydalanuvchi GitHub manzilini bergandan keyin.

### 6-bosqich: Server va domen (foydalanuvchi server/domen ma'lumotini bergandan keyin)
> **2026-12-09:** quyidagi rejaning bir qismi eskirgan (`release/server.env.template`, `frontend/vercel.json`,
> `frontend/deploy/nginx.conf` endi yo'q yoki ishlatilmaydi). Server bajarilgan; deploy/zaxira — faqat `backend/DEPLOY.md`.
- `backend/DEPLOY.md` bo'yicha: Node 22, PostgreSQL, nginx + HTTPS (certbot), pm2, `.env` (`release/server.env.template` + admin o'zgaruvchilari), migratsiya, zaxira cron (baza + rasmlar, server tashqarisiga), birinchi admin kirishi.
- Domen: `frontend/vercel.json`, `frontend/deploy/nginx.conf` (`server_name`), `env/prod.json` (`API_BASE_URL=https://<domen>/api/v1`, `WEB_URL=https://<domen>`).
- APK/AAB: `flutter build apk --release --dart-define-from-file=env/prod.json` (diskda ≥4 GB joy), `release/` ga nusxa; haqiqiy telefonda sinov.
- Server O'zbekistonda bo'lishi tavsiya etiladi (shaxsiy ma'lumotlar).

### Keyinroq (foydalanuvchi aytmaguncha qilinmaydi)
- Qarzdorlarga avtomatik SMS, trade-in, komissiya/sheriklik, bron, e'lon yuborish.
