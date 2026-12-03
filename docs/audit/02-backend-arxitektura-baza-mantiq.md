# 2-bosqich — Backend A: arxitektura, baza, biznes mantiq

Sana: 2026-12-02. Repo: `backend/` (branch `avtohisob`). Usul: faqat o'qish — `schema.prisma`, 20 migratsiya, servislar va hisob funksiyalari nuqtali o'qildi (`sed -n`, `grep`).
**Ishga tushirilgan yagona buyruq:** `node_modules/.bin/prisma validate` → `The schema at prisma\schema.prisma is valid`. Testlar, jonli baza, `migrate diff` **ishga tushirilmagan** (6-bosqich ishi; yangi migratsiya lokal bazaga qo'llanmagan). Shu sababli poyga holatlari kod mantiqidan chiqarilgan va **"tasdiqlanmagan (testda takrorlanmagan)"** deb belgilangan.

Jiddiylik: **P0** — kritik, darhol; **P1** — production/MVP'dan oldin; **P2** — relizdan keyin tez orada; **P3** — kelajak/yaxshilash.

---

## 1. Qisqa xulosa

Backend yadrosi (sotuv → jadval → to'lov → qarz) **puxta yozilgan**: pul butun dollarda `BigInt`, nasiya foizsiz va qoldiq oxirgi oyga, oy oxiri qisqartiriladi (31-yanvar → 28-fevral), sanalar Toshkent vaqti bo'yicha, mashinani sotish atomar (`updateMany … status:'STOCK'`), to'lov sotuv qatorini `FOR UPDATE` bilan qulflaydi, Idempotency-Key bor, kvitansiya hisoblagichi atomar oshiriladi, qarz/kechikish hisobi bitta sof funksiyada (`sale-summary.*`) va hamma hisobot shu funksiyadan foydalanadi. Modul grafi toza (sirkulyar bog'liqlik, `forwardRef` yo'q).

**P0 topilmadi.** Asosiy xavflar:
1. **`POST /sync/import`** — barcha biznes qoidalarini chetlab o'tadi (mashina holati, qarzdan ortiq to'lov, mijoz yuborgan `status/financed`), parallel importdan himoyasi yo'q; hech bir klient chaqirmaydi (o'lik, lekin ochiq yo'l). **P1**.
2. **Foyda/zarar backendda hisoblanmaydi** — faqat veb (`frontend/src/lib/costs.ts`) va mobil o'zi hisoblaydi; tannarx "Mashina olingan narxi" degan **matn sarlavhasi** bo'yicha topiladi. **P2** (moslik 6-bosqichda tekshirilsin).
3. **To'lovni bekor qilish (`void`) sotuv qatorini qulflamaydi** — to'lov qabul qilish bilan bir vaqtda kelsa, qarzi bor shartnoma `CLOSED` bo'lib qolishi mumkin (tasdiqlanmagan). **P2**.
4. **Hisobotlar butun faol portfelni xotiraga yuklaydi** (`reports/*`, `clients`, `debtors`, cron) — kichik salonda muammo emas, o'sishda tor joy. **P2**.
5. Bazada biznes cheklovlari faqat ilovada: `CHECK` yo'q, kvitansiya va Idempotency-Key uchun unique indeks yo'q, audit jurnalida "kim" yo'q. **P2–P3**.

---

## 2. Arxitektura

### 2.1 Tuzilma (kuzatilgan)
- NestJS modul-per-domen (17 modul). `PrismaModule` va `CommonModule` — `@Global()`. Servislar Prisma'ni to'g'ridan-to'g'ri ishlatadi (repository qatlami yo'q) — shu hajm (~14k qator) uchun **maqbul**, ortiqcha abstraksiya yo'q.
- Katta servislar sof funksiyali fayllarga bo'lingan va "kontekst obyekt" orqali bog'liqlik beriladi: `createSale(ctx, …)` (`sales-create.ts:107`), `createPayment(ctx, …)` (`payments-create.ts:34`), `createLegacySale(ctx, …)`. Bu testlashni osonlashtiradi; kamchiligi — `Pick<SalesService, 'getSaleById'>` kabi turlar servis bilan yordamchi fayl orasida (faqat `import type`) o'zaro bog'liqlik hosil qiladi (runtime sirkulyarlik emas).
- Moliyaviy hisob bitta joyda: `common/services/sale-summary.service.ts` (+ `sale-summary.calc.ts` sof funksiyalar, `sale-summary.types.ts`). Hisobotlar, mijozlar, qarzdorlar, cron, push, ochiq havola — hammasi `calculateSaleSummary()` ni chaqiradi. **Kuchli tomon.**
- Modul importlari (`*.module.ts`) tahlil qilindi: `forwardRef` yo'q, sirkulyar modul bog'liqligi yo'q.

### 2.2 Topilmalar

**A-1. `CacheModule` ulangan, lekin ishlatilmaydi — P3 (tasdiqlandi)**
- Joy: `src/app.module.ts:43-50`. `grep CACHE_MANAGER|CacheInterceptor|@CacheKey src` → hech narsa.
- Ta'sir: ortiqcha bog'liqlik va `CACHE_TTL` env o'zgaruvchisi chalg'itadi; xotira-ichi kesh bo'lsa ham bitta PM2 instansiyada ko'p instansiyaga o'tishda noto'g'ri tanlov bo'lardi.
- Tavsiya: olib tashlash (`@nestjs/cache-manager`, `cache-manager`, `config.cache`), yoki kerak bo'lganda aniq joyga (masalan `reports/cash`) qisqa TTL bilan qo'shish.
- Tekshirish: olib tashlagach `pnpm build && pnpm test`.

**A-2. Global `APP_INTERCEPTOR` feature modul ichida — P3**
- Joy: `src/modules/staff/staff.module.ts:14` — `StaffResponseInterceptor` (xodim javobidan tannarx/foydani olib tashlash) `StaffModule` da global qilib ro'yxatdan o'tgan.
- Ta'sir: xavfsizlik uchun muhim kesishuvchi mantiq feature modulga bog'langan; `StaffModule` importi olib tashlansa yoki testda modulsiz ko'tarilsa, filtr jimgina o'chadi.
- Tavsiya: `AppModule` (yoki `CommonModule`) providerlariga ko'chirish. Xavfsizlik tomoni 3-bosqichda.

**A-3. Sotuv yaratishning uchta mustaqil yo'li — P2**
- Joylar: `POST /sales` (`sales-create.ts`, `is_legacy` bayrog'i bilan "avvalgi" sotuv ham shu yerda), `POST /sales/legacy` (`sales-legacy.ts`, mashina+sotuv+to'lovlar bitta so'rovda), `POST /sync/import` (`sync.service.ts`).
- Ildiz sabab: tarixiy versiyalar (v1.5/v1.6/offline import) qatlam-qatlam qo'shilgan.
- Ta'sir: invariantlar uch joyda har xil: masalan legacy'da `isPlan = downPayment < price` (`sales-legacy.ts`), oddiyda `type` maydonidan; legacy'da jadval yig'indisi narxga teng bo'lishi shart emas (shartnoma jami = boshlang'ich + oylar), oddiyda teng bo'lishi shart (`sales-schedule.ts:112-123`); sync'da hech qanday tekshiruv yo'q (B-1). Bitta qoida o'zgarsa, uch joyni yangilash kerak.
- Tavsiya: umumiy "sotuv invariantlari" funksiyasi (narx/boshlang'ich/muddat/jadval/sana) va uchala yo'l shuni chaqirishi; sync'ni o'chirish (B-1).

**A-4. Kodda "Owner" uchun ikki xil holat maydoni — P3**
- `Dealership.isActive` (bool) va `Dealership.status` (`ACTIVE|BLOCKED`) ikkalasi ham tekshiriladi (`jwt.strategy.ts:48`, `auth.service.ts:195`, `notifications.service.ts:154-160`). `Role` enumida `OWNER|ADMIN` bor, lekin ilovada rollar `owner`/`staff`; `ADMIN` qiymati hech qayerda ishlatilmaydi (super-admin alohida `AdminGuard`).
- Ta'sir: chalkashlik; yangi kod bittasini unutib qo'yishi mumkin. Rol qiymati tokenga `dealership.role` dan yoziladi (`auth.service.ts:233`) — `ADMIN` qo'yilgan diler `RolesGuard` da qanday baholanishi 3-bosqichda tekshirilsin.
- Tavsiya: bitta holat manbai (`status`), `isActive` ni migratsiya bilan `status` ga birlashtirish; `Role` enumini `OWNER` bilan cheklash yoki izohlash.

---

## 3. Baza (PostgreSQL + Prisma)

### 3.1 Sxema xulosasi
13 model, 8 enum, 25 indeks/unique (`schema.prisma`). Barcha ijara jadvallarida `dealershipId` + indeks. Pul — `BIGINT` (butun dollar), sanalar — `DATE` (`saleDate`, `Payment.date`, `dueDate`), vaqt belgilari — `timestamp(3)` (Prisma UTC yozadi). FK siyosati: `Sale → Car` **Restrict** (sotilgan mashinani o'chirib bo'lmaydi — to'g'ri), qolganlari `Dealership` dan **Cascade**. Soft-delete faqat `Car.deletedAt`.
Migratsiyalardagi qo'lda yozilgan himoyalar: `staff.phone` ↔ `dealerships.phone` tizim bo'ylab yagonaligi uchun trigger (`20261202100000…/migration.sql:44-64`), `sale_schedules(sale_id, number)` unique, `20261030130000_close_cash_sales` — eski naqd sotuvlarni `CLOSED` ga o'tkazish (ma'lumot migratsiyasi).

### 3.2 Topilmalar

**D-1. Biznes cheklovlari bazada yo'q (`CHECK` constraint'lar) — P2**
- Joy: barcha migratsiyalar; `grep CHECK prisma/migrations` → faqat trigger. Masalan `payments.amount > 0`, `sales.down_payment <= price`, `sales.months BETWEEN 0 AND 120`, `actual_down_payment <= down_payment`, `car_expenses.amount > 0` — faqat DTO/servisda.
- Ta'sir: qo'lda SQL, skriptlar (`scripts/dealers*`, `restore-dealer.mjs`) yoki `sync/import` (B-1) orqali yaroqsiz qator yozilishi mumkin; `calculateSaleSummary` manfiy/yaroqsiz qiymatda kutilmagan natija beradi.
- Tavsiya: yangi migratsiyada `CHECK` lar (avval mavjud ma'lumotni `SELECT … WHERE NOT (…)` bilan tekshirib).
- Tekshirish: migratsiyadan keyin yaroqsiz `INSERT` xato berishi.

**D-2. Kvitansiya raqami va Idempotency-Key uchun unique indeks yo'q — P3**
- Joy: `schema.prisma` → `Payment @@index([receiptNumber])`, `@@index([dealershipId, idempotencyKey])` (ikkalasi oddiy indeks). Migratsiya `20261027200000…` ham oddiy `CREATE INDEX`.
- Hozirgi himoya: kvitansiya — `dealership.receiptCounter` atomar `increment` (`payments-create.ts:155`, `sales-create.ts:244`); idempotency — sotuv qatori qulfi ostida qayta tekshiruv (`payments-create.ts:118-131`). Oddiy oqim uchun **yetarli**.
- Qolgan xavf: `sync/import` mijozdan kelgan `receipt_number` ni to'g'ridan-to'g'ri yozadi (`sync.service.ts`) → takror `KVT-…` raqamlar; `receiptNumber` indeksi diler bo'yicha emas (global) — qidiruvda foydasi kam.
- Tavsiya: `@@unique([dealershipId, receiptNumber])` (avval takrorlarni tekshirib) va `@@unique([dealershipId, saleId, idempotencyKey])` (NULL'lar unique'ga xalaqit bermaydi).

**D-3. Audit jurnali "kim qildi"ni saqlamaydi va diler bilan birga o'chadi — P2**
- Joy: `AuditLog` modelida `actor` maydoni yo'q (`schema.prisma`, `AuditLog`); `sale.cancel`, `payment.void`, `car.delete` payload'ida faqat sabab/model (`sales.service.ts:283-291`, `payments.service.ts:173-181`). `onDelete: Cascade` — diler o'chirilsa jurnal ham yo'qoladi.
- Ildiz sabab: jurnal xodimlar (v2) paydo bo'lishidan oldin yozilgan; `Sale`/`Payment` da `createdByUserId/Name` qo'shilgan, lekin audit'ga emas.
- Ta'sir: xodimlar paydo bo'lgach "qaysi xodim sotdi/xarajat qo'shdi" faqat `Sale/Payment` yaratishda ko'rinadi; xarajat qo'shish/o'chirish va umumiy xarajat o'chirish **umuman jurnalga yozilmaydi** (`cars-expenses.ts:89-129`, `overheads.service.ts:33-58`) — bu moliyaviy yozuvlar hard-delete qilinadi.
- Tavsiya: `AuditLog.actorId/actorName/actorRole` ustunlari; xarajat va umumiy xarajat yaratish/o'chirishni jurnalga yozish; dilerni o'chirish (CLI) uchun jurnalni alohida arxivlash yoki `SetNull`.

**D-4. Ustun darajasidagi ortiqcha/o'lik maydonlar — P3 (mahsulot qarori bilan bog'liq)**
- `Sale.ratePercent` — har doim `0` yoziladi (`sales-create.ts:211`), o'qilmaydi; `Sale.currency`, `Payment.currency`, `Payment.exchangeRate`, `Payment.contractAmount` — yozilmaydi (faqat default), lekin hisobda `contractAmount ?? amount` o'qiladi (`sale-summary.calc.ts:35`, `payments-push.ts:70`). Valyuta faqat dollar — mahsulot qarori; bu ustunlar zarar qilmaydi, lekin "ko'p valyuta bor" degan yolg'on taassurot beradi.
- `Dealership.shortPlanMonths` — kodda hech qayerda o'qilmaydi (`grep shortPlanMonths src frontend/src lib` → faqat sxema). `accountantTelegramChatId` saqlanadi va qaytariladi (`settings.service.ts:15,47`), lekin backendda Telegram yuborish kodi yo'q.
- `Dealership.role` (`OWNER|ADMIN`) va `isActive` — A-4 ga qarang.
- Tavsiya: hozircha olib tashlamang (orqaga moslik, mobil DTO `settings_dto.g.dart` o'qiydi); hujjatda "rezerv/ishlatilmaydi" deb belgilang, kelajakda bitta tozalash migratsiyasi.

**D-5. Mijoz alohida obyekt emas — P3 (dizayn kuzatuvi)**
- `GET /clients` aslida "sotuvlar ro'yxati" (`clients.service.ts:29-79`): bir xaridor ikki mashina olsa, ikki qator; telefon/pasport bo'yicha birlashtirish yo'q.
- Tavsiya: hozircha shart emas; mijoz tarixi/umumiy qarzi kerak bo'lganda `Client` jadvali va `Sale.clientId`.

**D-6. Davlat raqami yagonaligi faqat ilovada (check-then-insert) — P3**
- Joy: `cars.service.ts:148-186` — omborda shu raqamli mashina bormi, so'ng `create`. Bazada `(dealership_id, plate_normalized) WHERE status='STOCK' AND deleted_at IS NULL` partial unique indeks yo'q.
- Ta'sir: ikki qurilmadan bir vaqtda qo'shilsa — ikki nusxa (tasdiqlanmagan). Kichik ta'sir.
- Tavsiya: partial unique indeks (`isSpecialPlate` istisnolarini hisobga olib) yoki shu so'rovni tranzaksiya + advisory lock ichiga olish.

**D-7. Indekslar — umumiy holat yaxshi, bir nechta bo'shliq — P3**
- Bor: `sales(dealership_id, status)`, `payments(dealership_id, date)`, `payments(sale_id)`, `cars(dealership_id, status)`, `overheads(dealership_id, date)`, `notifications(dealership_id, read_at)`.
- Yo'q: ro'yxatlar `orderBy createdAt desc` bilan sahifalanadi (`sales.service.ts:163`, `cars.service.ts:88`) — `(dealership_id, created_at)` indeksi yo'q; `notifications` `sentAt desc` bo'yicha (`notifications.service.ts:53`) — `(dealership_id, sent_at)` yo'q; matn qidiruvi `contains … insensitive` (`sales-format.ts:137-144`) — `pg_trgm` indeksi yo'q; `audit_log` da `(dealership_id, action, created_at)` yo'q (sync xaritasi shunday o'qiladi).
- Ta'sir: bitta salonda yuzlab–bir necha ming yozuvda sezilmaydi; o'n minglab yozuvda sekinlashadi.
- Tavsiya: yuk oshganda `EXPLAIN ANALYZE` bilan tasdiqlab qo'shish (6-bosqichda jonli bazada).

**D-8. Muddati o'tgan yozuvlar tozalanmaydi — P3**
- `grep refreshToken.deleteMany|notification.deleteMany|auditLog.deleteMany src` → hech narsa. `refresh_tokens` (har login/refresh'da yangi qator), `notifications` (har kuni eslatmalar), `audit_log` (har amal + sync xaritasi to'liq nusxasi) cheksiz o'sadi.
- Tavsiya: kunlik cron — muddati o'tgan/bekor qilingan refresh tokenlarni o'chirish, 90+ kunlik o'qilgan bildirishnomalarni o'chirish.

**D-9. Zaxira/tiklash — yaxshi, cheklov bilan**
- `scripts/backup/db-backup.sh`: `pg_dump -Fc` (izchil snapshot), `UPLOAD_DIR` rasmlari ham arxivga (`:209-215`), GPG shifrlash, `sha256sum`, `flock`, Telegram xabari (token stdin orqali — `:83-88`). `restore.sh`, `restore-dealer.mjs` (bitta dilerni tiklash) bor.
- Cheklov: tiklash amalda sinalganligi haqida dalil (sinov jurnali) topilmadi; tiklash sinovi 6-bosqichga.

**D-10. Prisma sxemasi va migratsiyalar**
- `prisma validate` — muvaffaqiyatli. Sxema ↔ migratsiya mosligi (`prisma migrate diff --from-migrations`) **tekshirilmagan** (shadow baza kerak; 6-bosqichda). Eski migratsiyalarda `IF NOT EXISTS` ishlatilgan (`20261027200000`, `20261028120000`) — qo'lda qo'llangan bazalarga moslashish izi; drift ehtimoli bor (tasdiqlanmagan).

---

## 4. Biznes mantiq

### 4.1 Pul va aniqlik — to'g'ri
- Butun dollar: `IsMoney()` → `IsInt` + `Max(1_000_000_000)` (`common/decorators/money.decorator.ts:5-18`), bazada `BIGINT`. Hisoblar `Number()` da — `MAX_MONEY` (1e9) ostida `Number.MAX_SAFE_INTEGER` (9e15) gacha xavfsiz. Kasr (sent) yo'q — mahsulot qarori (dollar, butun).
- Nasiya foizsiz: `monthly = floor(financed / months)`, `last = financed − monthly·(months−1)` (`sale-summary.service.ts:83-86`) — yig'indi har doim `financed` ga aniq teng, yaxlitlash qoldig'i oxirgi oyda. ✔
- Qo'lda jadval: oylar soni = muddat, summalar musbat, sanalar qat'iy o'suvchi, yig'indi = narx − boshlang'ich (`sales-schedule.ts:80-124`). ✔

**L-1. Xarajat va umumiy xarajat summasida yuqori chegara yo'q — P3**
- Joy: `cars/dto/create-expense.dto.ts:18-21`, `overheads/dto/create-overhead.dto.ts:34-37` — `@IsInt() @Min(1)`, `IsMoney()` (Max) ishlatilmagan. `IsInt(1e20)` → `true`.
- Ta'sir: juda katta summa yozilsa, `expenseTotals` (`cars-expenses.ts:23-28`) va klientlardagi yig'indilar `Number` aniqligini yo'qotadi.
- Tavsiya: `@IsMoney(1)` ga almashtirish.

### 4.2 Sana va vaqt — to'g'ri
- `getTashkentToday()` UTC+5 ni server mintaqasidan qat'i nazar hisoblaydi (`tashkent-date.helper.ts:5-17`); `DATE` ustunlar `T00:00:00Z` bilan yoziladi va `toISOString().slice(0,10)` bilan o'qiladi — siljish yo'q.
- Jadval sanalari har safar **birinchi sanadan** hisoblanadi: `addMonthsClamped(firstDue, n−1)` (`sale-summary.service.ts:112-115`) — 31-yanvar → 28/29-fevral → 31-mart (oy oxiri "yeyilib" ketmaydi). ✔
- Kechikish: `due_date < today` (`isDateOverdue`), kechikish kunlari birinchi kechikkan sanadan. ✔
- Kichik: `sync` da sana bo'lmasa `new Date()` (UTC) ishlatiladi — Toshkent kuni emas (`sync.service.ts`, `saleDate`/`pDate`); B-1 bilan birga hal bo'ladi.

### 4.3 Qarz, to'lov taqsimoti, holatlar
- `calculateSaleSummary` (`sale-summary.service.ts:123-277`): `total = boshlang'ich + financed`, `paid = DOWN + INSTALLMENT + CASH` (bekor qilinmaganlar), `remaining = max(0, total − paid)`. Boshlang'ich to'lov kamomadi (`actualDownPayment < downPayment`) oylik to'lovlardan **oldin** yopiladi (`sale-summary.calc.ts:55-75`) va sotuv kunidan keyin kechikkan hisoblanadi. Oylar ketma-ket qoplanadi (FIFO). ✔
- Naqd sotuv yaratilganda to'liq `CASH` to'lov yoziladi va shartnoma darhol `CLOSED` (`sales-create.ts:218, 237-265`). ✔
- To'lov qabul qilish: summa > qoldiq bo'lsa 422; qoldiq 0 ga tushsa `CLOSED` (`payments-create.ts:147-188`). Bekor qilish (`void`) faqat `INSTALLMENT`, `CLOSED` → `ACTIVE` qaytaradi (`payments.service.ts:141-171`). Sotuvni bekor qilish barcha to'lovlarni bekor qiladi va mashinani omborga qaytaradi (`sales.service.ts:246-294`). ✔

**L-2. Foyda/zarar backendda yo'q; tannarx matn sarlavhasi bo'yicha — P2**
- Joy: backendda `profit` hisoblovchi kod yo'q (`grep profit|foyda src` → faqat xodimdan yashirish ro'yxati `staff-access.helper.ts:64-75`). Tannarx = `CarExpense.title === 'Mashina olingan narxi'` (`staff-access.helper.ts:52-58`, "veb `lib/costs.ts` bilan bir xil"). Foyda veb `frontend/src/lib/costs.ts` va mobil kodda **mustaqil** hisoblanadi. `Car.price` — "Sotish narxi" (`create-car.dto.ts:38-45`), tannarx emas.
- Ildiz sabab: tannarx alohida maydon emas, xarajat yozuvining nomi orqali kodlangan.
- Ta'sir: (a) web va mobil formulalari ajralib ketsa, egasi ikki xil foyda ko'radi (moslik — 6-bosqichda tekshirilsin); (b) sarlavha boshqacha yozilsa (`"Mashina olingan narx"`, ruscha, imlo xatosi) — tannarx oddiy xarajatga aylanadi va xodimga **ko'rinib qoladi** (filtr sarlavhaga tayanadi); (c) umumiy xarajatlar (`Overhead`) bilan sof foyda hisobi ham faqat klientda.
- Tavsiya: `CarExpense.kind` enum (`PURCHASE|REPAIR|DOCS|OTHER`) yoki `Car.purchasePrice` ustuni (mavjud yozuvlarni sarlavha bo'yicha migratsiya); backendda `GET /reports/profit?from&to` (sotuv narxi − tannarx − mashina xarajatlari − davr umumiy xarajatlari) va klientlar shu natijani ko'rsatishi.
- Tekshirish: bir xil ma'lumotda veb, mobil va yangi endpoint natijasini solishtiruvchi test.

**L-3. `void` va `createPayment` poygasi: qarzi bor shartnoma `CLOSED` bo'lib qolishi — P2 (tasdiqlanmagan)**
- Joy: `payments.service.ts:117-189` — sotuv holati tranzaksiyadan **oldin** o'qiladi (`payment.sale.status`), tranzaksiyada `sales` qatori qulflanmaydi va qoldiq qayta hisoblanmaydi. `payments-create.ts:118-188` esa `FOR UPDATE` qulf ostida qoldiqni hisoblaydi.
- Senariy: A — `createPayment` qulf oldi, to'lovlarni o'qidi (X hali faol), `remaining == amount`. B — `void(X)` (qulf kutmaydi) X ni bekor qilib commit qildi; sotuv o'sha payt `ACTIVE` edi, shuning uchun holatga tegmadi. A — `newRemaining = 0` deb `CLOSED` yozdi. Natija: haqiqiy qarz = X, lekin shartnoma `CLOSED`; hisobotlar faqat `ACTIVE` ni ko'radi (`reports.service.ts:43`, `clients.service.ts`), qarz "yo'qoladi".
- Shunga o'xshash: `void` dagi `tx.sale.update({ where: { id } , data: { status: 'ACTIVE' } })` shartsiz — eskirgan holatga asoslanadi (`CANCELLED` bilan to'qnashuvda deadlock bilan tugaydi, ma'lumot buzilmaydi — tahlil bo'yicha).
- Tavsiya: `void` tranzaksiyasida ham `SELECT … FROM sales WHERE id=$1 FOR UPDATE`, so'ng holatni **qayta hisoblangan** `remaining` dan aniqlash (`remaining > 0 && status='CLOSED'` → `ACTIVE`); umuman, holatni har doim summary'dan chiqaradigan bitta `recomputeSaleStatus(tx, saleId)` yordamchisi.
- Tekshirish: integratsiya testi — ikki parallel tranzaksiya (`Promise.all`) bilan.

**L-4. Hisobot ko'rsatkichlarida legacy nomuvofiqligi — P3**
- Joy: `reports.service.ts:137-154` — `sold_this_month` legacy sotuvlarni chiqarib tashlaydi (`isLegacy: false`), `sold_total` esa kiritadi.
- Tavsiya: ikkalasida bir xil qoida (yoki javobda alohida `legacy_total`).

**L-5. Legacy sotuvda "narx" va "shartnoma jami" farq qilishi mumkin — P3 (dizayn kuzatuvi)**
- Joy: `sales-schedule.ts:126-154` (`resolveLegacySchedule` izohi: "Yig'indi qoldiqqa teng bo'lishi shart emas"), `sales-legacy.ts` (`financed = sum(schedule)`).
- Ta'sir: `Sale.price` ≠ `downPayment + financed`; foyda klientda `price` bo'yicha, qarz backendda `total` bo'yicha hisoblanadi — ikki xil raqam (L-2 bilan bog'liq).
- Tavsiya: legacy uchun ham `price` ni `total` ga tenglash yoki farqni (chegirma/ustama) alohida maydonda saqlash.

**L-6. Legacy dublikat himoyasi — vaqt oynasi bilan (2 daqiqa) — P3**
- Joy: `sales-legacy.ts` — `pg_advisory_xact_lock` + bir xil (xaridor, sana, narx, raqam) sotuv 2 daqiqa ichida bo'lsa qaytariladi (`LEGACY_DUPLICATE_WINDOW_MS`). Idempotency-Key ishlatilmaydi; `createdByUserId` yozilmaydi (actor uzatilmaydi).
- Ta'sir: oflayn navbat 2 daqiqadan keyin qayta yuborsa — dublikat. Kim kiritgani noma'lum.
- Tavsiya: `/sales` va `/sales/legacy` da ham Idempotency-Key (to'lovdagi kabi); actor'ni uzatish.

### 4.4 Tranzaksiyalar va poyga holatlari — umumiy baho

| Amal | Himoya | Baho |
|---|---|---|
| Sotuv yaratish | tranzaksiya + `car.updateMany(status:'STOCK')` atomar | ✔ ikki marta sotib bo'lmaydi |
| To'lov qabul qilish | tranzaksiya + `sales FOR UPDATE` + qulf ostida qayta tekshiruv + Idempotency-Key (24 soat) | ✔ |
| To'lovni bekor qilish | shartli `updateMany(isVoided:false)` | ⚠ sotuv qulflanmaydi (L-3) |
| Sotuvni bekor qilish | shartli `updateMany(status≠CANCELLED)`, to'lovlar va mashina bitta tranzaksiyada | ✔ (to'lov qulfi bilan ketma-ketlashadi) |
| Legacy sotuv | advisory lock + vaqt oynasi | ⚠ (L-6) |
| Mashinani o'chirish | holat tekshiruvi tranzaksiyadan **tashqarida** (`cars.service.ts:270-300`) | ⚠ P3: shu payt sotilsa — FK xatosi yoki sotilgan mashina soft-delete bo'lishi mumkin (tasdiqlanmagan) |
| Kvitansiya raqami | `receiptCounter: { increment }` tranzaksiyada | ✔ |
| Sync import | bitta tranzaksiya, lekin qulfsiz xarita | ✖ (B-1) |

Izolyatsiya darajasi — Postgres default `READ COMMITTED` (alohida `isolationLevel` berilmagan); yuqoridagi qulflar shu daraja uchun to'g'ri tanlangan.

### 4.5 `POST /sync/import`

**B-1. Offline import barcha biznes qoidalarini chetlab o'tadi va hech kim ishlatmaydi — P1**
- Joy: `src/modules/sync/sync.service.ts` (226 qator), controller `@OwnerOnly()` (`sync.controller.ts:16-22`). Klientlarda chaqiruv yo'q: `grep "sync/import" lib frontend/src` → 0.
- Muammolar:
  1. Sotuv mashina holatini tekshirmaydi va `SOLD` qilmaydi — `STOCK` mashinaga sotuv, bitta mashinaga bir nechta sotuv mumkin.
  2. `monthlyPayment/lastPayment/financed/status` mijozdan olinadi, qayta hisoblanmaydi; `status:'CLOSED'` qarz bilan, `'ACTIVE'` to'liq to'langan holda yozilishi mumkin → hisobotlar (`status:'ACTIVE'` filtri) noto'g'ri.
  3. To'lovlar qoldiqdan oshishi, `DOWN/CASH` turini erkin tanlash, `receipt_number` ni mijozdan olish (D-2) mumkin.
  4. Idempotentlik xaritasi `AuditLog` dagi oxirgi `sync.import_map` yozuvidan o'qiladi, qulfsiz — ikki parallel import ikkalasi ham bo'sh xaritani ko'rib, hamma narsani ikki marta yaratadi. Har importda butun xarita yangi audit qatoriga to'liq nusxalanadi (o'sish).
  5. Mavjud server mashinasiga bog'langan sotuv (`car_id` xaritada yo'q) jimgina tashlab ketiladi (`continue`) — foydalanuvchiga hisobot yo'q.
- Ta'sir: egasi (yoki eski ilova versiyasi) o'z moliyaviy ma'lumotini buzishi mumkin; boshqa dilerga ta'sir yo'q (`dealershipId` tokendan).
- Tavsiya: klientlar ishlatmayotgani tasdiqlansa (eski APK'lar ham — 5-bosqich) — endpoint va modulni olib tashlash. Kerak bo'lsa: `createSale`/`createPayment` ning o'zini chaqirish, `pg_advisory_xact_lock('sync:'+dealershipId)`, xaritani alohida jadvalda (`sync_map(dealership_id, entity, local_id) UNIQUE`).
- Tekshirish: STOCK bo'lmagan mashinaga sync qilib ko'rish (testda) — hozir o'tadi, tuzatishdan keyin 409.

### 4.6 Kengayuvchanlik (tezlik) — biznes hisoblari bilan bog'liq

**P-1. Hisobotlar butun faol portfelni har so'rovda xotirada hisoblaydi — P2**
- Joy: `reports.service.ts:40-52, 238-250, 293-305` (`cash`, `month`, `overdue`), `clients.service.ts:29-46` (`clients` — ACTIVE **va CLOSED**, sahifalashsiz, butun tarix), `clients.service.ts:83-95` (`debtors`), `notifications-reminders.ts:81` (cron). Har biri `sale.findMany({ include: { car, schedules, payments } })` → JS'da `calculateSaleSummary`.
- Ta'sir: 1 salon × 300 faol nasiya × ~24 oy — sezilmaydi. 3–5 ming shartnomali salonda yoki ko'p salonli serverda bosh sahifa har ochilganda o'n minglab qator; `GET /clients` yopilgan shartnomalar bilan cheksiz o'sadi. Cron har 5 daqiqada **ketma-ket** barcha dilerlarni aylanadi (`notifications.service.ts:164-178`).
- Tavsiya (bosqichma-bosqich): (1) `GET /clients` ga sahifalash va server qidiruvi; (2) `Sale` da denormallashtirilgan `paidTotal`, `remaining`, `nextDueDate`, `overdueSince` (to'lov/void/cancel tranzaksiyasida yangilanadi; `calculateSaleSummary` dan) — hisobotlar SQL bilan; (3) kerak bo'lsa `reports/cash` ga 30–60 s kesh.
- Tekshirish: 5 000 sotuvli seed bilan `reports/cash` vaqtini o'lchash (6-bosqich).

**P-2. Cron bitta instansiyaga mo'ljallangan — P3**
- `remindedOn` xotirada (`notifications.service.ts:174-177`), push oldin yuboriladi, `dedupeKey` unique keyin yoziladi — PM2 cluster/2+ instansiyada bir xil kunlik push ikki marta ketishi mumkin. Hozir `ecosystem.config.cjs` — 1 instansiya, shuning uchun muammo emas.
- Tavsiya: gorizontal kengayishdan oldin `pg_advisory_lock('reminders')` yoki avval `notification.create` (unique), muvaffaqiyatli bo'lsa push.

---

## 5. Kuchli tomonlar (saqlash kerak)
- Moliyaviy hisob bitta sof modulda, hamma joy shundan foydalanadi; testlar shu modulga yozilgan (`sale-summary.service.spec.ts`, `v1-5-0-features.spec.ts`, `v1-6-0-legacy.spec.ts`, `hardening.spec.ts` — ishga tushirilmagan).
- Pul butun son, foizsiz nasiya yaxlitlash qoldig'i oxirgi oyda, oy oxiri qisqartirish, Toshkent sanasi.
- To'g'ri tanlangan qulflar (`FOR UPDATE`, shartli `updateMany`, advisory lock), Idempotency-Key.
- Push/bildirishnoma tranzaksiyadan tashqarida va xatosi asosiy amalni buzmaydi (`.catch(() => null)`).
- Soft-delete faqat tarixi bor mashinada; sotilgan mashinani o'chirish FK `Restrict` bilan bazada ham to'silgan.
- Zaxira skripti: izchil dump + rasmlar + shifrlash + checksum.

## 6. Topilmalar jadvali

| ID | Jiddiylik | Qisqacha | Joy |
|---|---|---|---|
| B-1 | P1 | `sync/import` biznes qoidalarini chetlab o'tadi, qulfsiz, ishlatilmaydi | `modules/sync/sync.service.ts` |
| L-2 | P2 | Foyda backendda yo'q; tannarx sarlavha matni bo'yicha | `staff-access.helper.ts:52-58`, `frontend/src/lib/costs.ts` |
| L-3 | P2 | `void` sotuvni qulflamaydi → qarzli shartnoma `CLOSED` (tasdiqlanmagan) | `payments.service.ts:117-189` |
| P-1 | P2 | Hisobotlar/`clients` butun portfelni xotirada hisoblaydi; `clients` sahifalashsiz | `reports.service.ts`, `clients.service.ts` |
| A-3 | P2 | Sotuv yaratishning 3 yo'li, invariantlar har xil | `sales-create.ts`, `sales-legacy.ts`, `sync.service.ts` |
| D-1 | P2 | Bazada `CHECK` cheklovlar yo'q | `prisma/migrations/*` |
| D-3 | P2 | Audit'da actor yo'q; xarajat/umumiy xarajat o'chirish jurnalsiz, hard-delete | `schema.prisma` `AuditLog`, `cars-expenses.ts:110-129`, `overheads.service.ts:46-58` |
| D-2 | P3 | Kvitansiya/Idempotency uchun unique indeks yo'q | `schema.prisma` `Payment` |
| D-4 | P3 | O'lik ustunlar (`ratePercent`, `exchangeRate`, `contractAmount`, `currency`, `shortPlanMonths`, telegram chat id) | `schema.prisma` |
| D-5 | P3 | Mijoz alohida obyekt emas | `clients.service.ts` |
| D-6 | P3 | Davlat raqami yagonaligi check-then-insert | `cars.service.ts:148-186` |
| D-7 | P3 | `created_at`/`sent_at`/trigram indekslari yo'q | `schema.prisma` |
| D-8 | P3 | Refresh token/bildirishnoma/audit tozalanmaydi | — |
| A-1 | P3 | `CacheModule` ishlatilmaydi | `app.module.ts:43-50` |
| A-2 | P3 | Global interceptor `StaffModule` ichida | `staff.module.ts:14` |
| A-4 | P3 | `isActive`+`status`, `Role.ADMIN` ortiqcha | `schema.prisma`, `auth.service.ts:233` |
| L-1 | P3 | Xarajat summasida `Max` yo'q | `create-expense.dto.ts:18-21`, `create-overhead.dto.ts:34-37` |
| L-4 | P3 | `sold_this_month` vs `sold_total` legacy qoidasi har xil | `reports.service.ts:137-154` |
| L-5 | P3 | Legacy: `price` ≠ shartnoma jami | `sales-schedule.ts:126-154` |
| L-6 | P3 | Legacy dublikat himoyasi 2 daqiqalik oyna; actor yozilmaydi | `sales-legacy.ts` |
| P-2 | P3 | Cron ko'p instansiyada ikki marta push | `notifications.service.ts:146-185` |
| — | P3 | Mashinani o'chirishda holat tekshiruvi tranzaksiyadan tashqarida | `cars.service.ts:270-300` |

## 7. Keyingi bosqichlarga uzatiladigan savollar
- **3-bosqich (API/xavfsizlik):** xodim `POST cars/:id/expenses` orqali "Mashina olingan narxi" sarlavhali xarajat qo'sha oladimi va bu tannarxni o'zgartiradimi (`cars.controller.ts:131` — `@OwnerOnly` yo'q); `Role.ADMIN` tokenda `RolesGuard` da qanday baholanadi (A-4); `GetSalesDto.status` noto'g'ri qiymatda Prisma xatosi → 500 bo'ladimi (`sales-format.ts:113`); `auth-lockout.ts:108-118` dagi `$queryRaw` jadval nomini qanday qo'yadi; `staff.controller` da `@Roles` yo'qligi (1-bosqich §12).
- **5-bosqich (mobil):** eski APK versiyalari `sync/import` ni chaqiradimi (B-1 ni olib tashlash xavfsizligi).
- **6-bosqich (moslik/test):** veb `lib/costs.ts` va mobil foyda formulasini solishtirish (L-2); L-3 poygasini integratsiya testida takrorlash; `prisma migrate diff` bilan drift; 5 000 sotuvli seed bilan hisobot tezligi (P-1); zaxiradan tiklash sinovi (D-9).
