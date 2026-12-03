# AvtoHisob — backend uchun yangi vazifalar (v1.3, 2026-10-23)

Asosiy TZ: `docs/BACKEND_TZ.md`. Bu hujjat faqat **yangi qo'shilgan** narsalar uchun.
Server: `http://45.151.122.12:4000/api/v1` (Swagger: `/api/docs`). Hamma pul — so'mda (bigint).

## Nima o'zgardi (qisqacha)

| # | O'zgarish | Qayerda | Backend kerakmi? |
|---|---|---|---|
| 1 | Mashina olish formasi: avval **davlat raqami**, keyin nomi, **kimdan olindi (ism + telefon)** | Mobil + sayt | **Ha** — `cars` ga 2 ta maydon |
| 2 | **3 oygacha** bo'lgan nasiya "Naqd" hisoblanadi (Mijozlar → Naqd tabi, hisobotda naqd) | Sayt | Ixtiyoriy — filtr va hisobot uchun |
| 3 | Yangi 5-tugma **"Naqd/Nasiya"**: tanlangan oy/yil/hammasi — avval naqd tushgan pul, keyin nasiya | Sayt | Ixtiyoriy — `GET /reports/income` |
| 4 | **"Avvalgi mashinalar"**: ilovadan oldin (2023-yildan) sotilgan mashinalarni tarixi bilan kiritish | Sayt | **Ha** — `is_legacy`, qo'lda oylik reja, o'tgan sanalar |
| 5 | Mobil ilova: faqat **mashina olish va naqd sotish**. Sotgandan keyin "Batafsil hisobotni saytda ko'ring" + link | Mobil | Yo'q |

Hozir sayt va ilova **backendni kutmasdan ishlaydi** (vaqtinchalik yechimlar quyida). Backend tayyor bo'lgach
saytda `.env` ga `VITE_API_V2=1` yoziladi va ma'lumot to'g'ridan-to'g'ri yangi maydonlarga ketadi.

---

## 1. Mashina sotuvchisi (kimdan olindi)

**Hozir:** `POST/PUT /cars` faqat `model, year, plate, price` qabul qiladi (ortiqcha maydon → 400).
Shuning uchun sotuvchi ism/telefoni vaqtincha **qurilmada** saqlanmoqda (sayt — brauzerda, telefon — ilovada).
Boshqa kompyuterdan kirilsa ko'rinmaydi — shuni tuzatish kerak.

**Kerak:**
- `cars` jadvaliga: `seller_name varchar(80) default ''`, `seller_phone varchar(13) default ''` (`+998XXXXXXXXX` yoki bo'sh).
- `POST /cars`, `PUT /cars/:id` — ikkala maydonni qabul qilsin (ixtiyoriy). Telefon bo'lsa — 9 raqam + `+998` tekshiruvi (422).
- `GET /cars`, `GET /cars/:id` javobida qaytarsin.
- Ruxsat: sotilgan mashinada ham `seller_*` ni tahrirlash mumkin bo'lsin (boshqa maydonlar sotilgandan keyin o'zgarmaydi — eski qoida qoladi).

```json
POST /cars
{ "plate": "01A123BC", "model": "Cobalt", "year": 2021, "price": 130000000,
  "seller_name": "Azizbek", "seller_phone": "+998901234567" }
```

## 2. 3 oygacha nasiya = Naqd

Qoida (sayt va ilovada bir xil): `type == 'cash' || months <= 3` → **naqd guruhi**. Shartnomaning o'zi o'zgarmaydi
(jadval, qarz, kechikish odatdagidek hisoblanadi) — faqat guruhlash.

**Kerak (ixtiyoriy, lekin tavsiya):**
- `GET /sales` ga filtr: `?group=cash|plan` (cash = `type='cash' OR months<=3`).
- `GET /sales` va `GET /sales/:id` javobiga hisoblangan `group: "cash" | "plan"` maydoni.
- Chegarani sozlamada saqlash: `settings.short_plan_months` (default 3) — keyin o'zgartirish oson bo'ladi.

## 3. Naqd/Nasiya hisoboti

Sayt hozir hammasini `GET /payments?from&to` va `GET /sales` dan o'zi hisoblaydi. Ko'p ma'lumotda tezlik uchun:

```
GET /reports/income?from=2026-10-01&to=2026-10-31
```
```json
{ "data": {
  "from": "2026-10-01", "to": "2026-10-31",
  "cash": { "total": 305000000, "count": 2, "items": [
      { "payment_id": 91, "sale_id": 7, "date": "2026-10-23", "amount": 215000000, "kind": "cash",
        "buyer_name": "Dilshod Rahimov", "car": { "model": "Malibu 2", "plate": "40E888DD" } } ] },
  "plan": { "total": 174999000, "count": 10, "items": [ ... ] },
  "plan_debt": { "total": 295001000, "clients": 4 }
} }
```
- `cash` — naqd guruhidagi sotuvlarning (2-bo'lim qoidasi) bekor qilinmagan to'lovlari; `plan` — qolganlari.
- `plan_debt` — davrdan qat'i nazar, nasiya guruhidagi faol shartnomalar `summary.remaining` yig'indisi.
- `from/to` bo'lmasa — hamma vaqt. Saralash: sana bo'yicha kamayish.

## 4. Avvalgi mashinalar (eng muhim)

Diler ilovadan **oldin** sotgan mashinalarini (2023-yildan) kiritadi: oluvchi (ism, telefon) → mashina (raqam, rusum, yil)
→ sotilgan sana → kelishilgan summa → boshlang'ich to'lov → qoldiq → muddat (oy) → **har oy uchun summa qo'lda**
→ mijoz to'lab bo'lgan oylar.

**Sayt hozir shunday qilyapti (backendsiz):**
1. `POST /cars` — mashina (omborga tushadi).
2. `POST /sales` — o'tgan `sale_date` bilan, `type=plan` (qoldiq bo'lmasa `cash`), `months`, `first_due_date`.
   Avvalgi belgisi va qo'lda kiritilgan reja **izohda** saqlanadi:
   `note = "[[AVVALGI]]\n[[JADVAL 2023-02-01:8333000;2023-03-01:8333000;...]]"`. Sayt izohni o'qib, rejani o'zi hisoblaydi.
3. Har bir to'langan oy uchun `POST /sales/:id/payments` — `date` = o'sha oyning to'lov sanasi (o'tmishda).

**Muammolar va kerakli o'zgarishlar:**

### 4.1. `sales` jadvali
- `is_legacy boolean default false`.
- Qo'lda reja: yangi jadval `sale_schedule (id, sale_id FK cascade, number smallint, due_date date, amount bigint > 0)`,
  UNIQUE(`sale_id`, `number`). Reja bo'lmasa — eski formula (oylar teng, oxirgisi qoldiq).

### 4.2. `POST /sales` — yangi maydonlar
```json
{ "car_id": 55, "buyer_name": "Sardor Aliyev", "buyer_phone": "+998901112233",
  "type": "plan", "sale_date": "2023-01-01", "price": 100000000, "down_payment": 50000000,
  "months": 6, "first_due_date": "2023-02-01", "is_legacy": true,
  "schedule": [ { "due_date": "2023-02-01", "amount": 8333000 }, ... 6 ta ... ] }
```
Qoidalar:
- `schedule` bo'lsa: uzunligi = `months`; har `amount > 0`; `due_date` lar o'sib boruvchi;
  **yig'indisi = price − down_payment** (aks holda 422 `"Oylar yig'indisi qoldiqqa teng emas"`).
  `monthly_payment` = 1-oy summasi, `last_payment` = oxirgi oy, `financed` = yig'indi.
- `is_legacy=true` bo'lsa: `sale_date` 2023-01-01 dan bugungacha bo'lishi mumkin (o'tgan sana ruxsat).
  Bildirishnoma/SMS **yuborilmasin** (eski sotuv uchun "Yangi sotuv" xabari kerak emas).
- `summary` (BACKEND_TZ 6.3) jadval elementlarini `sale_schedule` dan olsin, bo'lmasa formula bo'yicha.
- `GET /sales`, `GET /sales/:id`: `is_legacy` va `schedule: [{number, due_date, amount}]` ni qaytarsin
  (qo'lda reja bo'lmasa `schedule: null`).

### 4.3. Bitta so'rovda avvalgi mashina (tavsiya — tranzaksiya)
Hozir 3 bosqich alohida so'rov: yarmida internet uzilsa, mashina bor-u shartnoma yo'q bo'lib qoladi.
```
POST /sales/legacy
{ "car": { "plate": "01A777AA", "model": "Cobalt", "year": 2021 },
  "buyer_name": "...", "buyer_phone": "...", "sale_date": "2023-01-01",
  "price": 100000000, "down_payment": 50000000, "months": 6, "first_due_date": "2023-02-01",
  "schedule": [ {"due_date": "2023-02-01", "amount": 8333000, "paid": true}, ... ] }
```
Bitta tranzaksiyada: mashina (`status=sold`, `created_at = sale_date`) + sotuv (`is_legacy=true`) + boshlang'ich
to'lov (`kind=down`, sana = `sale_date`) + `paid: true` oylar uchun to'lovlar (`kind=installment`, sana = `due_date`,
`note = "N-oy (avvalgi)"`). Javob: `{ "sale": {...}, "summary": {...} }`. Xato bo'lsa — hech narsa yozilmaydi.

### 4.4. Ro'yxat va filtr
- `GET /sales?legacy=true` — faqat avvalgi mashinalar (sayt "Avvalgi mashinalar" sahifasi).
- `GET /reports/cash` va eslatmalar: avvalgi shartnomalar ham **oddiy** shartnoma kabi hisoblansin (qarz, kechikish).
- Davlat raqami: avvalgi mashina `sold` holatda yaratiladi — "omborda bir xil raqam" tekshiruvi unga xalaqit bermasin.

### 4.5. Ko'chirish (migratsiya)
Izohda `[[AVVALGI]]` / `[[JADVAL ...]]` bo'lgan eski yozuvlarni bir martalik skript bilan yangi maydonlarga o'tkazing:
`is_legacy=true`, `sale_schedule` ga qatorlar, izohdan belgilarni olib tashlang.
Format: `[[JADVAL YYYY-MM-DD:summa;YYYY-MM-DD:summa;...]]`.

## 4.6. Summalar endi dollarda (MUHIM)
Ilova va sayt barcha summalarni **dollarda** (belgisiz, masalan `5 000`, `8 000`, `4 550`) kiritadi va ko'rsatadi.
Server summalarni o'zgartirmaydi, lekin **nasiya oylik to'lovini hisoblashda so'm uchun 1 000 ga yaxlitlash** bo'lsa,
dollar summalarda noto'g'ri natija beradi (masalan 9 250 / 12 oy = 770.8 → 1 000 ga yaxlitlansa 0 yoki noto'g'ri oylik).
- `monthly_payment = floor(financed / months)` — **butun songa** (1 000 ga emas), `last_payment = financed − monthly × (months − 1)`.
- `sales.currency` va `payments.currency` qiymati `USD` bo'lsin (yangi yozuvlar uchun default).
- Serverdagi eski so'mdagi sinov ma'lumotlarini o'chirish (yoki kurs bilan dollarga ko'chirish) — diler bilan kelishib.

## 5. Mobil ilova (backend o'zgarishi shart emas)
- Mobil ilovada faqat 2 bo'lim: **Mashinalar** va **Sotish** (faqat naqd). Mijozlar, nasiya, hisobot — saytda.
- Sotuvdan keyin: "Batafsil hisobotni shu yerda ko'rishingiz mumkin" → `https://avto-diler-frontend.vercel.app/`.
- Mashina formasida sotuvchi ism/telefoni hozir telefonda saqlanadi; 1-bo'lim tayyor bo'lgach ilova ham serverga yuboradi.

## Tekshiruv ro'yxati (qabul qilish)
- [ ] `POST /cars` `seller_name`, `seller_phone` qabul qiladi va `GET /cars` qaytaradi.
- [ ] `POST /sales` `is_legacy`, `schedule` qabul qiladi; yig'indi noto'g'ri bo'lsa 422.
- [ ] O'tgan sanali (2023) avvalgi sotuv va o'tgan sanali to'lovlar qabul qilinadi.
- [ ] `summary.schedule` qo'lda rejaga mos (6 oy, har xil summa) — kechikish to'g'ri hisoblanadi.
- [ ] `GET /sales?legacy=true` ishlaydi; avvalgi sotuvda "Yangi sotuv" bildirishnomasi ketmaydi.
- [ ] `POST /sales/legacy` tranzaksiyada: xato bo'lsa mashina ham yaratilmaydi.
- [ ] Oylik to'lov butun dollarga hisoblanadi (1 000 ga yaxlitlanmaydi): 9 250 / 12 oy → 770 × 11 + 780.
- [ ] (ixtiyoriy) `GET /reports/income` va `?group=cash|plan`.
- [ ] Izohdagi belgilarni ko'chirish skripti.
