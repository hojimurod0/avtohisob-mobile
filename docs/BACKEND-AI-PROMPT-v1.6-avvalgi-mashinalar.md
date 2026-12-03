# Backend AI agent uchun prompt — v1.6 "Avvalgi mashinalar" (arxiv)

> Qo'llanma: shu matnni to'liq nusxalab backend loyihasidagi AI agentga (Cursor, Claude va h.k.) bering.

---

## Sen kimsan va vazifa nima

Sen tajribali Node.js / NestJS backend dasturchisan. AvtoHisob backendi ishlab turibdi
(`http://45.151.122.12:4000/api/v1`, Swagger: `/api/docs`). Uni sayt (React) va mobil ilova (Flutter) ishlatadi.

Saytda **"Avvalgi mashinalar"** bo'limi bor. Unda ilovadan **oldin (2023-yildan)** sotilgan mashinalar
tarixi bilan kiritiladi: kimga sotilgan, qachon, qanchaga, boshlang'ich to'lov, **qo'lda kiritilgan oylik
reja** (har oy summasi har xil bo'lishi mumkin) va qaysi oylar allaqachon to'langan.

Hozir backend bu ma'lumotlarni qabul qilmaydi, shuning uchun sayt ularni vaqtincha **sotuv izohiga
yashirib** yozadi (`[[AVVALGI]]`, `[[JADVAL ...]]`). Bu ishonchsiz: mobil ilova qo'lda kiritilgan rejani
bilmaydi, qarz va kechikish noto'g'ri chiqishi mumkin. Vazifang — shu ma'lumotlarni backendda **to'g'ri
maydonlarga** chiqarish.

**Prod tekshiruvi (2026-10-28):** `GET /sales` javobida `is_legacy` va `schedule` **yo'q**,
`GET /cars` javobida `seller_name` va `seller_phone` **yo'q**. Demak quyidagi hamma narsa yangi ish.

Umumiy qoidalar (o'zgarmaydi): javob `{ data, meta }`, xato `{ error: { code, message } }` (o'zbekcha),
maydonlar `snake_case`, sana `YYYY-MM-DD`, summa — butun son (bigint), hamma endpoint `Authorization: Bearer`,
faqat o'z dilerligi (`dealership_id`) ma'lumoti.

---

## 1. Mashina sotuvchisi (kimdan olindi)

### Ma'lumotlar bazasi
`cars` jadvaliga:
- `seller_name varchar(80) not null default ''`
- `seller_phone varchar(13) not null default ''` — `+998XXXXXXXXX` yoki bo'sh.

### API
- `POST /cars`, `PUT /cars/:id` — ixtiyoriy `seller_name`, `seller_phone` qabul qilsin.
  **Muhim:** hozir server ortiqcha maydonga 400 qaytaradi — bu ikkisini DTO ga qo'shing.
- `GET /cars`, `GET /cars/:id` — ikkalasini qaytarsin (bo'lmasa `""`).
- Sotilgan mashinada ham `seller_*` ni tahrirlash mumkin bo'lsin (boshqa maydonlar — eski qoida).
- Validatsiya: `seller_phone` bo'sh yoki `^\+998\d{9}$`, aks holda 422.

---

## 2. Sotuvda "avvalgi" belgisi va qo'lda oylik reja

### Ma'lumotlar bazasi
- `sales.is_legacy boolean not null default false`.
- Yangi jadval `sale_schedule`:
  `id uuid pk, sale_id uuid fk → sales(id) on delete cascade, number smallint, due_date date, amount bigint check (amount > 0)`,
  `unique (sale_id, number)`.

### `POST /sales` — yangi ixtiyoriy maydonlar
```json
{
  "car_id": "uuid", "buyer_name": "Azizbek Karimov", "buyer_phone": "+998901234567",
  "type": "plan", "sale_date": "2023-01-15", "price": 60000000,
  "down_payment": 10000000, "actual_down_payment": 10000000,
  "months": 6, "first_due_date": "2023-02-15",
  "is_legacy": true,
  "schedule": [
    { "due_date": "2023-02-15", "amount": 8000000 },
    { "due_date": "2023-03-15", "amount": 8000000 },
    { "due_date": "2023-04-15", "amount": 9000000 },
    { "due_date": "2023-05-15", "amount": 8000000 },
    { "due_date": "2023-06-15", "amount": 8000000 },
    { "due_date": "2023-07-15", "amount": 9000000 }
  ]
}
```

Validatsiya (xato → 422, o'zbekcha matn):
- `schedule` faqat `type = plan` da. Uzunligi = `months`, har `amount > 0`, `due_date` lar qat'iy o'sib boradi,
  birinchisi = `first_due_date`.
- **Yig'indi** `sum(schedule.amount) = price − down_payment`, aks holda:
  `"Oylar yig‘indisi qoldiqqa teng bo‘lishi kerak"`.
- `is_legacy = true` bo'lsa: `sale_date` **2023-01-01 dan bugungacha** (o'tgan sana ruxsat);
  `first_due_date` sotuv kunidan keyin va 3 oy ichida.
- `is_legacy = false` (oddiy sotuv) — eski qoidalar o'zgarmaydi.
- `schedule` yo'q bo'lsa — reja eski formula bo'yicha hisoblanadi.

### Hisob-kitob
- `schedule` bor bo'lsa: `monthly_payment` = 1-qator summasi, `last_payment` = oxirgi qator,
  `financed` = yig'indi. `summary.schedule`, qarz, kechikish (`overdue_*`), `next`, `paid_months`
  — **hammasi `sale_schedule` qatorlaridan** hisoblansin (formula emas).
- To'lovlar avvalgidek FIFO: avval eng eski ochiq oy yopiladi, qisman to'lov o'sha oyda qoladi.

### `GET /sales`, `GET /sales/:id` — qaytaradigan yangi maydonlar
```json
{
  "is_legacy": true,
  "schedule": [ { "number": 1, "due_date": "2023-02-15", "amount": 8000000 }, ... ]
}
```
Qo'lda reja bo'lmasa `"schedule": null`. Sayt shu ikki maydonni o'qiydi (`is_legacy === true`,
`schedule[].due_date`, `schedule[].amount`).

### Filtr
- `GET /sales?legacy=true` — faqat avvalgilar; `legacy=false` — faqat oddiylar; berilmasa — hammasi.

---

## 3. O'tgan sanali to'lovlar

Sayt to'langan oylarni shunday kiritadi: `POST /sales/:id/payments`
`{ "amount": 8000000, "date": "2023-02-15", "method": "cash", "note": "1-oy (avvalgi)" }`.

- Avvalgi (`is_legacy = true`) sotuvda **o'tgan sanali** to'lov qabul qilinsin (2023-01-01 dan bugungacha).
  `date` sotuv sanasidan oldin bo'lmasin; kelajak sana — 422.
- Bunday to'lovlarga **push va "to'lov" bildirishnomasi yuborilmasin** (o'nlab eski to'lov telefonga
  bir zumda kelib qoladi). Faqat bazaga yoziladi, kvitansiya raqami beriladi.
- `Idempotency-Key` qoidasi bu yerda ham ishlaydi.

---

## 4. Bitta so'rovda avvalgi mashina (tavsiya — tranzaksiya)

Hozir sayt 3 bosqichda yozadi: mashina → sotuv → to'lovlar. O'rtada xato bo'lsa, mashina yaratilib,
sotuv yozilmay qoladi. Shuning uchun bitta endpoint:

```
POST /sales/legacy
{
  "car":  { "model": "Cobalt", "year": 2020, "plate": "01A123BC", "price": 60000000,
            "seller_name": "", "seller_phone": "" },
  "sale": { "buyer_name": "Azizbek Karimov", "buyer_phone": "+998901234567",
            "sale_date": "2023-01-15", "price": 60000000, "down_payment": 10000000,
            "months": 6, "first_due_date": "2023-02-15", "note": "",
            "passport_number": "", "passport_pinfl": "" },
  "schedule": [ { "due_date": "2023-02-15", "amount": 8000000, "paid": true }, ... ]
}
```

Bitta **tranzaksiyada**:
1. Mashina yaratiladi: `status = sold`, `created_at = sale_date`.
   "Omborda shu raqamli mashina bor" tekshiruvi bunga xalaqit bermasin (mashina darhol sotilgan).
2. Sotuv: `is_legacy = true`. Qoldiq 0 bo'lsa (`down_payment = price`) — `type = cash`, aks holda `plan`
   va `sale_schedule` qatorlari.
3. Boshlang'ich to'lov `kind = down`, sana = `sale_date`.
4. `paid: true` bo'lgan va `due_date ≤ bugun` qatorlar — to'lov sifatida (sana = `due_date`,
   `note = "N-oy (avvalgi)"`, `method = cash`). Kelajakdagi oy "to'langan" bo'la olmaydi — 422.
5. "Yangi sotuv" bildirishnomasi va push **yuborilmaydi**.

Javob `201`: `{ "data": { "sale": { ...GET /sales/:id bilan bir xil... } } }`.
Har qanday xato — hech narsa yozilmaydi (rollback).

---

## 5. Boshqa joylarga ta'siri

- **Mijozlar / hisobot:** avvalgi shartnoma oddiy shartnoma kabi hisoblanadi (qarz, kechikish, kunlik
  kechikish xabari). 3 oygacha bo'lgan nasiya — "Naqd" guruhida (bu sayt va ilova tomonida, backend o'zgarmaydi).
- **Kassa (`GET /reports/cash`):** o'tgan sanali to'lovlar o'z sanasida hisoblanadi — bugungi kassaga tushmaydi.
- **Statistika "bugungi sotuvlar":** `is_legacy` sotuvlar kirmasin.
- **Mashinalar ro'yxati:** avvalgi mashina `sold` — omborda ko'rinmaydi.

---

## 6. Eski yozuvlarni ko'chirish (bir martalik skript)

Sayt hozir shunday yozib turibdi — ularni yangi maydonlarga o'tkazing:
- Izohda `[[AVVALGI]]` bo'lsa → `is_legacy = true`.
- Izohda `[[JADVAL 2023-02-15:8000000;2023-03-15:8000000;...]]` bo'lsa → `sale_schedule` ga qatorlar
  (`number` = tartib, `due_date`, `amount`); yig'indi qoldiqqa teng ekanini tekshiring.
- Ikkala belgini izohdan olib tashlang (odam yozgan matn qolsin).
- Skript qayta ishga tushsa ham ikki marta yozmasin (idempotent). Avval nusxa (backup) oling.

---

## 7. Frontend nima kutadi (o'zgarmasin)

| Joy | Sayt yuboradi / o'qiydi |
|-----|--------------------------|
| `POST/PUT /cars` | `seller_name`, `seller_phone` (`+998…` yoki `""`) |
| `GET /cars` | `seller_name`, `seller_phone` |
| `POST /sales` | `is_legacy: true`, `schedule: [{ due_date, amount }]` |
| `GET /sales` | `is_legacy` (boolean), `schedule: [{ number, due_date, amount }]` yoki `null` |
| `POST /sales/:id/payments` | o'tgan `date`, `note: "N-oy (avvalgi)"` |

Backend tayyor bo'lgach saytda `.env` ga `VITE_API_V2=1` yoziladi — ma'lumot izohga emas, yangi
maydonlarga ketadi. `POST /sales/legacy` qo'shilsa, sayt formasi shu bitta so'rovga o'tkaziladi.

---

## 8. Qabul testlari

- [ ] `POST /cars` `seller_name`, `seller_phone` bilan → 201; `GET /cars` ularni qaytaradi; noto'g'ri telefon → 422.
- [ ] `POST /sales` `is_legacy=true`, `sale_date=2023-01-15`, 6 qatorli har xil summali `schedule` → 201.
- [ ] Yig'indi noto'g'ri `schedule` → 422 "Oylar yig‘indisi qoldiqqa teng bo‘lishi kerak".
- [ ] `GET /sales/:id` → `is_legacy: true`, `schedule` 6 qator; `summary.schedule` aynan shu summalar.
- [ ] 2 oy to'langan avvalgi shartnomada kechikish to'g'ri: 3-oydan boshlab kechikkan, kunlar to'g'ri.
- [ ] O'tgan sanali to'lov qabul qilinadi; push va bildirishnoma ketmaydi; kelajak sana → 422.
- [ ] `GET /sales?legacy=true` faqat avvalgilarni qaytaradi.
- [ ] `POST /sales/legacy` — o'rtadagi xatoda (masalan noto'g'ri `schedule`) mashina ham yaratilmaydi.
- [ ] Avvalgi sotuvda "Yangi sotuv" bildirishnomasi yo'q; bugungi kassa va statistikaga kirmaydi.
- [ ] Ko'chirish skripti: `[[AVVALGI]]`/`[[JADVAL]]` li eski sotuvlar yangi maydonlarga o'tdi, izoh tozalandi.

Oxirida qisqa hisobot ber: o'zgargan fayllar, migratsiyalar, yangi/yangilangan endpointlar,
Swagger yangilandi, namunaviy `curl` so'rovlar va testlar natijasi.
