# Backendchi AI uchun prompt (nusxa olib, AI ga bering)

> Quyidagi matnni to'liq nusxalab AI ga (Claude, ChatGPT, Cursor va h.k.) bering. Yoniga `BACKEND-VAZIFALAR-v1.3.md`
> va asosiy `BACKEND_TZ.md` fayllarini ham biriktiring.

---

Sen tajribali backend dasturchisan. Bizda ishlab turgan **AvtoHisob** backendi bor (avtosalon: mashinalar ombori,
naqd va nasiya sotuv, to'lovlar, kassa). API: `http://45.151.122.12:4000/api/v1`, Swagger: `/api/docs`.
Ma'lumotlar bazasi — PostgreSQL. Javob formati: `{ "data": ... }`, xatolar — `{ "error": { "code", "message" } }`,
maydon nomlari `snake_case`, sanalar `YYYY-MM-DD`, pul — so'mda butun son (bigint). Xato matnlari o'zbek tilida (lotin).

Avval loyihani o'qib chiq (jadval va endpointlar qanday yozilgan), keyin quyidagilarni **mavjud kod uslubida**
qo'sh. Eski endpointlar va javoblar **buzilmasin** — mobil ilova (Flutter) va sayt (React) ishlab turibdi.
Har bir o'zgarish uchun migratsiya va testlar yoz.

### Vazifa 1 — mashina sotuvchisi
`cars` ga `seller_name varchar(80) default ''`, `seller_phone varchar(13) default ''` qo'sh.
`POST /cars`, `PUT /cars/:id` ularni ixtiyoriy qabul qilsin (telefon: `+998` + 9 raqam, aks holda 422).
`GET /cars`, `GET /cars/:id` qaytarsin. Sotilgan mashinada faqat `seller_*` ni tahrirlashga ruxsat ber.

### Vazifa 2 — qo'lda kiritilgan oylik reja va avvalgi sotuvlar
1. `sales` ga `is_legacy boolean default false`.
2. Yangi jadval `sale_schedule(id, sale_id FK on delete cascade, number smallint, due_date date, amount bigint check > 0)`,
   UNIQUE(`sale_id`,`number`).
3. `POST /sales` yangi ixtiyoriy maydonlar: `is_legacy`, `schedule: [{due_date, amount}]`.
   - `schedule` bo'lsa: uzunligi = `months`, sanalar o'sib boradi, har summa > 0,
     yig'indi = `price - down_payment` (aks holda 422 "Oylar yig'indisi qoldiqqa teng emas").
     `monthly_payment` = 1-oy, `last_payment` = oxirgi oy, `financed` = yig'indi.
   - `is_legacy=true`: `sale_date` 2023-01-01 dan bugungacha bo'lishi mumkin; "yangi sotuv" bildirishnomasi/SMS yuborilmaydi.
4. Qarz hisobi (`summary`: schedule, remaining, overdue, next, paid_months) jadval elementlarini `sale_schedule` dan
   olsin; reja yo'q bo'lsa — hozirgi formula (oylar teng, qoldiq oxirgi oyga). To'lov FIFO taqsimoti o'zgarmaydi.
5. `GET /sales`, `GET /sales/:id`: `is_legacy` va `schedule: [{number, due_date, amount}] | null` qaytarsin.
   `GET /sales?legacy=true` filtri.
6. `POST /sales/legacy` — **bitta tranzaksiya**: mashina (`status='sold'`, `created_at = sale_date`) + sotuv
   (`is_legacy=true`) + boshlang'ich to'lov (`kind='down'`, sana = `sale_date`) + `schedule[i].paid == true` bo'lgan
   oylar uchun to'lovlar (`kind='installment'`, sana = o'sha `due_date`, izoh "N-oy (avvalgi)"). Qoldiq 0 bo'lsa —
   `type='cash'`, bitta `kind='cash'` to'lov. Kelajakdagi oyni "paid" qilish mumkin emas (422). Xato bo'lsa hech narsa yozilmasin.
   Avvalgi mashina `sold` holatda yaratiladi, shuning uchun "omborda bir xil raqam" tekshiruvi unga qo'llanmasin.
7. Bir martalik ko'chirish skripti: izohida `[[AVVALGI]]` va `[[JADVAL 2023-02-01:8333000;2023-03-01:8333000]]`
   bo'lgan sotuvlarni `is_legacy=true` + `sale_schedule` ga o'tkaz, belgilarni izohdan olib tashla. Skript qayta
   ishga tushsa dublikat qilmasin.

### Vazifa 3 — 3 oygacha nasiya "naqd" guruhida
Guruh qoidasi: `type='cash' OR months <= settings.short_plan_months` (yangi sozlama, default 3) → `cash`, aks holda `plan`.
`GET /sales` va `GET /sales/:id` javobiga `group` maydonini qo'sh, `GET /sales?group=cash|plan` filtri.
Shartnoma hisob-kitobi o'zgarmaydi — bu faqat guruhlash.

### Vazifa 4 — naqd/nasiya hisoboti
`GET /reports/income?from=YYYY-MM-DD&to=YYYY-MM-DD` (ikkalasi ixtiyoriy = hamma vaqt):
```json
{ "data": { "from": "...", "to": "...",
  "cash": { "total": 0, "count": 0, "items": [ { "payment_id", "sale_id", "date", "amount", "kind", "buyer_name", "car": { "model", "plate" } } ] },
  "plan": { "total": 0, "count": 0, "items": [ ... ] },
  "plan_debt": { "total": 0, "clients": 0 } } }
```
`cash` — `cash` guruhidagi sotuvlarning bekor qilinmagan to'lovlari, `plan` — qolganlari, sana bo'yicha kamayish.
`plan_debt` — `plan` guruhidagi faol shartnomalar qoldig'i yig'indisi (davrga bog'liq emas). `amount` = `contract_amount ?? amount`.

### Vazifa 5 — summalar dollarda
Ilova endi barcha summalarni dollarda (butun son, belgisiz) yuboradi. Nasiya oylik to'lovini hisoblashda 1 000 ga
yaxlitlashni olib tashla: `monthly_payment = floor(financed / months)`, `last_payment = financed - monthly_payment * (months - 1)`.
Yangi `sales.currency` / `payments.currency` default — `USD`. Test: price 13 850, down 4 600, 12 oy → monthly 770, last 780.

### Talablar
- Barcha yangi endpointlar avtorizatsiyali, faqat o'z dilerligi (`dealership_id`) ma'lumoti.
- Swagger'ni yangila.
- Testlar: reja yig'indisi xatosi (422), o'tgan sanali avvalgi sotuv, qo'lda reja bilan kechikish hisobi,
  `POST /sales/legacy` da xato bo'lganda rollback, `group` filtri, `reports/income` yig'indilari.
- Oxirida qisqa hisobot ber: qaysi fayllar o'zgardi, migratsiyalar, yangi endpointlar va namunaviy `curl` so'rovlar.
