# AvtoHisob — Backend uchun to'liq texnik topshiriq (TZ)

> Bu hujjat backend dasturchi (yoki uning AI yordamchisi) uchun yozilgan.
> Uni to'liq AI ga berib: **"Shu TZ bo'yicha NestJS + PostgreSQL backend yozib ber"** deyish mumkin.
> Hujjat Flutter ilovaning hozirgi kodi asosida tuzilgan: maydon nomlari, qoidalar va hisob-kitoblar ilova bilan bir xil.

---

## 0. AI uchun qisqa ko'rsatma (shu blokni AI ga birinchi bering)

```
Sen tajribali backend dasturchisan. Quyidagi TZ bo'yicha production-ga tayyor backend yoz:
- Stack: Node.js 20, NestJS 10, PostgreSQL 16, Prisma ORM, JWT (access + refresh),
  class-validator, @nestjs/schedule (cron), Firebase Admin SDK (push), Swagger (/docs).
- Barcha pul summalari BUTUN SON (so'm), float ishlatma. Valyuta faqat so'm (UZS).
- JSON maydon nomlari snake_case. Sanalar: ISO 8601. Vaqt zonasi: Asia/Tashkent.
- Har bir diler faqat o'z ma'lumotini ko'radi (dealership_id bo'yicha ajratish).
- Sotuv yaratish, to'lov qabul qilish, sotuvni bekor qilish — bitta DB tranzaksiyada.
- Nasiya hisob-kitobi va qarz/kechikish hisobini TZ dagi 6-bo'limdagi formulalar bo'yicha qil.
- Har endpoint uchun DTO validatsiya, Swagger hujjati, unit test (hisob-kitob uchun majburiy).
- docker-compose.yml (api + postgres), .env.example, README (ishga tushirish) tayyorla.
```

---

## 1. Ilova haqida qisqacha

**AvtoHisob** — avtosalon (mashina dileri) uchun mobil ilova. Diler:

1. **Mashinalar** — omborga mashina qo'shadi (nomi, yili, davlat raqami).
2. **Sotish** — xaridor ismi/telefoni, mashina, to'lov turi: **Naqd** yoki **Nasiya** (foizsiz, oyma-oy). Tasdiqlash sahifasi "Sotuv shartnomasi" ko'rinishida.
3. **Mijozlar** — barcha xaridorlar va **Qarzdorlar** (kechikkanlar, bugun to'lov kuni bo'lganlar). Mijoz sahifasida oyma-oy jadval, to'lov qabul qilish, to'lovni bekor qilish (sabab bilan), va'da sanasi.
4. **Kassa (hisobot)** — bugun tushgan pul (kimdan), ko'chada turgan pul (umumiy qarz), shu oy kelishi kerak / qoldi, kechikkanlar, oyma-oy kelishi kerak bo'lgan pul.
5. **Eslatmalar (notification)** — har kuni ertalab: bugun kim to'lashi kerak, kim kechiktiryapti.
6. **Hisobchiga yuborish** — sotuv/to'lov ma'lumoti SMS yoki Telegram orqali hisobchiga.

Hozir ilova hamma narsani telefonning ichidagi SQLite bazasida saqlaydi. Backend kerak: ma'lumot serverda saqlansin, bir nechta telefondan (diler + menejer) ishlasin, push-xabarlar serverdan kelsin.

**Ilovadagi tayyor joylar:** `lib/core/network/api_client.dart`, `api_config.dart`, `api_endpoints.dart`, `lib/data/datasources/remote/*`, `lib/data/models/*`. Ilova `Authorization: Bearer <token>` yuboradi va javobni ham `[...]`, ham `{"data": ...}` ko'rinishida o'qiy oladi. **Tavsiya: har doim `{"data": ...}` qaytaring.**

---

## 2. Umumiy qoidalar (API konventsiyasi)

| Narsa | Qoida |
|---|---|
| Base URL | `https://api.example.uz/api/v1` (ilovada `ApiConfig.defaultBaseUrl`) |
| Format | `Content-Type: application/json; charset=UTF-8` |
| Maydon nomlari | `snake_case` (`buyer_name`, `down_payment`, `created_at`) |
| Pul | butun son, so'mda: `310000000` (310 mln so'm). Hech qachon float emas |
| Valyuta | faqat `"UZS"`. `currency` maydoni qoladi, lekin har doim `"UZS"` |
| Sana (kun) | `"2026-10-17"` (sale_date, first_due_date, payment date, promise_date) |
| Sana-vaqt | `"2026-10-17T09:30:00+05:00"` (created_at, voided_at) |
| Vaqt zonasi | `Asia/Tashkent` (UTC+5). "Bugun", "kechikdi" — Toshkent vaqti bilan |
| ID | butun son (`int`). Ilova `int` kutadi |
| Telefon | saqlashda `+998XXXXXXXXX` (12 belgi, bo'shliqsiz) |
| Avtorizatsiya | `Authorization: Bearer <access_token>` |
| Muvaffaqiyatli javob | `{"data": ...}`; ro'yxatlar uchun `{"data": [...], "meta": {...}}` |
| Xato javob | `{"message": "Tushunarli o'zbekcha xabar", "errors": {"field": ["xato"]}}` |

### Xato kodlari (ilova shularni taniydi)

| Kod | Qachon | Ilova nima qiladi |
|---|---|---|
| 400 | noto'g'ri so'rov | `message` ni ko'rsatadi |
| 401 | token yo'q / eskirgan | login sahifasiga qaytaradi (avval refresh urinadi) |
| 403 | boshqa dilerning ma'lumoti / ruxsat yo'q | `message` |
| 404 | topilmadi | "Ma'lumot topilmadi" |
| 409 | biznes qoida buzildi (mashina allaqachon sotilgan va h.k.) | `message` |
| 422 | validatsiya xatosi | `errors` dagi maydon xatolarini ko'rsatadi |
| 429 | juda ko'p urinish (login) | `message` |
| 500+ | server xatosi | "Serverda nosozlik..." |

`message` doim **o'zbek tilida** va foydalanuvchiga tushunarli bo'lsin, masalan: `"Bu mashina allaqachon sotilgan"`, `"Telefon yoki parol noto'g'ri"`.

---

## 3. Foydalanuvchilar va kirish (Auth)

### 3.1. Kirish qanday ishlaydi (ilovada)

- Telefon: `+998` va 9 ta raqam (masalan `+998 94 009 03 56` → `+998940090356`).
- Parol: **aynan 4 xonali raqam** (PIN), masalan `7777`.
- Ilova yuboradi: `POST /auth/login {"phone": "+998940090356", "password": "7777"}`.

### 3.2. Rollar

| Rol | Nima qila oladi |
|---|---|
| `owner` | Diler egasi. Hammasi: mashina, sotuv, to'lov, bekor qilish, hisobot, xodim qo'shish, sozlamalar |
| `manager` | Mashina qo'shish, sotish, to'lov qabul qilish, hisobotni ko'rish. **Mumkin emas:** sotuvni bekor qilish, to'lovni bekor qilish, mashina o'chirish, xodimlar |

Bitta diler (`dealership`) — bir nechta foydalanuvchi. Hamma ma'lumot `dealership_id` bilan bog'langan.

### 3.3. Endpointlar

| Metod | Yo'l | Tavsif |
|---|---|---|
| POST | `/auth/register` | Yangi diler + owner yaratish |
| POST | `/auth/login` | Kirish |
| POST | `/auth/refresh` | Yangi access token |
| GET | `/auth/me` | Joriy foydalanuvchi |
| POST | `/auth/logout` | Chiqish (refresh tokenni bekor qilish, device tokenni o'chirish) |
| PUT | `/auth/password` | PIN ni o'zgartirish `{old_password, new_password}` |
| GET/POST/DELETE | `/users`, `/users/:id` | Xodimlar (faqat owner) |

**Register so'rovi:**
```json
{ "name": "Hojimurod", "phone": "+998940090356", "password": "7777", "dealership_name": "Avto Lux" }
```

**Login / Register javobi** (ilova `UserModel.fromJson` shuni o'qiydi):
```json
{
  "data": {
    "id": 1,
    "name": "Hojimurod",
    "phone": "+998940090356",
    "role": "owner",
    "dealership_id": 1,
    "dealership_name": "Avto Lux",
    "token": "eyJhbGciOi...",
    "refresh_token": "eyJhbGciOi...",
    "expires_in": 86400
  }
}
```

### 3.4. Xavfsizlik qoidalari

- PIN `bcrypt` (cost 10+) bilan saqlanadi, hech qachon ochiq holda emas.
- 4 xonali PIN zaif — shuning uchun **majburiy**: telefon bo'yicha 5 ta noto'g'ri urinishdan keyin 15 daqiqa blok (429), IP bo'yicha rate-limit.
- Access token: 1 kun. Refresh token: 30 kun, DB da hash ko'rinishida saqlanadi, logout da o'chiriladi.
- Validatsiya: `phone` — regex `^\+998\d{9}$`; `password` — regex `^\d{4}$`.

---

## 4. Ma'lumotlar bazasi (PostgreSQL)

> Pul ustunlari `BIGINT` (so'm). 310 000 000 so'm `INTEGER` ga sig'adi, lekin jami summalar uchun `BIGINT` xavfsiz.
> Barcha jadvallarda `dealership_id` (multi-tenant), `created_at`, `updated_at`.

### 4.1. `dealerships`
| Ustun | Tur | Izoh |
|---|---|---|
| id | serial PK | |
| name | varchar(120) | "Avto Lux" |
| accountant_phone | varchar(13) null | Hisobchi telefoni (`+998...`) |
| accountant_telegram_chat_id | varchar(40) null | Ixtiyoriy: Telegram bot orqali yuborish uchun |
| reminder_enabled | boolean default true | Kunlik eslatma yoqilganmi |
| reminder_time | time default '09:00' | Eslatma vaqti (Toshkent) |
| created_at, updated_at | timestamptz | |

### 4.2. `users`
| Ustun | Tur | Izoh |
|---|---|---|
| id | serial PK | |
| dealership_id | FK → dealerships | |
| name | varchar(80) | |
| phone | varchar(13) UNIQUE | `+998XXXXXXXXX` |
| password_hash | varchar | bcrypt |
| role | enum('owner','manager') | |
| is_active | boolean default true | |
| failed_attempts | int default 0 | login blok uchun |
| locked_until | timestamptz null | |
| created_at, updated_at | timestamptz | |

### 4.3. `refresh_tokens`
`id, user_id FK, token_hash, expires_at, created_at, revoked_at null`

### 4.4. `cars` — mashinalar
| Ustun | Tur | Majburiy | Izoh |
|---|---|---|---|
| id | serial PK | | |
| dealership_id | FK | ha | |
| model | varchar(80) | **ha** | Mashina nomi: "Kia K5 GT-Line" |
| year | smallint | **ha** (ilovada majburiy) | 1980 … joriy yil + 1 |
| plate | varchar(16) | **ha** (ilovada majburiy) | "01 K 505 KK". Qidiruv uchun `plate_normalized` (bo'shliqsiz, katta harf) |
| plate_normalized | varchar(16) | | `01K505KK`. Diler ichida omborda turganlar orasida UNIQUE bo'lishi tavsiya |
| status | enum('stock','sold') | ha, default 'stock' | |
| price | bigint default 0 | yo'q | Sotish narxi (0 = belgilanmagan, narx sotishda yoziladi) |
| purchase_price | bigint default 0 | yo'q | Diler necha pulga olgani (foyda hisobi uchun, ixtiyoriy) |
| mileage | int null | yo'q | Hozir ilovada ishlatilmaydi, qoldiring |
| color | varchar(30) default '' | yo'q | ishlatilmaydi, qoldiring |
| vin | varchar(20) default '' | yo'q | ishlatilmaydi, qoldiring |
| photo | varchar default '' | yo'q | Rasm URL (kelajak uchun) |
| note | text default '' | yo'q | |
| created_at | timestamptz | | "Omborga kelgan" sana sifatida ko'rsatiladi |
| updated_at | timestamptz | | |
| deleted_at | timestamptz null | | Soft delete |

### 4.5. `car_expenses` — mashinaga xarajat (ta'mir, hujjat…)
`id, dealership_id, car_id FK (cascade), date (date), title varchar(120), amount bigint > 0, created_at`

### 4.6. `sales` — sotuv shartnomasi
> **Muhim:** shartnoma shartlari (narx, oylar, oylik summa) sotuv paytida saqlanadi va **keyin o'zgarmaydi**.

| Ustun | Tur | Izoh |
|---|---|---|
| id | serial PK | |
| dealership_id | FK | |
| car_id | FK → cars, **UNIQUE** (faol sotuvlar orasida) | Bitta mashina — bitta faol sotuv |
| buyer_name | varchar(80) NOT NULL | "Ali Valiyev" |
| buyer_phone | varchar(13) default '' | `+998...` yoki bo'sh |
| passport_photo | varchar default '' | ixtiyoriy, URL |
| type | enum('cash','plan') | `cash` = Naqd, `plan` = Nasiya |
| sale_date | date | Sotuv sanasi |
| price | bigint > 0 | Mashina narxi |
| down_payment | bigint default 0 | Kelishilgan boshlang'ich to'lov |
| actual_down_payment | bigint null | Amalda berilgan boshlang'ich (kam bo'lishi mumkin). null = to'liq berilgan |
| months | smallint default 0 | Nasiya muddati: **1 … 120** (naqdda 0) |
| first_due_date | date null | Birinchi oylik to'lov sanasi (null bo'lsa sale_date + 1 oy) |
| rate_percent | numeric(5,2) default 0 | **Har doim 0** (foizsiz). Ustun eski ma'lumot uchun qoladi |
| monthly_payment | bigint default 0 | Har oy to'lov |
| last_payment | bigint default 0 | Oxirgi oy to'lovi (qoldiq) |
| financed | bigint default 0 | Bo'lib to'lanadigan summa = price − down_payment |
| currency | varchar(3) default 'UZS' | |
| note | text default '' | |
| promise_date | date null | Mijoz "shu kuni to'layman" degan sana |
| promise_note | text default '' | |
| status | enum('active','closed','cancelled') default 'active' | closed = qarz to'liq yopildi |
| created_by | FK → users | Kim sotgan |
| created_at, updated_at | timestamptz | |
| cancelled_at | timestamptz null | |

### 4.7. `payments` — to'lovlar
> To'lovlar **o'chirilmaydi**, faqat "bekor qilinadi" (`is_voided = true`, sabab bilan). Bu kassa tarixini buzmaslik uchun.

| Ustun | Tur | Izoh |
|---|---|---|
| id | serial PK | |
| dealership_id | FK | |
| sale_id | FK → sales | |
| date | date | To'lov sanasi |
| amount | bigint > 0 | Summa |
| kind | enum('down','installment','cash') | `down` = boshlang'ich, `installment` = oylik, `cash` = naqd sotuv puli |
| method | enum('cash','card','transfer') default 'cash' | Naqd / Karta / O'tkazma |
| note | text default '' | |
| currency | varchar(3) default 'UZS' | |
| exchange_rate | numeric default 1 | eski ma'lumot uchun, doim 1 |
| contract_amount | bigint null | eski ma'lumot uchun; hisobda `contract_amount ?? amount` ishlatiladi |
| receipt_number | varchar(20) | Kvitansiya raqami: `KVT-000123` (diler ichida ketma-ket, UNIQUE) |
| is_voided | boolean default false | Bekor qilinganmi |
| void_reason | text default '' | Bekor qilish sababi (majburiy, agar bekor qilinsa) |
| voided_at | timestamptz null | |
| voided_by | FK → users null | |
| created_by | FK → users | Kim qabul qilgan |
| created_at | timestamptz | |

### 4.8. `device_tokens` — push uchun
`id, user_id FK, token varchar UNIQUE, platform enum('android','ios'), app_version, last_seen_at, created_at`

### 4.9. `notifications` — yuborilgan xabarlar tarixi
`id, dealership_id, user_id null, type varchar(40), title, body, data jsonb, sent_at, read_at null, dedupe_key varchar UNIQUE`

`dedupe_key` — bir xil xabar ikki marta ketmasligi uchun, masalan `daily:1:2026-10-17`.

### 4.10. `audit_log` (tavsiya)
`id, dealership_id, user_id, action ('sale.create','payment.void',...), entity, entity_id, payload jsonb, created_at`

### 4.11. Bog'lanishlar (sxema)

```
dealerships 1──* users
dealerships 1──* cars 1──* car_expenses
cars 1──0..1 sales (faol)        sales 1──* payments
users 1──* device_tokens         dealerships 1──* notifications
```

---

## 5. API endpointlar (to'liq)

Hamma endpointlar (auth dan tashqari) token talab qiladi va faqat o'z `dealership_id` ma'lumotini qaytaradi.

### 5.1. Mashinalar

| Metod | Yo'l | Tavsif |
|---|---|---|
| GET | `/cars?status=stock&q=kia` | Ro'yxat. `status`: stock / sold / hammasi; `q`: nomi, yili yoki raqami bo'yicha qidiruv |
| GET | `/cars/:id` | Bitta mashina (+ sotilgan bo'lsa `sale` qisqacha) |
| POST | `/cars` | Qo'shish |
| PUT | `/cars/:id` | Tahrirlash (**faqat `stock` holatda**, aks holda 409 "Sotilgan mashinani tahrirlab bo'lmaydi") |
| DELETE | `/cars/:id` | O'chirish (**faqat `stock`**, aks holda 409 "Faqat omborda turgan mashinani o'chirish mumkin"; faqat owner) |
| GET | `/cars/:id/expenses` | Xarajatlar |
| POST | `/cars/:id/expenses` | Xarajat qo'shish `{date, title, amount}` |
| DELETE | `/expenses/:id` | Xarajatni o'chirish |

**POST /cars so'rovi:**
```json
{ "model": "Kia K5 GT-Line", "year": 2023, "plate": "01 K 505 KK" }
```
Ixtiyoriy: `price`, `purchase_price`, `note`, `color`, `vin`, `mileage`, `photo`.

**Mashina javobi:**
```json
{
  "data": {
    "id": 12,
    "model": "Kia K5 GT-Line",
    "year": 2023,
    "plate": "01 K 505 KK",
    "status": "stock",
    "price": 0,
    "purchase_price": 0,
    "mileage": null,
    "color": "",
    "vin": "",
    "photo": "",
    "note": "",
    "created_at": "2026-10-01T10:00:00+05:00",
    "days_in_stock": 16
  }
}
```

### 5.2. Sotuvlar

| Metod | Yo'l | Tavsif |
|---|---|---|
| GET | `/sales?status=active&q=ali` | Ro'yxat (har biriga `summary` qo'shib) |
| GET | `/sales/:id` | Shartnoma + `car` + `payments` + `summary` (jadval bilan) |
| POST | `/sales/preview` | Sotishdan oldin hisob-kitob (saqlamaydi) — tasdiqlash sahifasi uchun |
| POST | `/sales` | Sotish (tranzaksiya) |
| PUT | `/sales/:id/promise` | Va'da sanasi `{promise_date, promise_note}` (null = tozalash) |
| POST | `/sales/:id/cancel` | Sotuvni bekor qilish (faqat owner) |
| GET | `/sales/:id/report-text` | Hisobchiga yuboriladigan matn |

**POST /sales so'rovi (Nasiya):**
```json
{
  "car_id": 12,
  "buyer_name": "Ali Valiyev",
  "buyer_phone": "+998901234567",
  "type": "plan",
  "sale_date": "2026-10-17",
  "price": 310000000,
  "down_payment": 0,
  "months": 2,
  "first_due_date": "2026-11-17",
  "note": ""
}
```

**Naqd:**
```json
{ "car_id": 12, "buyer_name": "Ali Valiyev", "buyer_phone": "", "type": "cash", "sale_date": "2026-10-17", "price": 310000000 }
```

**Server nima qiladi (bitta tranzaksiyada):**
1. Mashina `stock` ekanini tekshiradi va `UPDATE cars SET status='sold' WHERE id=? AND status='stock'`. 0 qator o'zgarsa → **409 "Bu mashina allaqachon sotilgan"** (ikki kishi bir vaqtda sotsa ham himoya).
2. `monthly_payment`, `last_payment`, `financed` ni **serverning o'zi hisoblaydi** (6.1-bo'lim). Ilova yuborgan qiymatlarga ishonmaydi.
3. `sales` ga yozadi.
4. Birinchi to'lovni yozadi:
   - Naqd: `kind='cash'`, `amount = price`.
   - Nasiya va `down_payment > 0`: `kind='down'`, `amount = actual_down_payment ?? down_payment`.
5. Kvitansiya raqami beradi, audit yozadi, push "Yangi sotuv" (boshqa xodimlarga).

**Validatsiya:**
- `buyer_name`: 2–80 belgi, majburiy.
- `buyer_phone`: bo'sh yoki `^\+998\d{9}$`.
- `price` > 0.
- Nasiya: `months` 1…120 (butun son, masalan 1 yoki 2 ham bo'ladi); `0 <= down_payment < price` (aks holda 422 "Boshlang'ich to'lov narxdan kam bo'lishi kerak").
- `first_due_date` >= `sale_date` (bo'lmasa `sale_date + 1 oy`).

**GET /sales/:id javobi (mijoz sahifasi shu bilan chiziladi):**
```json
{
  "data": {
    "id": 7,
    "car_id": 12,
    "car": { "id": 12, "model": "Kia K5 GT-Line", "year": 2023, "plate": "01 K 505 KK" },
    "buyer_name": "Ali Valiyev",
    "buyer_phone": "+998901234567",
    "type": "plan",
    "sale_date": "2026-10-17",
    "price": 310000000,
    "down_payment": 0,
    "actual_down_payment": null,
    "months": 2,
    "first_due_date": "2026-11-17",
    "rate_percent": 0,
    "monthly_payment": 155000000,
    "last_payment": 155000000,
    "financed": 310000000,
    "currency": "UZS",
    "note": "",
    "promise_date": null,
    "promise_note": "",
    "status": "active",
    "created_at": "2026-10-17T11:20:00+05:00",
    "summary": {
      "total": 310000000,
      "paid": 0,
      "remaining": 310000000,
      "overdue_amount": 0,
      "overdue_days": 0,
      "paid_months": 0,
      "is_closed": false,
      "is_overdue": false,
      "progress": 0.0,
      "next": { "number": 1, "due_date": "2026-11-17", "amount": 155000000, "covered": 0, "left": 155000000, "state": "upcoming" },
      "schedule": [
        { "number": 1, "due_date": "2026-11-17", "amount": 155000000, "covered": 0, "left": 155000000, "state": "upcoming" },
        { "number": 2, "due_date": "2026-12-17", "amount": 155000000, "covered": 0, "left": 155000000, "state": "upcoming" }
      ]
    },
    "payments": []
  }
}
```

`state` qiymatlari: `paid` (to'landi, yashil), `partial` (qisman), `overdue` (kechikdi, qizil), `upcoming` (kutilmoqda).

**POST /sales/preview** — `POST /sales` bilan bir xil so'rov; javob: `monthly_payment`, `last_payment`, `financed`, `schedule` (saqlamasdan). Ilovadagi "Sotuv shartnomasi" hujjat sahifasi shu bilan chiziladi.

**POST /sales/:id/cancel** — `{ "reason": "Mijoz qaytardi" }`. Tranzaksiya: sotuv `status='cancelled'`, barcha to'lovlar `is_voided=true` (sabab: "Sotuv bekor qilindi"), mashina `status='stock'`. (Ilovaning lokal versiyasi o'chirib yuboradi; serverda tarix saqlansin.)

### 5.3. To'lovlar

| Metod | Yo'l | Tavsif |
|---|---|---|
| GET | `/sales/:id/payments` | Shartnoma to'lovlari (bekor qilinganlar ham, `is_voided` bilan) |
| POST | `/sales/:id/payments/preview` | `{amount}` → pul qaysi oylarga taqsimlanishi (6.4) |
| POST | `/sales/:id/payments` | To'lov qabul qilish |
| POST | `/payments/:id/void` | To'lovni bekor qilish `{reason}` (faqat owner) |
| GET | `/payments?from=2026-10-01&to=2026-10-31` | Davr bo'yicha barcha to'lovlar (kassa uchun) |
| GET | `/payments/:id/receipt` | Kvitansiya ma'lumoti |

**POST /sales/:id/payments so'rovi:**
```json
{ "amount": 7500000, "date": "2026-10-17", "method": "cash", "note": "" }
```

**Qoidalar:**
- Faqat `active` sotuvga. `amount > 0`.
- `amount <= summary.remaining` (ortiqcha → 422 "Qoldiq qarzdan ko'p summa kiritildi").
- `kind`: sotuv `plan` bo'lsa `installment`; boshlang'ich qarz qolgan bo'lsa ham `installment` sifatida yoziladi (taqsimot avval boshlang'ich qoldig'ini yopadi — 6.3).
- To'lovdan keyin `remaining == 0` bo'lsa sotuv `status='closed'`.
- Javob: yangi `payment` + yangilangan `summary`.
- Push: "To'lov qabul qilindi: Ali Valiyev — 7 500 000 so'm" (boshqa xodimlarga).

**To'lov javobi:**
```json
{
  "data": {
    "payment": {
      "id": 31, "sale_id": 7, "date": "2026-10-17", "amount": 7500000,
      "kind": "installment", "method": "cash", "note": "", "currency": "UZS",
      "exchange_rate": 1, "contract_amount": null, "receipt_number": "KVT-000031",
      "is_voided": false, "void_reason": "", "voided_at": null,
      "created_at": "2026-10-17T12:05:00+05:00"
    },
    "summary": { "...": "6.3 dagi kabi" }
  }
}
```

**Bekor qilish (void):** faqat `kind='installment'` va hali bekor qilinmagan to'lov (ilovada `isDeletable`). `reason` majburiy (3–200 belgi). Sotuv `closed` bo'lsa yana `active` bo'ladi.

### 5.4. Mijozlar va Qarzdorlar

Alohida "clients" jadvali shart emas — mijoz = sotuv (`buyer_name`, `buyer_phone`). Ammo ilova sahifalari uchun tayyor endpointlar:

| Metod | Yo'l | Tavsif |
|---|---|---|
| GET | `/clients` | Mijozlar ro'yxati: oxirgi faollik bo'yicha tartiblangan (oxirgi bekor qilinmagan to'lov sanasi, bo'lmasa sale_date). Har biri: sale_id, buyer_name, buyer_phone, car (model, plate), remaining, is_overdue, last_activity |
| GET | `/debtors` | Qarzdorlar: `overdue` (kechikkanlar, eng ko'p kechikkan birinchi) va `due_today` (bugun to'lov kuni) |

**GET /debtors javobi:**
```json
{
  "data": {
    "overdue_count": 3,
    "overdue_total": 22500000,
    "overdue": [
      { "sale_id": 4, "buyer_name": "Abror Toshmatov", "buyer_phone": "+998935554411",
        "car": { "model": "Chevrolet Cobalt", "plate": "01 A 123 AA" },
        "amount": 7500000, "overdue_days": 10, "promise_date": null }
    ],
    "due_today": [
      { "sale_id": 9, "buyer_name": "Sardor", "buyer_phone": "+998...", "car": { "model": "Gentra", "plate": "" },
        "amount": 5000000 }
    ]
  }
}
```

### 5.5. Kassa (hisobot)

| Metod | Yo'l | Tavsif |
|---|---|---|
| GET | `/reports/cash?date=2026-10-17` | Kassa sahifasining hamma ma'lumoti (bitta so'rov) |
| GET | `/reports/today-payments?date=...` | "Bugun kimdan tushdi" ro'yxati |
| GET | `/reports/month?month=2026-11&mode=plan` | Oy bo'yicha kim to'lashi kerak (`mode=plan` — hammasi, `mode=left` — faqat qolganlar) |
| GET | `/reports/overdue` | Kechikkan to'lovlar ro'yxati |

**GET /reports/cash javobi** (ilovadagi Kassa sahifasi aynan shu bloklardan iborat):
```json
{
  "data": {
    "date": "2026-10-17",
    "street_money": 850000000,
    "today": { "collected": 15000000, "count": 2 },
    "this_month": { "due": 120000000, "left": 45000000 },
    "overdue": { "total": 22500000, "count": 3 },
    "months": [
      { "month": "2026-11", "title": "Noyabr", "amount": 160000000, "count": 6 },
      { "month": "2026-12", "title": "Dekabr", "amount": 155000000, "count": 5 }
    ],
    "cars": { "in_stock": 8, "sold_this_month": 3, "sold_total": 41 }
  }
}
```

Ma'nosi:
- `street_money` ("Ko'chada turgan pul") = barcha faol sotuvlar `summary.remaining` yig'indisi.
- `today.collected` = bugungi sanadagi bekor qilinmagan to'lovlar yig'indisi (barcha turlar).
- `this_month.due` ("Kelishi kerak") = shu oyda `due_date` i tushadigan jadval elementlarining `amount` yig'indisi. Bosilganda `/reports/month?month=joriy&mode=plan` — kim, qancha, to'ladimi.
- `this_month.left` ("Qoldi") = o'sha elementlarning `left` yig'indisi. Bosilganda `mode=left` — kimda qoldi.
- `overdue` = kechikkan elementlar (o'tgan oylar). **Diqqat:** shu oyning kechikkan elementi faqat "Kechikkan" qatorda hisoblanadi, ikki marta emas.
- `months` = keyingi oylar bo'yicha kelishi kerak pul (`left` yig'indisi), har bir qator bosilganda `/reports/month`.

**GET /reports/month javobi qatori:**
```json
{ "sale_id": 7, "buyer_name": "Ali Valiyev", "car": {"model": "Kia K5", "plate": "01 K 505 KK"},
  "due_date": "2026-11-17", "amount": 155000000, "left": 155000000, "overdue": false }
```

### 5.6. Sozlamalar

| Metod | Yo'l | Tavsif |
|---|---|---|
| GET | `/settings` | `{accountant_phone, reminder_enabled, reminder_time, dealership_name}` |
| PUT | `/settings` | Yangilash (faqat owner) |

### 5.7. Push qurilmalari va xabarlar

| Metod | Yo'l | Tavsif |
|---|---|---|
| POST | `/devices` | `{token, platform, app_version}` — login dan keyin va token yangilanganda |
| DELETE | `/devices/:token` | Logout da |
| GET | `/notifications?page=1` | Xabarlar tarixi |
| POST | `/notifications/:id/read` | O'qildi |

### 5.8. Ko'chirish (lokal bazadan serverga)

Hozirgi foydalanuvchilarning ma'lumoti telefonda. Birinchi marta serverga ulanganda:

| Metod | Yo'l | Tavsif |
|---|---|---|
| POST | `/sync/import` | `{cars: [...], sales: [...], payments: [...], expenses: [...]}` — lokal ID lar bilan. Server yangi ID beradi va `{id_map: {cars: {"3": 51}, sales: {...}, payments: {...}}}` qaytaradi. Bir martalik, tranzaksiyada. Takror yuborilsa (idempotent) dublikat yaratmasin — `client_uuid` yoki (dealership_id, local_id) bo'yicha |

Maydonlar 4-bo'limdagi bilan bir xil (ilova SQLite ustunlari aynan shular: `lib/data/datasources/local_database.dart`).

---

## 6. Biznes-mantiq (formulalar — aniq shunday bo'lishi shart)

### 6.1. Nasiya hisobi (foizsiz)

```
remainder = max(0, price - down_payment)          // qoldiq qarz
financed  = remainder                              // foiz yo'q (rate_percent = 0)
monthly   = floor(financed / months / 1000) * 1000 // 1000 so'mga yaxlitlab pastga
if monthly == 0: monthly = floor(financed / months)
last      = financed - monthly * (months - 1)      // oxirgi oy qoldig'ini oladi
total     = down_payment + financed                // shartnoma jami
```
Misol: price 310 000 000, down 0, months 2 → monthly 155 000 000, last 155 000 000.
Misol: price 100 000 000, down 10 000 000, months 7 → remainder 90 000 000, monthly 12 857 000, last 12 858 000.

### 6.2. To'lov jadvali (sanalar)

```
first_due = first_due_date ?? (sale_date + 1 oy)
due(n)    = first_due + (n-1) oy     // n = 1..months
```
Oy oxiri: 31-yanvar + 1 oy → 28/29-fevral (oyning oxirgi kuniga suriladi, keyingi oyga o'tib ketmaydi).
`amount(n) = (n == months) ? last_payment : monthly_payment`.

### 6.3. Qarz va holat hisobi (summary)

Faqat `is_voided = false` to'lovlar hisoblanadi; summa = `contract_amount ?? amount`.

```
down_paid, installment_paid, cash_paid  — kind bo'yicha yig'indilar
paid      = down_paid + installment_paid + cash_paid
total     = (type == plan) ? down_payment + financed : price
remaining = max(0, total - paid)

// Boshlang'ich to'lov kam berilgan bo'lsa (actual_down_payment < down_payment):
shortfall        = plan && actual_down_payment != null ? max(0, down_payment - actual_down_payment) : 0
extra_down_paid  = actual_down_payment != null ? max(0, down_paid - actual_down_payment) : 0
left_shortfall   = max(0, shortfall - extra_down_paid)
from_installment = min(installment_paid, left_shortfall)
credit           = installment_paid - from_installment     // oylarga taqsimlanadigan pul
unpaid_shortfall = left_shortfall - from_installment
if unpaid_shortfall > 0 and today > sale_date: overdue += unpaid_shortfall, first_overdue = sale_date

// Oylar bo'yicha FIFO (eng birinchi oydan boshlab yopiladi):
for n in 1..months:
    covered = min(amount(n), credit); credit -= covered
    state = covered >= amount(n)      ? paid
          : due(n) < today            ? overdue
          : covered > 0               ? partial
          :                             upcoming
    if state == overdue: overdue_amount += amount(n) - covered; first_overdue ??= due(n)
    next = birinchi paid bo'lmagan element

overdue_days = first_overdue ? (today - first_overdue) kunlarda : 0
paid_months  = paid holatdagi oylar soni
is_closed    = remaining == 0
progress     = total == 0 ? 1 : paid / total
```
`today` — Toshkent vaqti bo'yicha bugungi sana. **Kechikish = to'lov kuni o'tib ketgan va to'liq yopilmagan.** To'lov kunining o'zida "bugun to'laydi" (kechikkan emas).

Bu funksiya bitta joyda (`SaleSummaryService`) yozilsin va hamma endpointlar (sales, debtors, reports, notifications) undan foydalansin. Unit test majburiy (Flutterdagi `lib/domain/logic/installment.dart` bilan bir xil natija).

### 6.4. To'lov taqsimoti (preview)

To'lov qabul qilishdan oldin: pul avval boshlang'ich qoldig'iga, keyin jadvaldagi `left > 0` oylarga tartib bilan:
```json
[ { "label": "Kechikkan 1-oy to'lovi", "amount": 7500000, "is_overdue": true, "is_fully_covered": true },
  { "label": "2-oy to'lovi", "amount": 2500000, "is_overdue": false, "is_fully_covered": false } ]
```

### 6.5. Boshqa qoidalar

- Sotilgan mashinani tahrirlash/o'chirish mumkin emas (409).
- Bitta mashina bir vaqtda faqat bitta faol sotuvda.
- To'lov o'chirilmaydi — faqat void (sabab, kim, qachon).
- Shartnoma shartlari sotuvdan keyin o'zgarmaydi (faqat `promise_date/promise_note`, `note`, `buyer_phone` tahrir qilinishi mumkin).
- Kvitansiya raqami: `KVT-` + diler ichida ketma-ket 6 xonali raqam (`KVT-000031`). DB sequence yoki `dealerships.receipt_counter` (row lock bilan).

---

## 7. Bildirishnomalar (Notification)

Hozir ilova eslatmalarni telefonning o'zida (`flutter_local_notifications`) rejalashtiradi. Server bilan **Firebase Cloud Messaging (FCM)** orqali push yuboriladi. Lokal eslatmalar internet bo'lmaganda zaxira sifatida qoladi.

### 7.1. Xabar turlari

| type | Qachon | Kimga | Sarlavha / matn (misol) |
|---|---|---|---|
| `daily_due` | Har kuni `reminder_time` da (default 09:00, Toshkent), agar bugun to'lov kuni bo'lganlar bor bo'lsa | Dilerning barcha faol foydalanuvchilari | **"Bugun 3 kishi to'lashi kerak"** / "Ali Valiyev — 7 500 000 so'm\nSardor — 5 000 000 so'm\nva yana 1 kishi" |
| `daily_overdue` | Har kuni o'sha vaqtda, kechikkanlar bo'lsa (daily_due bilan birlashtirish mumkin: matn oxiriga "Kechikkan: ...") | Hammasi | 1 kishi: **"Abror Toshmatovning to'lovi kechikyapti"** / "10 kun · 7 500 000 so'm. Qo'ng'iroq qiling". Ko'p: **"3 kishining to'lovi kechikyapti"** / har biri: "Ism — N kun, summa" (eng ko'pi 3 ta), "Jami X so'm" |
| `promise_today` | Va'da sanasi bugun bo'lsa (09:00) | Hammasi | "Ali Valiyev bugun to'lashga va'da bergan" / "Qarz: 7 500 000 so'm" |
| `payment_received` | To'lov qabul qilinganda (darhol) | Qabul qilgan xodimdan boshqa hamma | "To'lov qabul qilindi" / "Ali Valiyev — 7 500 000 so'm (Naqd)" |
| `payment_voided` | To'lov bekor qilinganda | Owner(lar) | "To'lov bekor qilindi" / "Ali Valiyev — 7 500 000 so'm. Sabab: ..." |
| `sale_created` | Yangi sotuv | Sotgan xodimdan boshqa hamma | "Yangi sotuv" / "Kia K5 — Ali Valiyev, Nasiya 2 oy" |
| `sale_closed` | Qarz to'liq yopilganda | Hammasi | "Qarz yopildi" / "Ali Valiyev to'liq to'ladi" |

Qoidalar:
- Ro'yxatda eng ko'pi **3 ta ism**, qolgani "va yana N kishi".
- Pul formati: `7 500 000 so'm` (bo'shliq bilan, "so'm").
- Xabar yo'q kunlarda push yuborilmaydi.
- Bir kunda bir turdagi xabar bir marta (`dedupe_key = "daily:{dealership_id}:{YYYY-MM-DD}"`).
- `reminder_enabled = false` bo'lsa kunlik xabarlar yuborilmaydi.

### 7.2. Texnik amalga oshirish

- `@nestjs/schedule` bilan **har 5 daqiqada** cron: `reminder_time` i shu 5 daqiqalik oralig'iga tushgan dilerlarni topadi → summary hisoblaydi → xabar yasaydi → FCM.
- FCM: `firebase-admin` → `messaging().sendEachForMulticast({tokens, notification:{title, body}, data:{...}, android:{priority:'high', notification:{channelId:'reminders'}}})`.
- FCM `registration-token-not-registered` xatosi kelsa — tokenni `device_tokens` dan o'chiring.
- Har yuborilgan xabar `notifications` jadvaliga yoziladi.

### 7.3. Push `data` maydoni (ilova bosilganda qaysi sahifani ochishini biladi)

```json
{ "type": "daily_overdue", "screen": "debtors" }
{ "type": "payment_received", "screen": "contract", "sale_id": "7" }
{ "type": "daily_due", "screen": "report" }
```
(`data` ichidagi qiymatlar FCM talabi bo'yicha string.)
`screen`: `debtors` (Mijozlar → Qarzdorlar), `contract` (mijoz sahifasi, `sale_id` bilan), `report` (Kassa), `cars`.

### 7.4. Mijozga SMS eslatma (ixtiyoriy, 2-bosqich)

O'zbekistonda SMS uchun **Eskiz.uz** yoki **Play Mobile** API. Masalan to'lov kunidan 1 kun oldin mijozga: "Hurmatli Ali Valiyev, ertaga 17-noyabr Kia K5 uchun 155 000 000 so'm to'lov kuni. Avto Lux". Sozlamada yoqish/o'chirish (`client_sms_enabled`), shablon ilovadagi `reminderText` (`lib/domain/logic/insights.dart`) ga o'xshash.

---

## 8. Hisobchiga yuborish

Hozir ilova matnni o'zi tuzib SMS/Telegram ilovasini ochadi (backend shart emas). Backend tomonda:
- `GET /sales/:id/report-text` — tayyor matn (ilovadagi `saleReport` kabi):
```
Yangi sotuv — Avto Lux
Sana: 17.10.2026
Xaridor: Ali Valiyev, +998 90 123 45 67
Mashina: Kia K5 GT-Line, 2023, 01 K 505 KK
To'lov: Nasiya, 2 oy
Narxi: 310 000 000 so'm
Boshlang'ich: 0 so'm
Har oy: 155 000 000 so'm
Qoldiq: 310 000 000 so'm
```
- Ixtiyoriy: Telegram bot (`TELEGRAM_BOT_TOKEN`) — `accountant_telegram_chat_id` bo'lsa, har sotuv/to'lovda avtomatik yuborish.

---

## 9. Ilova sahifalari ↔ endpointlar (qaysi ekran nimani chaqiradi)

| Ilova sahifasi | So'rovlar |
|---|---|
| Kirish | `POST /auth/login` → `POST /devices` |
| Mashinalar (1-tab) | `GET /cars?status=stock` ; "+" → `POST /cars` |
| Mashina sahifasi | `GET /cars/:id` ; tahrir `PUT /cars/:id` ; o'chirish `DELETE /cars/:id` |
| Sotish (2-tab) | `GET /cars?status=stock` (tanlash) → `POST /sales/preview` (Sotuv shartnomasi hujjati) → `POST /sales` → `GET /sales/:id/report-text` |
| Mijozlar (3-tab) → Mijozlar | `GET /clients` |
| Mijozlar → Qarzdorlar | `GET /debtors` |
| Mijoz sahifasi | `GET /sales/:id` ; to'lov `POST /sales/:id/payments/preview` → `POST /sales/:id/payments` ; bekor `POST /payments/:id/void` ; va'da `PUT /sales/:id/promise` |
| Kassa (4-tab) | `GET /reports/cash` ; "Bugun" kartasi → `/reports/today-payments` ; "Kelishi kerak"/"Qoldi" → `/reports/month?mode=plan|left` ; oy qatori → `/reports/month?month=...` ; "Kechikkan" → `/reports/overdue` |
| Sozlamalar | `GET/PUT /settings`, `PUT /auth/password`, `POST /auth/logout` |

Hamma ro'yxatlar dastlab to'liq qaytarilishi mumkin (bitta dilerda yuzlab yozuv). `?page=&limit=` ni qo'llab-quvvatlang (default limit 100), `meta: {page, limit, total}`.

---

## 10. Texnik talablar

- **Stack:** NestJS 10 + TypeScript, PostgreSQL 16, Prisma, JWT, class-validator, Swagger (`/docs`), firebase-admin, @nestjs/schedule, @nestjs/throttler, helmet, pino logger.
- **Struktura:** `auth`, `users`, `dealerships`, `cars`, `expenses`, `sales`, `payments`, `reports`, `notifications`, `devices`, `sync`, `common` (guards, filters, `SaleSummaryService`).
- **Tenant izolyatsiyasi:** har so'rovda `dealership_id` tokendan olinadi; boshqa dilerning ID si so'ralsa → 404.
- **Tranzaksiyalar:** sotuv yaratish, to'lov, void, sotuvni bekor qilish — `prisma.$transaction` va row lock (`SELECT ... FOR UPDATE` sale qatori).
- **Global exception filter:** hamma xatoni `{message, errors}` ko'rinishiga keltiradi.
- **Pul:** Prisma `BigInt` → JSON da oddiy son (`Number`) qilib serialize qiling (summalar 2^53 dan kichik).
- **Sana:** `date` ustunlar `"YYYY-MM-DD"` string sifatida qaytsin (vaqt zonasi siljishi bo'lmasin).
- **Muhit o'zgaruvchilari (.env.example):**
```
DATABASE_URL=postgresql://avto:avto@localhost:5432/avtohisob
JWT_SECRET=...
JWT_REFRESH_SECRET=...
JWT_EXPIRES_IN=1d
JWT_REFRESH_EXPIRES_IN=30d
TZ=Asia/Tashkent
FIREBASE_PROJECT_ID=...
FIREBASE_CLIENT_EMAIL=...
FIREBASE_PRIVATE_KEY=...
TELEGRAM_BOT_TOKEN=          # ixtiyoriy
ESKIZ_EMAIL= / ESKIZ_PASSWORD=   # ixtiyoriy
PORT=3000
```
- **Deploy:** Docker (api + postgres), HTTPS (nginx + Let's Encrypt), kunlik `pg_dump` zaxira.
- **Seed:** demo diler `+998940090356` / `7777` va bir nechta mashina, sotuv (biri kechikkan) — ilovadagi demo bilan bir xil.

---

## 11. Qabul qilish (tekshiruv ro'yxati)

- [ ] Register/login +998 telefon va 4 xonali PIN bilan; 5 xato urinishda blok.
- [ ] Mashina qo'shish (nomi, yili, raqami), tahrir/o'chirish faqat omborda.
- [ ] Naqd sotuv: mashina `sold`, `cash` to'lov = narx, qarz 0.
- [ ] Nasiya 1 oy va 2 oy: jadval to'g'ri, summalar 6.1 bo'yicha.
- [ ] Bir mashinani ikki marta sotishga urinish → 409.
- [ ] Qisman to'lov → oy `partial`; muddati o'tsa `overdue`, kunlar soni to'g'ri.
- [ ] To'lov void → summary qayta hisoblanadi, kassada ko'rinmaydi.
- [ ] Sotuvni bekor qilish → mashina omborga qaytadi.
- [ ] `/reports/cash`: bugun tushgan, ko'chadagi pul, shu oy kelishi kerak/qoldi, kechikkan — ikki marta sanalmaydi.
- [ ] `/debtors`: kechikkanlar va bugun to'laydiganlar.
- [ ] Kunlik push 09:00 da keladi, bir kunda bir marta; bosilganda kerakli sahifa ochiladi.
- [ ] Boshqa dilerning ma'lumoti hech qayerda ko'rinmaydi.
- [ ] Swagger `/docs` da hamma endpoint va misollar bor; summary hisobi uchun unit testlar o'tadi.

---

## 12. Flutter tomonda keyin nima o'zgaradi (ma'lumot uchun)

Backend tayyor bo'lgach ilovada: `PaymentModel`/`SaleModel` ga yangi maydonlar (`receipt_number`, `is_voided`, `void_reason`, `actual_down_payment`, `promise_date`, `status`) qo'shiladi, `injection.dart` da `Remote*Repository` yoqiladi, `firebase_messaging` ulanib `POST /devices` chaqiriladi, birinchi kirishda `POST /sync/import` bilan lokal ma'lumot serverga ko'chiriladi. Bu ishni Flutter tomonda men (ilova egasi) qilaman — backend yuqoridagi shartnomaga (maydon nomlari va javob formati) aniq amal qilsa yetarli.
