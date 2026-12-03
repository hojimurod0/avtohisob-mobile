# 2-faza: Backend, baza, API va biznes mantiq

> Asosiy hisobot: [`../TOLIQ-AUDIT-2026-12-03.md`](../TOLIQ-AUDIT-2026-12-03.md) — 6 (backend qismi), 7, 8, 9-bo'limlar.
> Kod o'qilgan vaqt: 2026-12-03 (2-faza sessiyasi). `be-e2e` (`backend/test/`) va `mobil-jonli-apk` (`lib/`) sessiyalari parallel bo'lishi mumkin — `lib/` dagi qator raqamlari keyin siljishi mumkin. `backend/src/` va `backend/prisma/` qator raqamlari shu vaqt holatida.
> Usul: `backend/src/**` (spec'larsiz, ~15 900 qator) va `prisma/schema.prisma` + 24 migratsiya o'qildi; veb (`frontend/src/lib/{installment,costs,kassa}.ts`, `api/mappers.ts`, `pages/ProfitPage.tsx`) va Flutter (`lib/features/sales/domain/logic/installment.dart`, `features/costs/domain/logic/costs.dart`, `features/reports/domain/logic/reports_summary.dart`, `sales/domain/entities/sale.dart`) formulalari qatorma-qator solishtirildi. Jonli tekshiruv: lokal `:4000` ga faqat `GET` (+ 2 ta login `POST`, faqat `last_login_at` yoziladi); login ma'lumoti `release/lokal-sinov.txt` dan o'qildi, qiymati hech qayerga yozilmadi.
> Belgilar: **[F]** — koddan yoki jonli so'rovdan tasdiqlangan fakt; **[T]** — taxmin/xulosa; **[?]** — tekshirilmagan, keyingi fazaga.

---

## Qisqa xulosa

- **Yozish oqimlari puxta [F]:** sotuv, to'lov, void, bekor qilish, avvalgi sotuv, xodim/admin amallari — hammasi `$transaction` ichida, shartli yozuv (`updateMany ... where status`), shartnoma qatorini `SELECT … FOR UPDATE` bilan qulflash, avvalgi sotuvda `pg_advisory_xact_lock`, kvitansiya hisoblagichi atomik `increment`. Bir mashinani ikki marta sotish, parallel to'lov bilan qarzdan oshirish, ikki marta void — kod darajasida yopilgan.
- **Tenant izolyatsiyasi [F]:** barcha servislarda `dealershipId` filtri bor (raw SQL'da ham ikki tomonlama); yagona istisno — FCM qurilma tokeni bo'yicha o'chirish/ko'chirish (API-05, past xavf).
- **Hisob formulasi (qarz/jadval/kechikish) uch joyda ekvivalent [F]**, lekin **agregat va hisobot qatlamida farqlar bor** (BL-02, BL-03, BL-08, BL-09), **foyda (oylik/yillik/sof) esa umuman backendda yo'q** — faqat veb va Flutter'da (BL-01). API har sotuvga `summary` ni allaqachon qaytaradi, lekin ikkala klient uni e'tiborsiz qoldirib qayta hisoblaydi.
- **Jonli tasdiqlangan xatolar:** `GET /cars?status=foo`, `GET /sales?status=foo`, `GET /cars?q=40000` → **500** (API-01, API-02).
- **Ruxsat bo'shlig'i:** xodim `POST /sales` ga `is_legacy: true` yuborib, faqat egasiga ochiq `POST /sales/legacy` cheklovini chetlab o'tadi — avvalgi sotuv push'siz va foyda hisobotidan tashqarida qoladi (BL-04).
- Yangi **Critical yo'q**; **High: 1** (BL-01); Medium: 8; qolganlari Low/Info.

---

## 7. Business Logic

### 7.1 Pul, yaxlitlash, valyuta, vaqt

| Mavzu | Haqiqiy holat | Dalil |
|---|---|---|
| Pul turi | Bazada `BigInt` (butun dollar, sent yo'q). Hisoblashda `Number(...)` ga o'tkaziladi; DTO cheklovi `MAX_MONEY = 1 000 000 000` → JS `Number` aniqligi (2^53) yetarli | `schema.prisma:155,202-210,244,344,362`; `common/decorators/money.decorator.ts:5-18` [F] |
| Cheklovsiz summa | Mashina xarajati va umumiy xarajat `amount` — `@IsInt @Min(1)`, **`@Max` yo'q** (IsMoney ishlatilmagan) | `cars/dto/create-expense.dto.ts:19-21`; `overheads/dto/create-overhead.dto.ts:35-37` [F] → API-04 |
| Yaxlitlash | Nasiya oyligi `Math.floor(financed / months)`, qoldiq oxirgi oyga: `last = financed − monthly·(months−1)`. Foiz ishlatilmaydi (`rate_percent` hamisha 0) | `sale-summary.service.ts:83-85`; `sales-create.ts:211` [F] |
| Foiz (`Decimal(5,2)`) | Faqat saqlanadi (`0`), hisobga kirmaydi; javobda `rate_percent: 0` | `schema.prisma:207`; `sales-format.ts:94` [F] |
| Valyuta | `sales.currency`, `payments.currency` hamisha `'USD'` yoziladi; `payments.exchange_rate` default `1`, hech qayerda yozilmaydi; `payments.contract_amount` hech qayerda yozilmaydi (doim `null`), lekin hisobda `contractAmount ?? amount` qoidasi qolgan. Foydalanuvchi qarori (faqat dollar) bilan mos; maydonlar — o'lik meros | `sales-create.ts:215`; `sales-legacy.ts:211,257,281`; `sale-summary.calc.ts:35`; `sale-summary.loader.ts:73`; `format.helper.ts:212-216` [F] → BL-11 |
| Vaqt zonasi (backend) | "Bugun" = UTC+5 ofset bilan (`getTashkentToday`), sanalar `DATE` ustunlarida `YYYY-MM-DDT00:00Z` sifatida (`parseDateString`), formatlash UTC qismlaridan — server qaysi TZ da bo'lishidan qat'i nazar to'g'ri | `common/helpers/tashkent-date.helper.ts:5-17,19-37,69-71` [F] |
| Vaqt zonasi (veb) | `Intl.DateTimeFormat(..., { timeZone: 'Asia/Tashkent' })` — backend bilan bir xil | `frontend/src/lib/dates.ts:8-14` [F] |
| Vaqt zonasi (Flutter) | `today() => dateOnly(DateTime.now())` — **qurilmaning o'z zonasi** | `lib/core/utils/dates.dart:3-5`; `installment.dart:110` [F] → BL-08 |
| Oy qo'shish | `addMonthsClamped`: oy oxiriga qisiladi (31-yanvar + 1 oy = 28/29-fevral). Jadval **birinchi to'lov sanasidan** hisoblanadi, shuning uchun 31-yanvar sotuvida barcha keyingi oylar 28-sanaga tushadi (uch joyda bir xil) | `tashkent-date.helper.ts:77-92`; `sale-summary.service.ts:100-118`; veb `installment.ts:84-85`; Flutter `sale.dart:99-102` [F] → BL-10 |
| Kechikish kunlari | `diffInDays(today, firstOverdue)`, kamida 0 | `tashkent-date.helper.ts:116-123`; `sale-summary.service.ts:257-259` [F] |

### 7.2 Mashina hisobi va tannarx

**Tannarx manbai [F]:** `cars.price` **tannarx hisobida ishlatilmaydi**. Tannarx = mashinaning barcha `car_expenses` yozuvlari yig'indisi; shundan sarlavhasi `trim().toLowerCase() === 'mashina olingan narxi'` bo'lganlari "olingan narx" (`purchase_price`).

```
purchase_price = Σ amount (car_expenses, sarlavha = "Mashina olingan narxi")
cost_total     = Σ amount (barcha car_expenses)               -- = total_expenses
expenses_total = cost_total − purchase_price
profit         = (status = SOLD va faol/yopiq sotuv bor va purchase_price > 0) ? sale.price − cost_total : null
```
Dalil: `common/helpers/staff-access.helper.ts:53-60`; `cars/cars-expenses.ts:19-40` (bitta `groupBy(carId,title)` so'rovi); `cars/cars-format.ts:35-49,73`.

- Olingan narx **alohida so'rov** bilan xarajat sifatida qo'shiladi: Flutter `SetPurchasePrice` eski "olingan narx" yozuvlarini birma-bir `DELETE /expenses/:id` qilib, keyin `POST /cars/:id/expenses` yuboradi (`lib/features/costs/domain/usecases/costs_usecases.dart:75-93`); veb mashina saqlangandan keyin alohida qo'shadi va xato bo'lsa "Mashina saqlandi, lekin olingan narxi saqlanmadi" deydi (`frontend/src/pages/CarFormPage.tsx:136`) [F]. Atomik emas → BL-06 (ARX-04 tasdiqlandi).
- `DELETE /expenses/:id` faqat egasiga (`cars.controller.ts:152-153`), `POST /cars/:id/expenses` xodimga ham ochiq va sotilgan mashinaga ham ruxsat (`cars-expenses.ts:99-118`, mashina holati tekshirilmaydi) [F]. Xodim "Mashina olingan narxi" sarlavhali ikkinchi yozuv qo'shsa, tannarx ikki baravar bo'ladi, o'chira olmaydi.
- Mashina tahriri: sotilgan mashinada `model/year/plate/price` o'zgartirilmaydi (409 `CAR_ALREADY_SOLD`), sotuvchi ma'lumoti, rang, probeg — mumkin (`cars.service.ts:252-266`) [F].
- Omborda kunlar: `days_in_stock = max(0, today − created_at)` (`cars-format.ts:55-57`) [F].
- O'chirish: faqat `STOCK`; sotuv tarixi bo'lsa — soft delete (`deleted_at`) + galereya o'chadi, bo'lmasa — hard delete (xarajatlar CASCADE bilan o'chadi) (`cars.service.ts:365-420`) [F].
- Dublikat raqam: faqat omborda turgan (`STOCK`, o'chirilmagan) va "maxsus raqam" bo'lmagan mashinalar orasida tekshiriladi; bazada unique yo'q (`cars.service.ts:181-197`) [F] → DB-07.

### 7.3 Sotuv yaratish (naqd va nasiya)

Oqim: `POST /sales` → `SalesController.createSale` (`sales.controller.ts:96-107`, `@CurrentActor`) → `createSale` (`sales-create.ts:107-293`):

1. `readSaleTerms`: `isPlan = dto.type === 'plan'` (`sales-schedule.ts:27-34`). **`type` faqat `@IsString()`** (`create-sale.dto.ts:82-83`) — `'PLAN'`, `'nasiya'` va h.k. jim naqd sotuvga aylanadi → BL-05.
2. Avvalgi (legacy) bo'lsa: sana `2023-01-01…bugun`, birinchi to'lov sotuvdan keyin 3 oy ichida (`sales-create.ts:41-64`).
3. Qo'lda jadval: faqat nasiyada, oylar soni = `months`, summalar > 0, sanalar qat'iy o'suvchi, birinchi sana = `first_due_date`, yig'indi = `price − down_payment` (`sales-schedule.ts:61-123`).
4. Nasiya shartlari: `down_payment < price`, `1 ≤ months ≤ 120` (`sales-schedule.ts:37-58`); sotuv sanasi kelajakda emas; `actual_down_payment ≤ down_payment`; birinchi to'lov sotuvdan oldin emas (`sales-create.ts:67-102`). **Pastki sana chegarasi yo'q** (oddiy sotuv 1900-01-01 bilan ham o'tadi; `IsCalendarDate` 1900–2200) → BL-15.
5. Tranzaksiya (`sales-create.ts:146-285`): (a) `car.updateMany({id, dealershipId, status:'STOCK', deletedAt:null} → SOLD)`; `count=0` bo'lsa 404 `CAR_NOT_FOUND` yoki 409 `CAR_ALREADY_SOLD`; (b) sotuv yozuvi — sotuvchi ma'lumoti nusxasi (`prevOwnerSnapshot`), `status = isPlan ? ACTIVE : CLOSED`, `rate_percent 0`, `currency USD`, `monthly/last/financed` `calculatePlan` dan; (c) qo'lda jadval `sale_schedules` ga; (d) boshlang'ich to'lov: naqdda `price` (kind `CASH`), nasiyada `actual_down_payment ?? down_payment` (kind `DOWN`), `> 0` bo'lsa — `dealership.receipt_counter += 1` → `KVT-000123`; (e) `audit_log`.
6. Tranzaksiyadan keyin (legacy emas bo'lsa) push + `notifications` yozuvi — barcha salon qurilmalariga, xodimlarnikiga ham (`sales-create.ts:296-342`); xato jim yutiladi.
7. Javob: `getSaleById` → `formatSale(sale, summary, payments)` (`sales.service.ts:200-229`).

**Poyga [F]:** bir mashinani ikki parallel so'rov sotsa, PostgreSQL READ COMMITTED'da ikkinchi `UPDATE` birinchisi commit bo'lguncha kutadi va `WHERE status='STOCK'` qayta baholanib `count=0` → 409. Kvitansiya hisoblagichi salon qatorini qulflaydi — raqamlar to'qnashmaydi.

### 7.4 Nasiya jadvali

```
remainder = financed = max(0, price − down_payment)
monthly   = floor(financed / months)
last      = financed − monthly·(months − 1)
total     = down_payment + financed
due(n)    = addMonthsClamped(first_due ?? addMonthsClamped(sale_date, 1), n − 1)
```
Qo'lda jadval bo'lsa: `financed = Σ schedule.amount`, `monthly = schedule[0]`, `last = schedule[last]`, sanalar jadvaldan (`sale-summary.service.ts:45-95,100-118,145-156`; `sales-schedule.ts:157-183`).

**Misol A** [F, formuladan]: narx 10 000, boshlang'ich 2 000, 3 oy, sotuv 2026-01-31, `first_due` yo'q → financed 8 000, oylik 2 666, 2 666, **2 668**; sanalar 2026-02-28, 2026-03-28, 2026-04-28 (BL-10: aprel 30 kunlik bo'lsa ham 28).

Preview: `POST /sales/preview` yuqoridagi bilan bir xil, saqlamaydi (`sales-schedule.ts:188-258`); tranzaksiyasiz, tenant'siz (bazaga tegmaydi).

### 7.5 Qarz, holat va kechikish (`calculateSaleSummary`)

`sale-summary.service.ts:123-277` + `sale-summary.calc.ts:8-74`:

```
total     = CASH: price | PLAN: down_payment + financed (yoki down + Σ jadval)
paid      = Σ (bekor qilinmagan to'lovlar, COALESCE(contract_amount, amount)), tur: DOWN + INSTALLMENT + CASH
remaining = max(0, total − paid)
shortfall = PLAN va actual_down ≠ null ? max(0, down − actual_down) : 0          -- kelishilgan boshlang'ichdan kam olingan
extraDown = actual_down ≠ null ? max(0, downPaid − actual_down) : 0
leftShort = max(0, shortfall − extraDown)
fromInst  = min(installmentPaid, leftShort);  unpaidShortfall = leftShort − fromInst
credit    = installmentPaid − fromInst                                         -- oylarga FIFO
har oy n: covered = min(amount_n, credit); credit −= covered; left = amount_n − covered
  state = covered ≥ amount ? paid : due < today ? overdue : covered > 0 ? partial : upcoming
overdue_amount = (unpaidShortfall, agar today > sale_date) + Σ left (overdue oylar)
overdue_days   = today − (birinchi kechikkan sana: sotuv kuni yoki oy sanasi)
is_closed = remaining = 0;  progress = paid / total (4 xona, backendda chegaralanmaydi)
```

**Misol B** [F, formuladan; veb va Flutter bir xil natija beradi]: Misol A shartnomasi, `actual_down_payment = 1 500` (500 kamomad), 2026-02-20 da 2 000 oylik to'lov, bugun 2026-03-01 → paid 3 500, remaining 6 500; 2 000 dan avval 500 kamomad yopiladi, credit 1 500 → 1-oy: covered 1 500, left 1 166, `overdue` (28-fevral o'tgan); 2–3-oy `upcoming`; overdue_amount 1 166, overdue_days 1.

**Ichki muvofiqlik jonli tekshirildi [F]:** lokal bazada `GET /reports/cash` `street_money = 28 150` = `GET /sales?status=active` dagi `summary.remaining` yig'indisi (4 sotuv) = `GET /clients` dagi `remaining` yig'indisi.

### 7.6 To'lov qabul qilish va taqsimot

Oqim: `POST /sales/:id/payments` (`payments.controller.ts:64-94`; sarlavhalar `Idempotency-Key`, `X-Device-Token`) → `createPayment` (`payments/payments-create.ts:34-254`):
1. `amount ≥ 1` (DTO `@IsMoney(1)` + qayta tekshiruv, `:42-47`); sotuv `findFirst({id, dealershipId})` → 404.
2. Kalit bo'lsa: shu sotuv + kalit + 24 soat ichidagi to'lov topilsa — o'sha qaytariladi (`:65-88`).
3. `status !== ACTIVE` → 409 `SALE_NOT_ACTIVE`; `amount > remaining` → 422 `AMOUNT_EXCEEDS_REMAINING`; sana: kelajakda emas, sotuvdan oldin emas, legacy'da 2023-01-01 dan oldin emas (`payments-format.ts:15-45`).
4. Tranzaksiya: `SELECT id FROM sales WHERE id=… FOR UPDATE` (`:118`) → kalit dublikati qulf ostida qayta tekshiriladi → sotuv qayta o'qiladi, holat va qoldiq qayta tekshiriladi → `receipt_counter += 1` → to'lov (kind **har doim `INSTALLMENT`**, method `CASH|CARD|TRANSFER`) → `remaining = 0` bo'lsa `CLOSED` → audit (`:114-210`).
5. Push (legacy bo'lmasa, chaqiruvchi qurilmadan tashqari barcha qurilmalarga) (`:236-248`; `payments-push.ts:48-53`).

Taqsimot ko'rinishi `POST /sales/:id/payments/preview` → `previewPaymentAllocation`: avval boshlang'ich kamomad, keyin `left > 0` oylar FIFO (`sale-summary.service.ts:282-342`). Pul qaysi oyga "tegishli" ekanligi saqlanmaydi — har safar FIFO bilan qayta hisoblanadi (ma'lumot modeli qarori) [F].

### 7.7 To'lovni bekor qilish (void)

`POST /payments/:id/void` (faqat egasi: `payments.controller.ts:96-99`) → `voidPayment` (`payments.service.ts:117-209`): to'lov `findFirst({id, dealershipId})`; allaqachon void → 409; **faqat `INSTALLMENT`** (DOWN/CASH → 400 `CANNOT_VOID_INITIAL_PAYMENT`); tranzaksiyada sotuv `FOR UPDATE`, shartli `updateMany({isVoided:false})`, so'ng `CLOSED` sotuvning qoldig'i qayta hisoblanib > 0 bo'lsa `ACTIVE` ga qaytadi; audit; push (xodim qurilmalariga ham — `payments-push.ts:161-165`). To'lov o'chirilmaydi (`is_voided`, `void_reason`, `voided_at`) — tarix saqlanadi [F]. Boshlang'ich/naqd to'lovni xato kiritilgan bo'lsa tuzatishning yagona yo'li — butun sotuvni bekor qilish [F].

### 7.8 Sotuvni bekor qilish

`POST /sales/:id/cancel` (faqat egasi, sabab 3–255 belgi) → `cancelSale` (`sales.service.ts:234-305`): tranzaksiyada shartli `updateMany(status ≠ CANCELLED → CANCELLED)`, ochiq havola tokeni va pasport rasmi yo'llari tozalanadi; **barcha** bekor qilinmagan to'lovlar void (`Sotuv bekor qilindi (<sabab>)`); mashina `STOCK` ga qaytadi; audit. Tranzaksiyadan keyin pasport fayllari diskdan o'chiriladi (`:302`). Bekor qilingan sotuv ro'yxatlarda qoladi (veb uni `remote.ts:92` da filtrlaydi), hisobotlarga kirmaydi [F].

### 7.9 Avvalgi (legacy) sotuv

`POST /sales/legacy` (faqat egasi: `sales.controller.ts:80-94`) → `createLegacySale` (`sales-legacy.ts:38-325`): mashina (`SOLD`, `created_at = sale_date`) + sotuv (`is_legacy`, `actual_down_payment = down_payment`) + jadval + to'langan oylar bitta tranzaksiyada.
- Tur avtomatik: `isPlan = down_payment < price` (`:80`); muddat `months || schedule.length`, 1–120.
- `resolveLegacySchedule`: summasi yozilmagan oylarga taqsimlanmagan qoldiq `splitEvenly` bilan; summasi 0 bo'lgan oylar tashlanadi; **yig'indi `price − down` ga teng bo'lishi shart emas** — shartnoma jami = boshlang'ich + jadval yig'indisi (`sales-schedule.ts:131-154`). `financed` = jadval yig'indisi sifatida saqlanadi (`sales-legacy.ts:190`), shuning uchun uchala klientda `total` bir xil chiqadi.
- Kelajakdagi oyni "to'langan" deb belgilab bo'lmaydi (`:115-122`); to'langan oylar `INSTALLMENT` to'lov bo'lib, `date = created_at = due_date` bilan yoziladi (`:266-289`); kvitansiyalar bitta `increment(N)` bilan band qilinadi (`:233-241`).
- Dublikat himoyasi: salon bo'yicha advisory lock, 2 daqiqa ichida aynan shu xaridor/sana/narx/raqam bo'lsa mavjudi qaytariladi (`:138-154`).
- Push yuborilmaydi; `created_by` yozilmaydi (actor uzatilmaydi — `sales.service.ts:390-403`) [F].
- Avvalgi mashinada "Mashina olingan narxi" yozuvi yaratilmaydi, `cars.price = car.price || sale.price` (`:164`) → backend `profit = null`; klientlar avvalgi sotuvlarni foydaga baribir qo'shmaydi (BL-13, Info).
- **Ikkinchi yo'l:** `POST /sales` da `is_legacy: true` (`create-sale.dto.ts:168`) — xodimga ham ochiq (BL-04). Veb shu yo'lni ham ishlatadi (`frontend/src/api/remote.ts:243`).

### 7.10 Kassa va hisobotlar (`reports.service.ts`, `clients.service.ts`)

Hammasi `loadSalesWithPaymentTotals` (2 ta raw SQL: sotuvlar+mashina va jadvallar; 1 ta to'lov yig'indisi `SUM(COALESCE(contract_amount, amount)) GROUP BY sale_id, kind`, `p.dealership_id` va `s.dealership_id` ikkalasi filtrlanadi) + `calculateSaleSummary` (`sale-summary.loader.ts:65-200`) [F].

| Endpoint | Formula | Qamrov | Dalil |
|---|---|---|---|
| `GET /reports/cash?date=` (egasi) | `street_money = Σ remaining`; `today.collected = Σ amount` (o'sha kungi void bo'lmagan barcha to'lovlar, DOWN/CASH/INSTALLMENT); `this_month.due = Σ amount` (shu oy jadval elementlari), `this_month.left = Σ left` (**kechikkanlar bundan chiqariladi** — ular `overdue` da); `overdue.total/count`; `months[]` — kelgusi oylar `Σ left`; `cars.in_stock`, `sold_this_month` (legacy'siz), `sold_total` (legacy bilan) | faqat **ACTIVE** sotuvlar | `reports.service.ts:36-159` |
| `GET /reports/today-payments?date=` (egasi) | o'sha kungi void bo'lmagan to'lovlar ro'yxati | barcha sotuvlar | `:164-201` |
| `GET /reports/month?month=&mode=plan|left` (egasi) | shu oy jadval elementlari; `left` rejimida `left > 0` | faqat **ACTIVE** | `:206-253` |
| `GET /reports/overdue` (xodim ham) | `overdue_amount > 0`, kun bo'yicha kamayish | ACTIVE | `:258-284` |
| `GET /clients` | har sotuv: `remaining`, `is_overdue`, `last_activity = max(to'lov sanasi) ?? sale_date` | ACTIVE + CLOSED | `clients.service.ts:34-74` |
| `GET /debtors` | kechikkanlar + bugun to'lov kuni (`due = today`, `left > 0`) | ACTIVE | `clients.service.ts:76-131` |

- `?date=` o'tmish sana berilsa, "bugun" shu sanaga almashadi, lekin to'lovlar **hozirgi** holatda olinadi (sanadan keyingi to'lovlar ham kiradi) — o'sha sanadagi kassa emas (BL-07).
- "Shu oy rejasi" faqat ACTIVE: oy ichida to'liq yopilgan shartnomaning shu oydagi bo'lagi `due` dan tushib qoladi; veb esa yopilganlarni ham qo'shadi (BL-03).

### 7.11 Foyda (mashina, oylik, yillik, sof)

| Qatlam | Nima hisoblanadi | Dalil |
|---|---|---|
| Backend | Faqat **mashina bo'yicha** `profit = sale.price − cost_total` (sotilgan va olingan narxi bor bo'lsa) — `GET /cars`, `/cars/:id` javobida. Oylik/yillik/sof foyda, umumiy xarajat yig'indisi — **endpoint yo'q** | `cars-format.ts:35-49`; `reports.controller.ts` (faqat cash/today/month/overdue) [F] |
| Veb | `ProfitPage`: legacy'siz sotuvlar, `inPeriod(sale_date, oy|yil|all)`; tannarxi ma'lum sotuvlar: `gross = Σ(price − cost)`; `net = knownRevenue − purchase − extra − Σ overheads(davr)` | `frontend/src/lib/costs.ts:68-114`; `pages/ProfitPage.tsx:41-94` [F] |
| Flutter | `summarizeProfit`: legacy'siz, davr bo'yicha, tannarxi ma'lum (`loaded && purchase > 0`); umumiy xarajatlar `ProfitCubit` da | `lib/features/costs/domain/logic/costs.dart:72-200`; `presentation/bloc/profit_cubit.dart:19-48` [F] |

Foyda **hisoblash usuli (accrual)**: shartnoma narxi sotuv sanasidagi davrga to'liq yoziladi, nasiyada tushum (to'lovlar) bilan aralashtirilmaydi (`cars-format.ts:28-34` izohi) [F]. Tannarxi kiritilmagan sotuv foydadan chiqariladi va alohida sanaladi.

### 7.12 Umumiy xarajat

`overheads` (sana, kategoriya ≤60, izoh ≤200, summa ≥1, Max yo'q): `GET`/`POST`/`DELETE` — butun controller `@OwnerOnly()` (`overheads.controller.ts:21-24`); ro'yxat sahifalanmaydi (`overheads.service.ts` `findMany` limitsiz); tahrirlash yo'q (o'chirib qayta qo'shish); hard delete, audit yo'q [F].

### 7.13 Filtr, qidiruv, saralash

| Ro'yxat | Filtr | Saralash | Dalil |
|---|---|---|---|
| `GET /cars` | `status` (validatsiyasiz — API-01), `q`: model/raqam (insensitive), normallashgan raqam, **son bo'lsa `year = Number(q)`** (SmallInt to'lishi — API-02) | `created_at desc, id desc` | `cars-format.ts:124-155`; `get-cars.dto.ts:16` |
| `GET /sales` | `status` (validatsiyasiz), `is_legacy`, `q` | `created_at desc, id desc` | `sales-format.ts:125-160`; `get-sales.dto.ts:16` |
| `GET /payments` | `from`, `to` (`IsCalendarDate`), faqat void bo'lmaganlar | `date desc, created_at desc, id desc` | `payments-format.ts:48-70`; `payments.service.ts:211-241` |
| Sahifalash | `page ≥ 1`, `1 ≤ limit ≤ 500` (default 50) | — | `common/dto/pagination.dto.ts:30-35`; jonli: `limit=100000` → 400 [F] |

### 7.14 Ruxsatlar (egasi / xodim)

Mexanizm: `JwtAuthGuard` + `@OwnerOnly()` → 403 `FORBIDDEN_FOR_STAFF` (`jwt-auth.guard.ts:17-39`); ba'zi yo'llarda qo'shimcha `@Roles('owner')` + `RolesGuard` (`roles.guard.ts:18-50`); xodim javobidan umumiy agregat kalitlarini olib tashlovchi global `StaffResponseInterceptor` (`staff.module.ts:14`, `staff-access.helper.ts:69-106`). Xodim tokeni har so'rovda bazadan qayta tekshiriladi (faol, PIN almashmagan, salon faol/obunasi bor) (`jwt.strategy.ts:113-160`) [F].

| Amal | Egasi | Xodim | Jonli |
|---|---|---|---|
| Mashina ko'rish/qo'shish/tahrir, xarajat qo'shish, sotuvchi pasporti | ✅ | ✅ | xodim `/cars` javobida `purchase_price, cost_total, profit` bor (v3 qarori S-4) [F] |
| Mashina o'chirish, xarajat o'chirish | ✅ | ❌ 403 | — |
| Sotuv yaratish, preview, ko'rish, pasport, hisobot matni, ochiq havola yaratish/bekor qilish | ✅ | ✅ | — |
| Avvalgi sotuv `POST /sales/legacy` | ✅ | ❌ 403 | **lekin `POST /sales` + `is_legacy:true` ✅** (BL-04) |
| Sotuvni bekor qilish, to'lovni void | ✅ | ❌ 403 | — |
| To'lov qabul, preview, ro'yxat, kvitansiya | ✅ | ✅ | — |
| Mijozlar, qarzdorlar, `/reports/overdue` | ✅ | ✅ | `s /debtors`, `s /reports/overdue` → 200 [F] |
| Kassa, bugungi to'lovlar, oy hisoboti | ✅ | ❌ | `s /reports/cash` → 403 [F] |
| Umumiy xarajat, sozlamalar, xodimlar | ✅ | ❌ | `s /overheads`, `/settings`, `/staff` → 403 [F] |
| Bildirishnomalar | ✅ | ✅ (auditoriya filtri `audienceWhere(forStaff)`) | `notifications.service.ts:65,110,120,148` |

Foydalanuvchi qarorlari bo'yicha: xodim soni cheklanmagan (`staff.service.ts` `create` da limit yo'q), egasi o'chira oladi (`DELETE /staff/:id`) — xato emas [F].

### 7.15 ARX-01 tekshiruvi: backend ↔ veb ↔ Flutter

**Xulosa: ARX-01 qisman tasdiqlandi.** Shartnoma darajasidagi formula (jadval, qarz, kamomad, FIFO, holat, kechikish) uch joyda **matematik ekvivalent** — oddiy, qo'lda jadvalli va avvalgi sotuvlar uchun natija bir xil. Farqlar **agregat/hisobot qatlamida** va chekka holatlarda. Foyda/sof foyda uch emas, **ikki joyda** (veb, Flutter) — backendda umuman yo'q.

| Jihat | Backend | Veb | Flutter | Natija |
|---|---|---|---|---|
| Oylik/oxirgi oy | `floor`, qoldiq oxiriga (`sale-summary.service.ts:83-85`) | bir xil (`installment.ts:16-25`) | bir xil, **lekin** `ratePercent` markup va `currency != 'USD'` + `remainder/months ≥ 1 000 000` da 1 000 ga yaxlitlash kodi bor; `SellCubit` default `currency = 'UZS'` (`installment.dart:27-56`; `sell_cubit.dart:35,78`) | Dollarda oyiga ≥ 1 mln bo'lmasa farq yo'q; bu faqat ko'rinish (server o'zi hisoblaydi) — Info (BL-11) |
| Shartnoma jami | qo'lda jadval bo'lsa `down + Σ jadval`, aks holda `down + max(0, price−down)` (qayta hisob) | `down + Σ customSchedule` yoki `down + financed` (saqlangan) (`installment.ts:82-83`) | `down + financed` (saqlangan) (`sale.dart:108`) | Saqlangan `financed` har doim shu qiymatga teng yoziladi (`sales-create.ts:214`, `sales-legacy.ts:190`) → teng [F]. Qo'lda SQL bilan `financed` buzilsa farq chiqadi [T] |
| To'lov turlari | faqat `down|installment|cash` | `down`, `cash`, qolgani → installment | enum | teng |
| Kamomad, FIFO, holat | `sale-summary.calc.ts:55-74`, `service.ts:180-232` | `installment.ts:105-137` | `installment.dart:136-181` | teng |
| Kamomad kechikishi | `today > sale_date` | bir xil | `isPlan && saleDay < now` | teng |
| `progress` | `paid/total`, chegarasiz | `[0,1]` ga qisiladi | `[0,1]` | faqat ko'rinish |
| Preview: kamomad `is_overdue` | `today > sale_date` | doim `true` | `downShortfallOverdue` | sotuv kunining o'zida farq (yorliq) — Info |
| "Bugun" | Asia/Tashkent | Asia/Tashkent | **qurilma zonasi** | BL-08 |
| Kassa "shu oy qolgan" | kechikkan elementlar **chiqariladi** (`reports.service.ts:103-108`) | **qo'shiladi** (`kassa.ts:132-137`) | [? 4-faza] | BL-02 |
| Kassa/oy hisoboti qamrovi | faqat ACTIVE | ACTIVE + CLOSED (`remote.ts:92` faqat cancelled'ni olib tashlaydi) | [? 4-faza] | BL-03 |
| Bugungi/oylik tushum | barcha void bo'lmagan to'lovlar (legacy ham) | `receivedByMonth` — berilgan barcha sotuvlar (`kassa.ts:64-75`) | naqd = `sale.price` sotuv sanasida, nasiya = to'lovlar; **legacy sotuvlar to'liq chiqariladi** (`reports_summary.dart:46-53`) | BL-09 |
| Foyda (mashina) | `price − cost_total`, `purchase > 0` | bir xil (`costs.ts:68-72`) | bir xil (`costs.dart:57,102`) | teng |
| Foyda (davr, sof) | **yo'q** | `ProfitPage.tsx:94` | `profit_cubit.dart` | BL-01 |

**Raqamli misollar (farqlar):**
- **BL-02:** faol sotuv, 2026-12-05 dagi 500 lik oy to'lanmagan, bugun 2026-12-20. Backend: `this_month = {due 500, left 0}`, `overdue.total 500`. Veb Kassa: `dueThisMonth 500`, `leftThisMonth 500` (o'z hisobi), `overdue 500` (server hisobotidan) → bir xil 500 ikki plitkada.
- **BL-03:** dekabrda 1 000 lik oy bo'lgan shartnoma 10-dekabrda muddatidan oldin to'liq yopildi (CLOSED). Backend `this_month.due` va `/reports/month?mode=plan` bu 1 000 ni ko'rsatmaydi; veb `dueThisMonth` uni qo'shadi → veb backenddan 1 000 ko'p. (Lokal bazada bunday holat yo'q — jonli: backend 3 441 / veb-ekvivalent 3 441 [F].)
- **BL-09:** avvalgi (legacy) nasiya sotuviga bugun 300 to'landi. Backend `today.collected` = 300; Flutter hisobot ekrani `todayAmount` = 0 (legacy chiqarilgan).
- **BL-08:** telefon zonasi UTC (masalan, sayohatda), Toshkentda 2026-12-03 02:00 = UTC 2026-12-02 21:00. Flutter "bugun" = 12-02 → 12-02 dagi oy `upcoming`; backend/veb uchun `overdue`.

**Muhim kuzatuv [F]:** `GET /sales` va `GET /sales/:id` har sotuvga backend `summary` (jadval, qarz, kechikish) ni qaytaradi (`sales.service.ts:184-192`, `sales-format.ts:118`; jonli: `item has summary: true`), lekin veb (`api/mappers.ts` — `summary` o'qilmaydi) va Flutter (`summary` kaliti grep bo'yicha 0) uni e'tiborsiz qoldiradi. Yagona manbaga o'tish uchun API tayyor.

---

## 8. Database

### 8.1 Jadvallar, kalitlar, indekslar

| Jadval | PK | FK (onDelete) | Unique | Indekslar | Soft delete / holat |
|---|---|---|---|---|---|
| `dealerships` | uuid | — | `phone` | — | `status` ACTIVE/BLOCKED, `is_active`, `paid_until` |
| `staff` | uuid | dealership **Cascade** | `phone` | `dealership_id` | `is_active`; o'chirish — hard |
| `refresh_tokens` | uuid | dealership Cascade, staff Cascade | `token_hash` | `dealership_id`, `staff_id` | `revoked_at` |
| `cars` | uuid | dealership Cascade | — | `(dealership_id, created_at)`, `(dealership_id, status, created_at)`, `(dealership_id, plate_normalized)` | `deleted_at` |
| `sales` | uuid | dealership Cascade, **car Restrict** | `public_token` | `(dealership_id, created_at)`, `(dealership_id, status)`, `(dealership_id, sale_date)`, `car_id` | `status` CANCELLED |
| `payments` | uuid | dealership Cascade, **sale Cascade** | — (`receipt_number`, `idempotency_key` unique emas) | `sale_id`, `(dealership_id, date)`, `receipt_number`, `(dealership_id, idempotency_key)` | `is_voided` |
| `sale_schedules` | uuid | sale Cascade | `(sale_id, number)` | `sale_id` (ortiqcha — unique prefiksi qoplaydi) | — |
| `car_expenses` | uuid | dealership Cascade, **car Cascade** | — | `car_id`, `dealership_id` | hard delete |
| `overheads` | uuid | dealership Cascade | — | `(dealership_id, date)` | hard delete |
| `car_photos` | uuid | dealership Cascade, car Cascade | — | `car_id`, `dealership_id` | hard delete |
| `device_tokens` | uuid | dealership Cascade, staff Cascade | `token` | `dealership_id`, `staff_id` | — |
| `notifications` | uuid | dealership Cascade | `dedupe_key` | `(dealership_id, sent_at)`, `(dealership_id, read_at)` | `read_at` |
| `audit_log` | uuid | dealership **Cascade** | — | `dealership_id` | — (o'qish endpointi yo'q) |

Dalil: `backend/prisma/schema.prisma:53-385`; `migrations/20261202140000_report_indexes/migration.sql`. **CHECK cheklovlari yo'q** (summa > 0, `down ≤ price`, `months` oralig'i) va `payments.dealership_id = sales.dealership_id` ni kafolatlovchi kompozit FK yo'q — yaxlitlik faqat ilovada (DB-03) [F: barcha migratsiyalarda `CHECK` 0 marta].

### 8.2 Migratsiyalar va triggerlar

- 24 migratsiya, oxirgisi `20261203100000_car_color_mileage`. Indeks migratsiyasi faqat indekslar (`20261202140000`) [F].
- **Ma'lumotni o'chiruvchi tarixiy migratsiya:** `20261102120000_drop_expenses_and_promise` — `DROP TABLE car_expenses` (keyin `20261109120000` da qayta yaratilgan). Yangi bazada zararsiz; eski (AvtoDiler) bazasiga qo'llansa o'sha paytdagi xarajatlar yo'qolgan bo'lardi [F] — tarix uchun qayd.
- `20261030130000_close_cash_sales`: `UPDATE sales SET status='CLOSED' WHERE type='CASH' AND status='ACTIVE'` — ma'lumot migratsiyasi [F].
- **Telefon triggeri** `avtohisob_phone_unique_across()` — `staff` va `dealerships` ga `BEFORE INSERT OR UPDATE OF phone`, boshqa jadvalda shu telefon bo'lsa `23505` (`20261202100000_staff_and_public_links/migration.sql:41-64`). Ilova xatoni `isCrossPhoneConflict` bilan 409 ga aylantiradi (`staff-access.helper.ts:47-50`). READ COMMITTED'da ikki parallel tranzaksiya (yangi xodim va yangi salon bir xil raqam bilan) bir-birining commit qilinmagan qatorini ko'rmaydi → ikkalasi o'tishi mumkin (DB-04, amalda juda kam) [T].
- Prisma sxemasi trigger haqida bilmaydi (`schema.prisma:103` izohida bor) — `prisma db push`/`migrate reset` bilan qayta yaratishda migratsiya SQL'i ishlatilsa saqlanadi, `db push` bilan **yo'qoladi** [T] (`package.json` da `prisma:push` bor — INV-04).

### 8.3 Tranzaksiyalar

| Amal | `$transaction` | Qo'shimcha himoya | Dalil |
|---|---|---|---|
| Sotuv yaratish | ✅ | shartli `car.updateMany(STOCK→SOLD)`, kvitansiya `increment` | `sales-create.ts:146-285` |
| Avvalgi sotuv | ✅ | `pg_advisory_xact_lock`, 2 daq dublikat oynasi | `sales-legacy.ts:135-322` |
| To'lov | ✅ | `SELECT … FOR UPDATE` (sales), qulf ostida qayta tekshiruv | `payments-create.ts:114-210` |
| Void | ✅ | `FOR UPDATE`, shartli `updateMany(isVoided=false)` | `payments.service.ts:148-197` |
| Sotuvni bekor qilish | ✅ | shartli `updateMany(status≠CANCELLED)` | `sales.service.ts:253-300` |
| Mashina yaratish/tahrir | ✅ (yozuv + audit) | dublikat raqam tekshiruvi tranzaksiyadan **tashqarida** | `cars.service.ts:181-233,339-353` |
| Mashina o'chirish | ✅ | `STOCK` tekshiruvi tranzaksiyadan **tashqarida**, `update/delete where id` | `cars.service.ts:365-397` (DB-06) |
| Xarajat qo'shish/o'chirish, umumiy xarajat | ❌ (bitta yozuv) | — | `cars-expenses.ts:99-139`; `overheads.service.ts` |
| Xodim CRUD, PIN, blok | ✅ | sessiya/qurilmalarni bekor qilish bilan birga | `staff.service.ts` |
| Admin: yaratish, obuna, parol | ✅ | obunada `FOR UPDATE` | `admin.service.ts:240-266,362-391,404-420` |
| Parol almashtirish | ✅ (massiv) | barcha egasi refresh tokenlari bekor | `auth.service.ts:467-476` |
| Refresh rotatsiya | ❌ | eski token `update(id)` — `revokedAt` sharti yo'q | `auth.service.ts:325-328` (DB-05) |
| Ochiq havola yaratish | ❌ | shartli `updateMany(publicToken=null)` → poygada ham bitta token | `public-links.service.ts:43-73` |

### 8.4 Poyga, dublikat, lost update

| Ssenariy | Holat | Dalil |
|---|---|---|
| Bir mashinani ikki marta sotish | **Yopilgan** (shartli UPDATE) | `sales-create.ts:148-173` [F] |
| Parallel to'lovlar qarzdan oshishi | **Yopilgan** (`FOR UPDATE` + qayta tekshiruv) | `payments-create.ts:118-152` [F] |
| Bir xil `Idempotency-Key` bilan parallel to'lov | **Yopilgan** qulf ostida; bazada unique yo'q, kalit 24 soatdan keyin qayta ishlatilsa yangi to'lov yaratiladi | `payments-create.ts:65-131`; `schema.prisma:266` (DB-01) |
| Kvitansiya raqami dublikati | `receipt_counter` atomik, salon qatori qulflanadi → amalda yagona; bazada unique yo'q (qo'lda SQL, salonni tiklash/ko'chirishda dublikat mumkin) | `sales-create.ts:244-249`; `schema.prisma:72,251,265` (DB-01) |
| Ikki marta void / bekor qilish | **Yopilgan** (shartli UPDATE) | `payments.service.ts:154-167`; `sales.service.ts:255-272` |
| Void va to'lov bir vaqtda | **Yopilgan** (ikkalasi bir sotuv qatorini qulflaydi) | `payments.service.ts:151` |
| Bekor qilish va to'lov bir vaqtda | Bekor qilish sotuv qatorini qulflamaydi, lekin to'lov qulf ostida `status` ni qayta o'qiydi; bekor qilish `UPDATE sales` qator qulfini kutadi → to'lov commit bo'lsa, bekor qilish uni ham void qiladi (`updateMany isVoided=false` keyin ishlaydi) [T: READ COMMITTED semantikasi bo'yicha xavfsiz] | `sales.service.ts:253-282` |
| Avvalgi sotuvni ikki marta yuborish | advisory lock + 2 daq oynasi | `sales-legacy.ts:138-154` |
| Mashina o'chirish va sotish bir vaqtda | Soft-delete yo'lida sotilgan mashina `deleted_at` olishi mumkin; hard-delete yo'lida FK `Restrict` → Prisma P2003 → **500** | `cars.service.ts:384-397` (DB-06) |
| Ombor raqami dublikati | tekshiruv tranzaksiyasiz, unique yo'q | `cars.service.ts:181-197` (DB-07) |
| Parallel refresh | ikkala so'rov ham yangi sessiya oladi | `auth.service.ts:300-336` (DB-05) |
| Telefon (salon ↔ xodim) | trigger, READ COMMITTED poygasi | DB-04 |
| Cron ustma-ust | `@Cron` ishga tushishlari bir-birini kutmaydi; `remindedOn` xotirada va qayta ishlashdan keyin yoziladi; bildirishnoma `dedupe_key` unique bilan himoyalangan, push esa `findUnique → send` oralig'ida takrorlanishi mumkin [T] | `notifications.service.ts:162-203`; `notifications-reminders.ts:167-190` |

### 8.5 Salonlar orasida ma'lumot sizishi (har servis)

| Servis | `dealershipId` filtri | Izoh |
|---|---|---|
| cars, car-photos, cars-expenses | ✅ har `findFirst/findMany/groupBy`; yozuvlar oldin `findCarOrThrow(dealershipId)` | `getExpensesForCars` — ikki tomonlama (`carExpense.dealershipId` + `car.dealershipId`) |
| sales, sales-passport, sales-legacy | ✅ | `cancelSale` mashinani `sale.carId` bo'yicha yangilaydi (sotuv avval tekshirilgan) |
| payments | ✅ | tranzaksiya ichidagi `findUniqueOrThrow({id})` — id oldin tenant bilan tekshirilgan |
| reports, clients, loader (raw SQL) | ✅ `p.dealership_id` **va** `s.dealership_id`; jadvallar `JOIN sales` orqali | parametrlar tagged-template (`$queryRaw\`…\``) — SQL injection yo'q [F] |
| overheads, settings, staff, notifications, public-links | ✅ (`findOwn`, `audienceWhere`) | — |
| devices | ⚠️ `removeDevice(token)` va `logout` dagi `deviceToken.deleteMany({token})` — tenantsiz; `register` `upsert({token})` boshqa salonga ko'chiradi | API-05 |
| admin | — (platforma darajasi, `AdminGuard`) | — |

**Xulosa [F]:** salonlar orasida ma'lumot o'qish yo'li topilmadi. Bazada RLS yo'q — himoya to'liq ilovaga bog'liq (yangi endpointda filtr unutilsa sizadi) [T].

### 8.6 N+1, hajm va o'sish

- Hisobotlar N+1'siz: 3 ta parallel SQL (`sale-summary.loader.ts:128-200`), lekin **har so'rovda salonning barcha ACTIVE sotuvlari xotirada** qayta hisoblanadi (izohlarda o'lchov: 3 750 sotuv / 51 000 to'lov ≈ 74–80 ms) [F]. Klientlar baribir hammasini yuklaydi (ARX-02).
- `GET /sales` sahifasi `include: payments` (void bo'lmaganlar) + `schedules` — sahifa ≤ 500 bilan chegaralangan [F].
- Cron: har salon uchun `sale.findMany({ include: { car, payments, schedules } })` (`notifications-reminders.ts:81-91`) va har kechikkan/bugungi sotuv uchun `findUnique` + `create` — salonlar ketma-ket (`notifications.service.ts:180-195`) → salon va qarzdorlar soniga chiziqli (DB-08, PERF — 5-faza).
- `overheads`, `/clients`, `/debtors`, `/reports/*` sahifalanmaydi [F].
- O'sishga yaroqlilik [T]: indekslar asosiy so'rovlarga mos; eng katta to'siq — "hamma narsani yuklab hisoblash" modeli (ARX-02) va hisobotlarning har safar to'liq qayta hisoblanishi (kesh yo'q, `CacheModule` ishlatilmaydi — INV-02).

### 8.7 Ma'lumot yo'qolishi xavfi

- `dealerships` o'chirilsa **hamma narsa** (sotuvlar, to'lovlar, audit_log ham) CASCADE bilan o'chadi. API'da salon o'chirish yo'q (admin faqat bloklaydi) [F], lekin `scripts/dealers.mjs` yoki qo'lda SQL [? 5-faza: CLI'da o'chirish buyrug'i bormi] (DB-02).
- `sales → payments` CASCADE: sotuv hech qayerda hard-delete qilinmaydi (faqat CANCELLED) [F] — API orqali xavf yo'q.
- `cars → car_expenses` CASCADE: faqat sotuv tarixi yo'q `STOCK` mashina hard-delete bo'ladi — kutilgan [F].
- Xodim o'chirilsa: sessiyalar va qurilmalar CASCADE; "kim kiritgan" ismi snapshot sifatida qoladi (FK yo'q) [F].
- Umumiy xarajat va mashina xarajati o'chirilishi audit qilinmaydi [F] (`cars-expenses.ts:120-139`, `overheads.service.ts` `remove`).

---

## 9. API Documentation

### 9.1 Global qatlam

| Qatlam | Holat | Dalil |
|---|---|---|
| Versiyalash | global prefiks `api/v1` (`/health`, `/api/docs` bundan tashqari) | `main.ts` (1-faza) |
| Body | JSON va urlencoded 10 MB | `main.ts:61-62` |
| `ValidationPipe` | `whitelist: true`, `forbidNonWhitelisted: false` (ortiqcha maydon jim tashlanadi), `enableImplicitConversion`; xato → 400 `VALIDATION_ERROR` | `main.ts:143-153`; `common/pipes/validation-exception.factory.ts` |
| `TransformInterceptor` | `{ success: true, message, data, error: null }`, javob `snake_case` ga | `common/interceptors/transform.interceptor.ts` |
| `HttpExceptionFilter` | `{ success: false, message, data: null, error: { code, details, retry_after?, request_id? }, errors }` (`errors` takror); Prisma `P2002→409`, `P2025→404`, qolgani 500 (log tozalangan) | `common/filters/http-exception.filter.ts:20-104`; `prisma-error.mapper.ts` (API-07) |
| `StaffResponseInterceptor` | global (`APP_INTERCEPTOR`), xodim javobidan `net_profit, gross_profit, total_profit, overheads_total…` kalitlarini rekursiv olib tashlaydi (ikkinchi himoya qatlami) | `staff.module.ts:14`; `staff-access.helper.ts:69-106` |
| Throttler | global `CustomThrottlerGuard` (env `THROTTLE_*`); `login` va admin login 10/daq; ochiq havola 20/daq | `app.module.ts:31-41,69-74`; `auth.controller.ts:52`; `admin.controller.ts:65`; `public-links.controller.ts:45` |
| Lockout | telefon+IP (5), IP (20), telefon bazada (15) → 15 daq → 1 soat → 24 soat; "ishonchli qurilma" (amaldagi refresh token) IP blokidan ozod; xotiradagi xaritalar (`phoneAttemptsMap`, `ipAttemptsMap`) | `auth/auth-lockout.ts:31-62`; `auth.service.ts:167-222` |
| Auth | Bearer JWT (`JwtStrategy`), har so'rovda bazadan: salon faol/bloklanmagan/obuna, parol versiyasi (`pv`), xodim holati | `common/strategies/jwt.strategy.ts:57-160` |
| Log/redaksiya | so'rov tanasi loglanmaydi; yo'ldagi > 64 belgili segmentlar `[redacted]`; JWT/Bearer/parol/pasport kalitlari yashiriladi | `common/helpers/log-redact.helper.ts:7-63` (API-06) |
| Cron | `@Cron('*/5 * * * *')` — salonning eslatma vaqti kelganda kuniga bir marta: kechikkan va bugungi to'lovlar bildirishnomasi + umumiy push; bloklangan/obunasi tugagan salonlar o'tkaziladi | `notifications.service.ts:162-203` |
| Sanitizatsiya | HTML/matn sanitizatsiyasi yo'q (JSON API, klient render qiladi) [? 3-faza: veb XSS] | — |
| Swagger | `/api/docs`, prod'da Basic auth | 1-faza |

### 9.2 Endpointlar

Auth ustuni: **P** — Public; **J** — JWT (egasi va xodim); **O** — `@OwnerOnly()` (xodimga 403 `FORBIDDEN_FOR_STAFF`); **A** — `AdminGuard`. "Tenant" — servisda `dealershipId` filtri. Barcha `:id` lar satr (UUID tekshirilmaydi; noto'g'ri id → 404, jonli `/sales/abc` → 404 [F]).

#### Auth (`auth.controller.ts`)
| Metod | URL | Maqsad | Auth | DTO / validatsiya | Javob | Xatolar | Baza |
|---|---|---|---|---|---|---|---|
| POST | `/auth/register` | Salon ro'yxatdan o'tishi | P | `RegisterDto` | sessiya | 403 `REGISTRATION_DISABLED` (prod, `ALLOW_REGISTRATION≠true`), 409 `PHONE_ALREADY_EXISTS` | dealership create (API-13) |
| POST | `/auth/login` | Egasi (parol) yoki xodim (PIN) kirishi, bir maydon | P, 10/daq | `LoginDto` (`phone`, `password`, ixtiyoriy `refresh_token`) | `id, name, phone, role, dealership_*, subscription, access_token, refresh_token, expires_in` (+xodimda `position`) | 401 `INVALID_CREDENTIALS`, 429 blok, 403 blok/obuna, 401 `STAFF_BLOCKED` | `last_login_at`, `failed_attempts`, refresh_tokens insert |
| POST | `/auth/refresh` | Token yangilash (rotatsiya) | P | `refresh_token` | yangi juftlik | 401 `TOKEN_EXPIRED`/`INVALID_TOKEN`, 403 blok | eski token revoke + yangisi (DB-05) |
| GET | `/auth/me` | Joriy foydalanuvchi | J | — | profil + obuna | 404 | read |
| POST | `/auth/logout` | Refresh va qurilma tokenini bekor qilish | J | `refresh_token?`, `device_token?` | message | — | revoke; device delete tenantsiz (API-05) |
| PUT | `/auth/change-password` | Parol/PIN almashtirish (xodim — o'z PIN'i) | J | `ChangePasswordDto` | message | 422 `INVALID_OLD_PASSWORD` | hash, `password_changed_at`, refresh revoke |

#### Mashinalar (`cars.controller.ts`, `car-photos.controller.ts`)
| Metod | URL | Maqsad | Auth | DTO / validatsiya | Javob / xatolar | Baza | Tenant |
|---|---|---|---|---|---|---|---|
| GET | `/cars` | Ro'yxat | J | `status?` (**validatsiyasiz**), `q?`, `page`, `limit ≤ 500` | sahifa, mashina + tannarx + faol sotuv; **500** (API-01/02) | cars + photos(id) + sales(take 1) + expenses groupBy | ✅ |
| GET | `/cars/:id` | Bitta mashina | J | — | 404 `CAR_NOT_FOUND` | read | ✅ |
| POST | `/cars` | Qo'shish | J | `CreateCarDto` (model, yil, raqam, `price?`, sotuvchi, rang ≤30, probeg 0…2 000 000) | 201; 409 `CAR_ALREADY_IN_STOCK`, 422 `INVALID_SELLER_PHONE` | car + audit (tx) | ✅ |
| PUT | `/cars/:id` | Tahrir | J | `UpdateCarDto` | 409 `CAR_ALREADY_SOLD` (sotilganda asosiy maydonlar) | car + audit (tx) | ✅ |
| DELETE | `/cars/:id` | O'chirish | O + `@Roles('owner')` | — | 409 `CANNOT_DELETE_SOLD_CAR` | soft/hard + audit (DB-06) | ✅ |
| GET | `/cars/:id/expenses` | Xarajatlar | J | — | ro'yxat | read | ✅ |
| GET | `/expenses?car_ids=a,b` | Ko'p mashina xarajati | J | ≤ 200 id | begona id jim tashlanadi | read | ✅✅ |
| POST | `/cars/:id/expenses` | Xarajat (shu jumladan "Mashina olingan narxi") | J | sana, sarlavha ≤80, summa ≥1 (Max yo'q) | 201 | insert | ✅ (BL-06, API-04) |
| DELETE | `/expenses/:expenseId` | Xarajat o'chirish | O | — | 404 `EXPENSE_NOT_FOUND` | hard delete, audit yo'q | ✅ |
| POST/GET | `/cars/:id/passport-photo`, `/passport-photo-back` | Sotuvchi pasporti rasmi | J | multipart `photo`, ≤ 8 MB, MIME tekshiruvi | rasm oqimi / 404 | disk (`storage/`) + car yo'li | ✅ |
| GET/POST/GET/DELETE | `/cars/:id/photos[/:photoId]` | Mashina galereyasi | J | multipart | — | car_photos + disk | ✅ (API-12: foydalanuvchi qarori bo'yicha UI'da rasm qo'shish yo'q — faqat backend) |

#### Sotuvlar (`sales.controller.ts`)
| Metod | URL | Maqsad | Auth | DTO / validatsiya | Javob / xatolar | Baza |
|---|---|---|---|---|---|---|
| GET | `/sales` | Ro'yxat + `summary` | J | `status?` (**validatsiyasiz** → 500), `is_legacy?`, `q?`, sahifa | sahifa | sales + car + payments + schedules |
| POST | `/sales/preview` | Jadval ko'rinishi | J | `CreateSaleDto` | `monthly/last/financed/total/schedule`; 400/422 | — |
| POST | `/sales/legacy` | Avvalgi sotuv (mashina+sotuv+to'lovlar) | O | `CreateLegacySaleDto` | 201; 422 (`INVALID_LEGACY_SALE_DATE`, `INVALID_MONTHS`, `SCHEDULE_LENGTH_MISMATCH`, `FUTURE_PAID_MONTH`, …) | tx (7.9) |
| POST | `/sales` | Yangi sotuv | J | `CreateSaleDto` (`type` faqat `IsString` — BL-05; `is_legacy` — BL-04; `note` cheksiz — API-04) | 201; 404 `CAR_NOT_FOUND`, 409 `CAR_ALREADY_SOLD`, 400 `INVALID_DOWN_PAYMENT`/`INVALID_MONTHS`, 422 sana/jadval | tx (7.3) |
| GET | `/sales/:id` | Sotuv + to'lovlar + summary | J | — | 404 `SALE_NOT_FOUND` | read |
| POST | `/sales/:id/cancel` | Bekor qilish | O + Roles | `reason` 3–255 | 409 `SALE_ALREADY_CANCELLED` | tx (7.8) |
| GET | `/sales/:id/report-text` | Ulashish matni | J | — | `{ text }` | read (dealership `include: true` — butun qator, faqat nomi ishlatiladi) |
| PUT | `/sales/:id/passport` | Xaridor pasporti | J | `UpdatePassportDto` | — | update |
| POST/GET | `/sales/:id/passport-photo[-back]` | Xaridor pasporti rasmi | J | multipart ≤ 8 MB | — | disk |
| POST | `/sales/migrate-passport`, `/sales/migrate-legacy` | Eski izohlarni ko'chirish | `MaintenanceGuard` (prod'da `ENABLE_MAINTENANCE_ENDPOINTS=true` bo'lmasa 404) + Roles owner | — | — | ommaviy update |

#### To'lovlar (`payments.controller.ts`)
| Metod | URL | Maqsad | Auth | DTO | Javob / xatolar | Baza |
|---|---|---|---|---|---|---|
| GET | `/sales/:id/payments` | Sotuv to'lovlari (void ham) | J | — | 404 | read |
| POST | `/sales/:id/payments/preview` | Taqsimot | J | `amount` | `[{label, amount, is_overdue, is_fully_covered}]`; 400 `INVALID_AMOUNT` | read |
| POST | `/sales/:id/payments` | To'lov qabul | J | `amount ≥1 ≤1e9`, `date` (kalendar), `method` cash/card/transfer, `note?` (cheksiz), `device_token?`; sarlavha `Idempotency-Key`, `X-Device-Token` | 201 `{payment, summary}`; 404, 409 `SALE_NOT_ACTIVE`, 422 `AMOUNT_EXCEEDS_REMAINING`/`FUTURE_PAYMENT_DATE`/`PAYMENT_BEFORE_SALE` | tx (7.6) |
| POST | `/payments/:id/void` | Bekor qilish | O + Roles | `reason` 3–200 | 404, 409 `PAYMENT_ALREADY_VOIDED`, 400 `CANNOT_VOID_INITIAL_PAYMENT` | tx (7.7) |
| GET | `/payments` | Salon to'lovlari (void'siz) | J | `from?`, `to?`, sahifa | sahifa | read |
| GET | `/payments/:id/receipt` | Kvitansiya | J | — | `received_by` = salon nomi (BL-14) | read |

#### Mijozlar, hisobotlar, sozlamalar, umumiy xarajat, xodimlar, bildirishnomalar, qurilmalar
| Metod | URL | Auth | Izoh |
|---|---|---|---|
| GET | `/clients`, `/debtors` | J | 7.10; sahifalanmaydi |
| GET | `/reports/cash?date=`, `/reports/today-payments?date=`, `/reports/month?month=&mode=` | O | `IsCalendarDate`/`IsCalendarMonth` (jonli: `2026-02-30`, `2026-13` → 400 [F]) |
| GET | `/reports/overdue` | J | — |
| GET / PUT | `/settings` | O (+Roles owner PUT) | salon nomi, buxgalter telefoni, `accountant_telegram_chat_id` (saqlanadi, **hech qayerda ishlatilmaydi**), eslatma yoqilgan/vaqti `HH:mm` |
| GET / POST / DELETE | `/overheads[/:id]` | O | 7.12 |
| GET / POST / PATCH / POST / DELETE | `/staff`, `/staff/:id`, `/staff/:id/reset-pin` | O | telefon butun tizimda yagona (409 `PHONE_ALREADY_EXISTS`); blokda sessiya + qurilmalar o'chadi; o'chirishda CASCADE |
| GET | `/notifications`, `/notifications/unread-count` | J | auditoriya filtri (egasi/xodim) |
| POST | `/notifications/:id/read`, `/notifications/read-all` | J | `findFirst({id, dealershipId, audience})` keyin `update({id})` |
| POST | `/devices` | J | `upsert({token})` — `dealership_id`, `staff_id` qayta yoziladi (API-05) |
| DELETE | `/devices/:token` | `OptionalJwtAuthGuard` (amalda P) | tenantsiz `deleteMany({token})` (API-05) |
| GET | `/health` | P | tashqaridan faqat `{status}`, ichkaridan (localhost/xususiy tarmoq/`X-Health-Token`) baza, xotira, disk, baza hajmi (`health.controller.ts:67-97`; jonli `X-Forwarded-For` bilan tekshirildi [F]) |

### 9.3 Admin API (`modules/admin`)

`AdminGuard` (`admin.guard.ts:30-56`): admin sozlanmagan yoki IP `ADMIN_ALLOWED_IPS` da yo'q → **404** (yo'l yo'qdek); token yo'q/yaroqsiz/diler tokeni → 401 `ADMIN_UNAUTHORIZED`. Token: alohida kalit (`ADMIN_JWT_SECRET` ≥ 32, diler kalitlaridan farqli), `aud: avtohisob-admin`, `typ: admin`, 12 soat, refresh yo'q (`admin-config.ts:19-52`, `admin-auth.service.ts:48-114`). Login: 10/daq, IP bo'yicha 5 xato, bcrypt har doim (vaqt bo'yicha farq yo'q).

| Metod | URL | Maqsad | DTO | Baza |
|---|---|---|---|---|
| POST | `/admin/auth/login` | Kirish | login, parol | xotira (urinishlar) |
| GET | `/admin/dealerships` | Salonlar (sanoq bilan) | qidiruv/filtr | dealerships + `_count` |
| POST | `/admin/dealerships` | Salon + egasi | nom, egasi ismi, telefon, parol, oylar, narx | tx: create + audit; telefon ikki jadvalda tekshiriladi |
| PATCH | `/admin/dealerships/:id` | Nom/holat/blok/`paid_until` | `AdminUpdateDealershipDto` | tx + audit (`ADMIN_BLOCK`/`UNBLOCK`/`PAID_UNTIL`) |
| POST | `/admin/dealerships/:id/subscription` | Obunani uzaytirish | oylar, narx | tx, `FOR UPDATE`, audit |
| POST | `/admin/dealerships/:id/reset-password` | Egasi parolini tiklash | parol | tx: hash, `password_changed_at`, egasi refresh tokenlari bekor, audit |
| GET | `/admin/stats` | Umumiy statistika | — | agregatlar |

**Salon o'chirish endpointi yo'q** — CASCADE xavfi API orqali yo'q [F]. Admin harakatlari salonning `audit_log` iga yoziladi (`actor` bilan) [F].

### 9.4 Ochiq havola (`modules/public-links`)

- `POST /sales/:id/public-link` (J, **xodim ham**) — mavjud tokenni qaytaradi yoki `randomBytes(32).base64url` (43 belgi) yaratadi; bekor qilingan sotuvga 409 `SALE_CANCELLED` (`public-links.service.ts:43-73`, `public-sale.format.ts`).
- `DELETE /sales/:id/public-link` (J, xodim ham) — token `null` (`:75-83`).
- `GET /public/sales/:token` (P, 20/daq/IP) — format `^[A-Za-z0-9_-]{32,64}$` bo'lmasa bazaga so'ralmaydi; sotuv bekor qilingan, salon nofaol/bloklangan/obunasi tugagan bo'lsa 404 (`:85-112`). Javob — **oq ro'yxat**: salon nomi, xaridorning faqat ismi, mashina modeli/yili, sana, narx, boshlang'ich, jadval (summa/to'langan/qoldiq/holat), jami to'langan, qoldiq, keyingi to'lov, kechikish, `updated_at`. Pasport, telefon, to'lovlar tarixi, ichki id'lar, tannarx/foyda **chiqmaydi** [F]. Jonli: noto'g'ri va 43 belgili soxta token → 404 [F].
- Tokenning muddati yo'q; yopilgan (CLOSED) shartnoma havolasi ishlashda davom etadi [F] (siyosat masalasi).
- Token URL yo'lida — log redaksiyasi 64 belgidan uzunlarni yashiradi, 43 belgili token **logga tushadi** (API-06).

### 9.5 Xavfli yoki nomuvofiq endpointlar (qisqa)

1. `GET /cars|/sales?status=<noma'lum>` → 500; `GET /cars?q=<≥32768 son>` → 500 [F jonli] (API-01, API-02).
2. `POST /sales` `is_legacy` — `OwnerOnly` cheklovini chetlab o'tish (BL-04); `type` enum emas (BL-05).
3. `DELETE /devices/:token` — autentifikatsiyasiz o'chirish (API-05).
4. Ikki xil ruxsat mexanizmi: `@OwnerOnly` va `@Roles('owner')` (eski `ADMIN` rolli dilerda `Roles` 403 `ACCESS_DENIED` beradi, `OwnerOnly` esa o'tkazadi — `jwt.strategy.ts:96-103`, `roles.guard.ts:37-48`) — Info (API-09).
5. Push "owners" deb nomlangan ro'yxatlar xodim qurilmalarini ham oladi (`payments-push.ts:161-165`; `sales-create.ts:301-305`) — Info (API-11).

---

## 6. Feature Inventory — backend qismi

Holat: ✅ to'liq va tekshirilgan (kod + jonli GET yoki chuqur o'qish) · 🟡 qisman tekshirilgan · 🟠 qisman amalga oshirilgan · 🔵 faqat backend · ⚪ mock/hardcode · ❌ yo'q · 🔴 buzilgan yoki buzilishi mumkin.

| # | Funksiya | Maqsad | Fayllar | Endpointlar | Jadvallar | Validatsiya / xatolar | Holat |
|---|---|---|---|---|---|---|---|
| 1 | Egasi login | Telefon+parol, lockout, ishonchli qurilma | `auth.service.ts:167-293`, `auth-lockout.ts` | `POST /auth/login` | dealerships, refresh_tokens | 401/403/429 | ✅ (jonli login) |
| 2 | Xodim login | Telefon+PIN, salon holati | `staff-auth.ts` | `POST /auth/login` | staff, refresh_tokens | `STAFF_BLOCKED` | ✅ (jonli) |
| 3 | Refresh / logout | Rotatsiya, bekor qilish | `auth.service.ts:295-413` | `/auth/refresh`, `/auth/logout` | refresh_tokens, device_tokens | — | 🟡 (DB-05) |
| 4 | Parol/PIN almashtirish | Eski sessiyalarni yopish (`pv`) | `auth.service.ts:415-490`, `auth-tokens.ts` | `PUT /auth/change-password` | dealerships/staff | 422 | 🟡 |
| 5 | Ro'yxatdan o'tish | Prod'da o'chiq | `auth.service.ts:105-165` | `POST /auth/register` | dealerships | 403 | 🟡 (API-13) |
| 6 | Salon holati / obuna tekshiruvi | Blok, `paid_until` | `dealership-access.ts`, `jwt.strategy.ts` | har so'rov | dealerships | 403 | ✅ |
| 7 | Mashina CRUD | Ombor | `cars.service.ts`, `cars-format.ts` | `/cars…` | cars, audit_log | 409/422/404; **500** (API-01/02) | 🔴 (filtrda 500) |
| 8 | Sotuvchi pasporti rasmi | Maxfiy disk | `passport-storage.service.ts` | `/cars/:id/passport-photo*` | cars | 8 MB, MIME | 🟡 |
| 9 | Mashina galereyasi | Rasmlar | `car-photos.*` | `/cars/:id/photos*` | car_photos | — | 🔵 (UI'da qo'shish yo'q — foydalanuvchi qarori; Flutter'da widget bor [? 4-faza]) |
| 10 | Mashina xarajati | Tannarx asosi | `cars-expenses.ts` | `/cars/:id/expenses`, `/expenses` | car_expenses | Max yo'q | 🟠 (BL-06) |
| 11 | Mashina tannarxi/foydasi | Individual foyda | `cars-format.ts:35-49` | `/cars` | car_expenses | — | ✅ |
| 12 | Naqd sotuv | Darhol CLOSED | `sales-create.ts` | `POST /sales` | sales, payments, cars | `type` (BL-05) | 🟡 |
| 13 | Nasiya sotuv | Jadval, kamomad | `sales-create.ts`, `sales-schedule.ts` | `POST /sales`, `/sales/preview` | sales, sale_schedules, payments | 400/422 | ✅ (kod) |
| 14 | Qo'lda jadval | Notekis oylar | `sales-schedule.ts:80-123` | `POST /sales` | sale_schedules | yig'indi, sanalar | ✅ (kod) |
| 15 | Avvalgi sotuv | Daftardan ko'chirish | `sales-legacy.ts` | `POST /sales/legacy` (+ `POST /sales is_legacy`) | cars, sales, schedules, payments | 422 | 🟠 (BL-04) |
| 16 | Sotuv ro'yxati/kartasi + summary | Qarz holati | `sales.service.ts:157-229` | `/sales`, `/sales/:id` | — | **500** `status` | 🔴 (API-01) |
| 17 | Sotuvni bekor qilish | To'lovlarni void, mashina omborga | `sales.service.ts:234-305` | `POST /sales/:id/cancel` | sales, payments, cars | 409 | ✅ (kod) |
| 18 | Xaridor pasporti (matn, rasm) | Shartnoma | `sales-passport.ts` | `/sales/:id/passport*` | sales | — | 🟡 |
| 19 | Sotuv hisobot matni | Ulashish | `format.helper.ts:149-188` | `/sales/:id/report-text` | — | — | 🟡 |
| 20 | Eski izohlarni ko'chirish | Bir martalik | `sales-migrations.ts` | `/sales/migrate-*` | sales | prod'da 404 | 🔵 (texnik) |
| 21 | To'lov qabul | Idempotent, FIFO | `payments-create.ts` | `POST /sales/:id/payments` | payments, sales, dealerships | 409/422 | ✅ (kod) |
| 22 | To'lov taqsimoti preview | — | `sale-summary.service.ts:282-342` | `/payments/preview` | — | — | ✅ |
| 23 | To'lov void | Tarix bilan | `payments.service.ts:117-209` | `POST /payments/:id/void` | payments, sales | 400/409 | ✅ (kod) |
| 24 | Kvitansiya | `KVT-000123` | `payments-format.ts:98-116` | `/payments/:id/receipt` | payments | — | 🟡 (BL-14) |
| 25 | To'lovlar ro'yxati | Davr bo'yicha | `payments.service.ts:211-241` | `GET /payments` | payments | sana | ✅ (jonli) |
| 26 | Mijozlar / qarzdorlar | Ro'yxat, kechikish | `clients.service.ts` | `/clients`, `/debtors` | — | — | ✅ (jonli moslik) |
| 27 | Kassa hisoboti | Ko'chadagi pul, shu oy | `reports.service.ts:36-159` | `/reports/cash` | — | — | 🟡 (BL-02/03/07) |
| 28 | Oy / bugungi / kechikkan hisobot | — | `reports.service.ts:164-284` | `/reports/*` | — | — | 🟡 |
| 29 | Davr bo'yicha foyda, sof foyda | Oylik/yillik | — | — | — | — | ❌ backendda (faqat klientda — BL-01) |
| 30 | Umumiy xarajatlar | Ijara, oylik… | `overheads.*` | `/overheads` | overheads | Max yo'q | 🟡 |
| 31 | Sozlamalar | Eslatma vaqti | `settings.*` | `/settings` | dealerships | `HH:mm` | 🟡 |
| 32 | Buxgalterga Telegram | — | faqat `settings.service.ts` | — | `accountant_telegram_chat_id` | — | ⚪ (saqlanadi, ishlatilmaydi) |
| 33 | Xodimlar | CRUD, PIN, blok, o'chirish | `staff.service.ts` | `/staff…` | staff, refresh_tokens, device_tokens | 409 | ✅ (kod; jonli 403 xodimga) |
| 34 | Xodimdan agregatlarni yashirish | Ikkinchi qatlam | `staff-response.interceptor.ts` | global | — | — | ✅ |
| 35 | Bildirishnomalar | Ro'yxat, o'qildi | `notifications.service.ts` | `/notifications…` | notifications | — | ✅ (jonli GET) |
| 36 | Kunlik eslatma cron | Kechikkan/bugungi | `notifications-reminders.ts` | — | notifications | dedupe | 🟡 (DB-08) |
| 37 | Login bloki haqida xabar | Egasiga push | `notifications.service.ts:224-240` | — | notifications | dedupe | 🟡 |
| 38 | Push (FCM) | Sotuv/to'lov/void/eslatma | `firebase.service.ts`, `*-push.ts` | — | device_tokens | konfiguratsiyasiz o'chiq | 🟡 (Firebase sozlanmagan — 1-faza) |
| 39 | Qurilma ro'yxatga olish | FCM token | `devices.*` | `/devices` | device_tokens | — | 🟠 (API-05) |
| 40 | Ochiq qarz havolasi | Mijozga | `public-links.*` | `/sales/:id/public-link`, `/public/sales/:token` | sales | 404 | ✅ (jonli 404) |
| 41 | Admin panel API | Salon/obuna | `admin.*` | `/admin/*` | dealerships, audit_log | 401/404 | 🟡 [? 3-faza UI bilan] |
| 42 | Audit jurnali | Yozish | ko'p servislar | — (o'qish yo'q) | audit_log | — | 🟠 (faqat yoziladi) |
| 43 | Health | Monitoring | `health.controller.ts` | `/health` | — | ichki/tashqi | ✅ (jonli) |
| 44 | Valyuta/kurs, foiz | — | sxema | — | `currency`, `exchange_rate`, `rate_percent`, `contract_amount` | — | ⚪ (hardcode USD/1/0 — foydalanuvchi qarori) |

### Muhim oqimlar (controller → servis → baza → javob)

- **Sotuv yaratish:** 7.3 (`sales.controller.ts:96` → `sales-create.ts:107-293` → cars UPDATE, sales/sale_schedules/payments/dealerships/audit_log INSERT/UPDATE bitta tx → push (tx tashqarisida) → `getSaleById` → `TransformInterceptor`).
- **To'lov qabul:** 7.6 (`payments.controller.ts:64` → `payments-create.ts:34-254` → sales `FOR UPDATE`, dealerships, payments, sales(CLOSED), audit_log → push → `{payment, summary}`).
- **Void:** 7.7 (`payments.controller.ts:96` → `payments.service.ts:117` → tx → push → `{message}`).
- **Sotuvni bekor qilish:** 7.8 (`sales.controller.ts:120` → `sales.service.ts:234` → tx → disk fayllar → `{message}`).
- **Xodim o'chirish:** `DELETE /staff/:id` (O) → `StaffService.remove` (`staff.service.ts`): `findOwn(dealershipId,id)` → tx: `staff.delete` (refresh_tokens, device_tokens CASCADE) + audit → xotiradagi login urinishlari tozalanadi → `{deleted: true}`. Keyingi so'rovda o'chirilgan xodim tokeni `JwtStrategy.validateStaff` da 401 `DEALERSHIP_NOT_FOUND` (`jwt.strategy.ts:122-131`) [F].
- **Login → refresh:** `POST /auth/login` → xotira bloklari → dealership topilmasa staff → bazada atomik urinish band qilish → bcrypt → `last_login_at` → `issueSession` (access + refresh, refresh xeshi bazaga, 30 kun) (`auth.service.ts:167-293`, `auth-tokens.ts:63-89`). `POST /auth/refresh` → JWT tekshiruvi → xesh bo'yicha topish → xodim bo'lsa `refreshStaffSession` → salon holati → eski token revoke → yangi juftlik (`auth.service.ts:295-355`).

---

## 2-faza topilmalari

| ID | Severity | Tavsif | Fayl:qator | Dalil | Ta'sir | Tavsiya | Prioritet |
|---|---|---|---|---|---|---|---|
| BL-01 | **High** | Davr bo'yicha foyda, sof foyda va kassa ko'rsatkichlari backendda yo'q yoki klient o'zi qayta hisoblaydi; API qaytaradigan `summary` ikkala klientda e'tiborsiz. ARX-01 qisman tasdiqlandi (shartnoma formulasi ekvivalent, agregatlar farqli) | `reports.controller.ts` (foyda endpointi yo'q); `frontend/src/pages/ProfitPage.tsx:41-94`; `lib/features/costs/domain/logic/costs.dart:72-200`; `sales.service.ts:184-192`; `frontend/src/api/mappers.ts` | [F] kod; jonli `GET /sales` da `summary: true` | Bitta qoidani o'zgartirish 3 joyni talab qiladi; BL-02/03/09 kabi farqlar allaqachon paydo bo'lgan; egasi veb va telefonda turli raqam ko'rishi mumkin | Backendda `GET /reports/profit?period=` (gross, net, overheads, unknown count) va klientlarda `summary` dan foydalanish; o'tishda umumiy JSON test vektorlari | P1 |
| BL-02 | Medium | Kassa "shu oy qolgan": backend kechikkanlarni chiqaradi, veb qo'shadi → bir summa ikki plitkada | `reports.service.ts:103-108`; `frontend/src/lib/kassa.ts:132-137,173-177` | [F] kod; raqamli misol 7.15 | Egasi qarzni ortiqcha ko'radi | Bitta ta'rif (TZ: kechikkan faqat "Kechikkan" da) — server qiymatidan foydalanish | P2 |
| BL-03 | Medium | Oy rejasi/kassa faqat ACTIVE sotuvlar; yopilgan shartnomaning shu oydagi bo'lagi tushib qoladi; veb CLOSED'ni qo'shadi | `reports.service.ts:52,214-218`; `frontend/src/api/remote.ts:92` | [F] | "Shu oy kutilgan tushum" oy ichida kamayib boradi, veb ≠ backend | `ACTIVE + CLOSED` ni hisobga olish yoki ta'rifni hujjatlash va klientni moslash | P2 |
| BL-04 | Medium | Xodim `POST /sales` ga `is_legacy: true` yuborib OwnerOnly `POST /sales/legacy` cheklovini chetlab o'tadi; legacy sotuv push'siz, foyda va "shu oy sotilgan" dan tashqarida | `sales.controller.ts:80-107`; `create-sale.dto.ts:168`; `sales-create.ts:117-119,288-290`; veb `remote.ts:243` | [F] kod | Egasiga bildirilmaydigan, hisobotdan yashiringan sotuv yaratish mumkin | `is_legacy` ni xodim uchun rad etish (yoki faqat `/sales/legacy` orqali) | P2 |
| BL-05 | Medium | `CreateSaleDto.type` faqat `@IsString()`; `'plan'` dan boshqa har qanday qiymat (`'PLAN'`) naqd sotuv bo'lib CLOSED va to'liq CASH to'lov bilan saqlanadi | `create-sale.dto.ts:82-83`; `sales-schedule.ts:29` | [F] kod | Noto'g'ri klient/integratsiya nasiyani "to'langan naqd" qilib yozadi — qarz yo'qoladi | `@IsIn(['cash','plan'])` | P2 |
| BL-06 | Medium | Tannarx "sehrli sarlavhali" xarajat; klientlarda "eskisini o'chir + yangisini qo'sh" atomik emas; xodim cheksiz qo'sha oladi, o'chira olmaydi; sotilgan mashinaga ham. ARX-04 tasdiqlandi | `staff-access.helper.ts:53-60`; `cars-expenses.ts:99-118`; `costs_usecases.dart:75-93`; `CarFormPage.tsx:136` | [F] | Ikkinchi so'rov uzilsa foyda `null`; ikkita yozuv — tannarx 2×; foyda buziladi | `PUT /cars/:id/purchase-price` (bitta tx, yagona yozuv) yoki `cars.purchase_price` ustuni / `kind` enum | P2 |
| BL-07 | Low | `/reports/cash?date=` o'tmish sanada "bugun"ni almashtiradi, lekin to'lovlar hozirgi holatda | `reports.service.ts:36-52,85-90` | [F] | O'tmish kassasi noto'g'ri (sanadan keyingi to'lovlar kiradi) | `date` ni faqat bugun uchun qoldirish yoki to'lovlarni `date ≤ queryDate` bilan cheklash | P3 |
| BL-08 | Low | Flutter "bugun" qurilma zonasida | `lib/core/utils/dates.dart:3-5`; `installment.dart:110` | [F] | Boshqa zonadagi telefonda kechikish/bugungi to'lov boshqacha | `Asia/Tashkent` (`timezone` paketi allaqachon bor) | P3 |
| BL-09 | Low | Flutter hisobot tushumi legacy sotuvlarning keyingi to'lovlarini chiqaradi; backend `today.collected` qo'shadi | `reports_summary.dart:46-53`; `reports.service.ts:53-57` | [F] | "Bugun tushgan" telefonda kam | Ta'rifni yagona qilish | P3 |
| BL-10 | Low | Jadval sanalari clamp qilingan birinchi sanadan: 31-sana sotuvi → keyingi barcha oylar 28-sanada | `sale-summary.service.ts:108-115` (uch joyda bir xil) | [F] Misol A | Mijoz bilan kelishilgan kundan oldin "kechikdi" emas, lekin sana kutilganidan ertaroq | Har oyni `sale_date` kuni asosida clamp qilish (o'zgarish uch joyda!) yoki hujjatlash | P3 |
| BL-11 | Info | `currency`/`exchange_rate`/`rate_percent`/`contract_amount` — o'lik maydonlar; Flutter `calculatePlan` da markup va `UZS` yaxlitlash kodi, `SellCubit` default `'UZS'` | `schema.prisma:207,211,248-250`; `installment.dart:27-56`; `sell_cubit.dart:35` | [F] | Chalkashlik; kelajakda noto'g'ri yaxlitlash xavfi | Foydalanuvchi qaroriga mos tozalash (dollar) | P3 |
| BL-12 | Info | `progress` backendda chegarasiz, preview'da kamomad `is_overdue` uch joyda boshqacha | `sale-summary.service.ts:262,315`; `installment.ts:150,170` | [F] | Faqat ko'rinish | Bir xillashtirish | P3 |
| BL-13 | Info | Avvalgi mashinada tannarx yozuvi yo'q, `cars.price = sale.price` | `sales-legacy.ts:164` | [F] | Avvalgi sotuv foydasi `null` (klientlar baribir qo'shmaydi) | Hujjatlash | P3 |
| BL-14 | Low | Kvitansiyada `received_by` = salon nomi, xodim qabul qilgan bo'lsa ham | `payments-format.ts:113` | [F] | Javobgarlik noaniq | `created_by_name` dan foydalanish | P3 |
| BL-15 | Low | Oddiy sotuvda sana pastki chegarasi yo'q (1900); to'lov sanasi sotuvdan keyingi istalgan o'tgan sana | `sales-create.ts:67-78`; `payments-format.ts:15-45` | [F] | Orqa sana bilan yozish (audit bor) | Masalan, oddiy sotuv ≥ bugun − 31 kun; eskisi — faqat legacy | P3 |
| DB-01 | Low | `payments(dealership_id, idempotency_key)` va `receipt_number` unique emas; himoya ilovadagi qulf va hisoblagichga bog'liq | `schema.prisma:251-252,265-266`; `payments-create.ts:65-131` | [F] | Qo'lda SQL/tiklash/ko'chirishda dublikat kvitansiya; kalit 24 soatdan keyin qayta ishlatilsa ikkinchi to'lov | Partial unique `(dealership_id, idempotency_key) WHERE idempotency_key IS NOT NULL`, unique `(dealership_id, receipt_number)` | P2 |
| DB-02 | Medium | `dealerships` o'chirilsa barcha moliyaviy tarix va `audit_log` CASCADE bilan o'chadi | `schema.prisma:121,139,173,225,260,331,347,365` | [F] | Qo'lda SQL/CLI xatosi — salon tarixi qaytarilmas yo'qoladi (zaxiradan tashqari) | `audit_log`, `payments`, `sales` uchun `Restrict`; salon "o'chirish" faqat soft | P2 |
| DB-03 | Low | CHECK cheklovlari va tenant kompozit FK yo'q | barcha migratsiyalar | [F] grep `CHECK` = 0 | Qo'lda SQL/xato kod salbiy summa yoki boshqa salon sotuviga to'lov yozishi mumkin | `CHECK (amount > 0)`, `(sale_id, dealership_id)` kompozit FK | P3 |
| DB-04 | Low | Telefon triggeri poygaga chidamsiz (READ COMMITTED) | `20261202100000_staff_and_public_links/migration.sql:41-64` | [T] | Juda kam: bir raqam ham egasi, ham xodim | `pg_advisory_xact_lock(hashtext(phone))` triggerda yoki umumiy `phones` jadvali | P3 |
| DB-05 | Low | Refresh rotatsiyasi shartsiz; qayta ishlatishni aniqlash yo'q | `auth.service.ts:300-336` | [F] | Parallel refresh — 2 sessiya; o'g'irlangan token ishlatilsa asl sessiya bilan birga yashaydi | `updateMany({id, revokedAt: null})` count=1 sharti; reuse'da butun oilani bekor qilish | P3 |
| DB-06 | Low | Mashina o'chirishda holat tekshiruvi tranzaksiyadan tashqarida | `cars.service.ts:365-397` | [F] | Kam ehtimol: sotilgan mashina `deleted_at` oladi yoki 500 (P2003) | Shartli `updateMany/deleteMany({id, status:'STOCK'})` | P3 |
| DB-07 | Low | Ombor raqami dublikati uchun bazaviy cheklov yo'q | `cars.service.ts:181-197` | [F] | Parallel qo'shishda bir raqamli ikki mashina | Partial unique index `(dealership_id, plate_normalized) WHERE status='STOCK' AND deleted_at IS NULL` (maxsus raqamlardan tashqari) | P3 |
| DB-08 | Low | Cron har salon uchun barcha faol sotuvlarni to'lovlari bilan yuklaydi, har qarzdorga 2 so'rov, salonlar ketma-ket; ustma-ust ishga tushish himoyasi yo'q | `notifications-reminders.ts:81-91,160-236`; `notifications.service.ts:162-203` | [F] | Salonlar ko'paysa 5 daqiqalik oynadan oshadi; push takrorlanishi mumkin | `loadSalesWithPaymentTotals` dan foydalanish, `createMany skipDuplicates`, "running" bayrog'i | P2 (o'sishdan oldin) |
| DB-09 | Info | `audit_log` faqat yoziladi (o'qish endpointi yo'q); xarajat/umumiy xarajat o'chirish audit qilinmaydi | `cars-expenses.ts:120-139`; `overheads.service.ts` | [F] | Tergovda ma'lumot yetishmaydi | Audit qo'shish, admin uchun ko'rish | P3 |
| API-01 | Medium | `status` query validatsiyasiz → noto'g'ri qiymatda 500 | `cars/dto/get-cars.dto.ts:16`; `sales/dto/get-sales.dto.ts:16`; `cars-format.ts:133-135`; `sales-format.ts:133-134` | [F] jonli: `/cars?status=foo`, `/sales?status=foo` → 500 | Monitoringda shovqin; klient xatoni tushunmaydi | `@IsIn([...])` | P2 |
| API-02 | Medium | Mashina qidiruvida son `year = Number(q)` SmallInt'dan oshsa 500 | `cars-format.ts:147-150`; `schema.prisma:151` | [F] jonli: `/cars?q=40000`, `/cars?q=99999999999` → 500 | Telefon/pasport raqami bilan qidirish 500 beradi | Faqat `1900 ≤ n ≤ 2100` bo'lsa yil sharti | P2 |
| API-03 | Low | Prisma xato mapper faqat P2002/P2025 | `common/filters/prisma-error.mapper.ts` | [F] | P2003, overflow, raw so'rov xatolari 500 | P2003→409, P2020/22003→400 | P3 |
| API-04 | Low | Uzunlik/summa chegaralari yo'q: sotuv va to'lov `note`, `device_token`; xarajat/umumiy xarajat `amount` Max yo'q | `create-sale.dto.ts:141`; `create-payment.dto.ts:41`; `create-expense.dto.ts:19-21`; `create-overhead.dto.ts:35-37` | [F] | 10 MB izoh; 2^53 dan katta summa aniqligini yo'qotadi, 9.2e18 dan katta → 500 | `@MaxLength`, `@IsMoney` | P3 |
| API-05 | Low | Qurilma tokeni: `DELETE /devices/:token` autentifikatsiyasiz va tenantsiz; `POST /devices` upsert tokenni boshqa salonga ko'chiradi; logout ham tenantsiz | `devices.controller.ts:52-63`; `devices.service.ts:21-60`; `auth.service.ts:404-410` | [F] | FCM token maxfiy bo'lgani uchun past; bilgan odam push'ni o'chira/o'g'irlay oladi | O'chirishda JWT + `dealershipId` sharti | P3 |
| API-06 | Low | Ochiq havola tokeni (43 belgi) log yo'lida redaksiya qilinmaydi | `log-redact.helper.ts:29-35`; `public-links.controller.ts:46` | [F] | Loglarni o'qigan odam mijoz qarz sahifasini ochadi | `/public/sales/*` segmentini doim yashirish | P3 |
| API-07 | Info | Xodim ochiq havola yarata/bekor qila oladi; tokenning muddati yo'q, yopilgan sotuvda ham ishlaydi | `public-links.controller.ts:20-37`; `public-links.service.ts:85-112` | [F] | Siyosat masalasi | Qarorni hujjatlash; ixtiyoriy muddat | P3 |
| API-08 | Info | `@OwnerOnly` va `@Roles('owner')` ikki mexanizm; eski `ADMIN` rolli dilerda nomuvofiq | `jwt.strategy.ts:96-103`; `roles.guard.ts:37-48` | [F] | Chalkashlik | Faqat `@OwnerOnly` | P3 |
| API-09 | Info | Xato javobida `errors` ikki joyda (`error.details` va `errors`) | `http-exception.filter.ts:89-101` | [F] | Kontrakt ortiqcha | Bittasini qoldirish (klientlar bilan) | P3 |
| API-10 | Info | Push "owners" ro'yxati xodim qurilmalariga ham boradi (sotuv, void) | `payments-push.ts:161-165`; `sales-create.ts:301-305` | [F] | Xodim void haqida xabar oladi — siyosatga bog'liq | Qaror: `staffId: null` filtri yoki nomni o'zgartirish | P3 |
| API-11 | Low | `POST /auth/register` `NODE_ENV=production` bo'lmagan har qanday muhitda ochiq | `auth.service.ts:105-115` | [F] | Staging/test serverda begona salon yaratish | Default yopiq, faqat `ALLOW_REGISTRATION=true` | P3 |
| API-12 | Info | Mashina galereyasi endpointlari mavjud (foydalanuvchi qarori: rasm qo'shish yo'q) — faqat backend | `car-photos.controller.ts:37-85` | [F] | Hujum yuzasi va disk; xato emas | Qaror bo'yicha: o'chirish yoki yashirin qoldirish | P3 |

### Ijobiy tomonlar (kuchli joylar)
- Barcha pul o'zgartiruvchi oqimlar tranzaksiyada, shartli yozuv va qator qulfi bilan; audit yozuvlari tranzaksiya ichida [F].
- Raw SQL faqat parametrli tagged template; hisobot so'rovlari N+1'siz [F].
- Har so'rovda token holati bazadan tekshiriladi (blok, obuna, parol versiyasi, xodim holati) — kesh ataylab yo'q [F].
- Ochiq havola javobi oq ro'yxat asosida, tokenlar 256-bit tasodifiy [F].
- Admin API alohida kalit, auditoriya, IP ro'yxati, 404 bilan yashirish [F].
- Loglarda maxfiy ma'lumot redaksiyasi, Prisma xato matnlari qisqartiriladi [F].

### Keyingi fazalarga savollar
1. **3-faza (veb):** veb Kassa/Income sahifalari qaysi qiymatni ko'rsatadi (BL-02/03 — o'z hisobimi yoki server); `mapSale` dagi `promiseDate/promiseNote` (backendda o'chirilgan); veb avvalgi sotuvni qaysi yo'l bilan yuboradi (`API_V2` bayrog'i, `remote.ts:243` va `:318`); veb `summary` ni nega ishlatmaydi; xodim UI'da `is_legacy` ga yo'l bormi.
2. **4-faza (Flutter):** `SellCubit.currency` qayerdan to'ladi (default `'UZS'`); Flutter kassa ekrani "shu oy qolgan"ni qanday hisoblaydi; `car_photos_section.dart` mashina rasmini qo'shadimi (foydalanuvchi qarori: yo'q); Flutter "bugun" (BL-08) qaysi ekranlarga ta'sir qiladi.
3. **5-faza:** `scripts/dealers.mjs` da salonni o'chirish buyrug'i bormi (DB-02); cron ko'p instansiyada; lockout xaritalari xotirada; `prisma db push` triggerni yo'qotadimi; e2e testlar API-01/02 ni qamraydimi.

---

## Ko'rib chiqilgan fayllar (2-faza)
`backend/prisma/schema.prisma`; `prisma/migrations/*` (24, trigger/indeks/ma'lumot migratsiyalari chuqur); `backend/src/app.module.ts`, `main.ts` (pipe, body, CORS); `common/` — `services/sale-summary.{service,calc,loader,types}.ts`, `services/token.service.ts`, `helpers/{tashkent-date,staff-access,log-redact,format}.helper.ts`, `guards/*`, `interceptors/*`, `filters/*`, `decorators/{money,calendar-date,staff-access,current-dealership}.ts`, `strategies/jwt.strategy.ts`, `dto/pagination.dto.ts`; `modules/` — `sales/*` (create, schedule, legacy, service, controller, format, DTO), `payments/*`, `cars/*` (service, expenses, format, DTO, controllerlar), `reports/*`, `clients/*`, `overheads/*`, `settings/*`, `staff/*`, `public-links/*`, `notifications/{service,reminders}`, `devices/*`, `admin/{service,guard,auth.service,config}`, `auth/{service,tokens,lockout}`, `health/controller`. Solishtirish uchun: `frontend/src/lib/{installment,costs,kassa,dates}.ts`, `frontend/src/api/{mappers,remote}.ts` (qisman), `frontend/src/pages/{ProfitPage,CarFormPage}.tsx` (qisman); `lib/features/sales/domain/{logic/installment.dart,entities/sale.dart}`, `lib/features/costs/domain/{logic/costs.dart,usecases/costs_usecases.dart}`, `lib/features/reports/domain/logic/reports_summary.dart`, `lib/core/utils/dates.dart`, `sell_cubit.dart` (qisman).

Chuqur o'qilmagan (5-fazaga): `auth/staff-auth.ts` (oqim darajasida), `firebase.service.ts`, `passport-storage.service.ts` (fayl yo'llari xavfsizligi), `admin.dto.ts`, `config/app-config.service.ts`, `request-logger.middleware.ts`, `scripts/`.
