# Backend vazifasi v1.7 — mashinaning eski egasi va yangi egasi pasporti

## Nima o'zgaryapti (biznes logika)

Avtosalon mashinani **kimdandir sotib oladi**, keyin **boshqa odamga sotadi**. Endi ikkala odamning ham rasmiy
ma'lumotlari serverda saqlanishi kerak:

1. **Mashina olinganda** (`POST /cars`) — mashinaning **rasmiy egasi** (kimdan olindi) ma'lumotlari kiritiladi:
   ism, telefon, pasport/ID-karta raqami, JShShIR, pasportning old va orqa tomoni rasmi.
2. **Mashina sotilganda** (`POST /sales`) — **yangi egasi** (xaridor) ma'lumotlari kiritiladi: ism, telefon,
   pasport raqami, JShShIR, pasport rasmlari. *(Bu qism allaqachon ishlaydi — v1.4.)*
3. **Mijozlar bo'limida** (sotuv kartasi, `GET /sales`, `GET /sales/:id`) ikkalasi ham ko'rinishi kerak:
   - **Eski egasi** (mashina kimdan olingan) — ism, telefon, pasport, JShShIR, rasmlar;
   - **Yangi egasi** (kimga sotildi) — ism, telefon, pasport, JShShIR, rasmlar.

## Hozirgi muammo

Mobil ilova `POST/PUT /cars` da `seller_passport` va `seller_pinfl` ni yuboradi, lekin keyin `GET /cars` da ular
bo'sh keladi: server bu maydonlarni saqlamayapti yoki qaytarmayapti. Natijada mashina kartasida eski egasining
pasporti ko'rinmayapti. `/cars/:id/passport-photo` va `/cars/:id/passport-photo-back` yo'llari serverda bor —
ularning ishlashini ham tekshiring.

## 1. `cars` jadvali — rasmiy egasi (sotuvchi)

Yangi ustunlar (bor bo'lsa — faqat tekshiring):

| Ustun | Tur | Qoida |
|---|---|---|
| `seller_name` | `varchar(80) not null default ''` | bor (v1.6) |
| `seller_phone` | `varchar(13) not null default ''` | `^\+998\d{9}$` yoki `''` (v1.6) |
| `seller_passport` | `varchar(9) not null default ''` | `^[A-Z]{2}[0-9]{7}$` yoki `''` |
| `seller_pinfl` | `varchar(14) not null default ''` | `^[1-6][0-9]{13}$` yoki `''` |
| `seller_passport_photo` | fayl yo'li, `''` default | oldi tomoni |
| `seller_passport_photo_back` | fayl yo'li, `''` default | orqa tomoni |

Migratsiya: eski yozuvlarga `''` qo'yilsin, hech narsa buzilmasin.

## 2. Mashina endpointlari

- `POST /cars`, `PUT /cars/:id` — ixtiyoriy `seller_name`, `seller_phone`, `seller_passport`, `seller_pinfl`
  qabul qilsin va **saqlasin**. Maydon yuborilmasa — eski qiymat qoladi. Noto'g'ri format → 422 (qaysi maydon
  xato ekani `message` da).
  - DTO'da `whitelist` ishlatilsa, bu maydonlar `CreateCarDto` / `UpdateCarDto` ga qo'shilganiga ishonch hosil qiling —
    aks holda ular jimgina tashlab yuboriladi (hozirgi xato shu bo'lishi mumkin).
- Sotilgan mashinada ham `seller_*` maydonlarini tahrirlash mumkin bo'lsin (boshqa maydonlar — eski qoida).
- `POST /cars/:id/passport-photo` va `POST /cars/:id/passport-photo-back` — `multipart/form-data`, fayl maydoni
  `photo`, jpeg/png/webp, 8 MB gacha. Javob — yangilangan mashina.
- `GET /cars/:id/passport-photo` va `GET /cars/:id/passport-photo-back` — **faqat Bearer token bilan**, rasm
  faylini qaytaradi (yo'q bo'lsa 404). Rasm ochiq `/uploads` orqali berilmasin — bu shaxsiy hujjat.
- `GET /cars` (ro'yxat, `status=all` bilan ham) va `GET /cars/:id` javobida **har doim** quyidagilar bo'lsin:

```json
{
  "id": "…", "model": "Cobalt", "plate": "01A123BC", "year": 2021, "price": 120000000, "status": "stock",
  "seller_name": "Aliyev Vali",
  "seller_phone": "+998901234567",
  "seller_passport": "AD1234567",
  "seller_pinfl": "50208037340059",
  "seller_passport_photo": "/cars/{id}/passport-photo",
  "seller_passport_photo_back": "/cars/{id}/passport-photo-back"
}
```

Rasm yo'q bo'lsa `seller_passport_photo` = `""`.

## 3. Sotuvda ikkala ega (Mijozlar bo'limi uchun)

Mijozlar bo'limi `GET /sales` dan quriladi. Har bir sotuvda hozir `car: { id, model, plate, year }` keladi.
Shunga **eski egasi** ma'lumotini qo'shing.

Muhim: sotuv paytida eski egasi ma'lumoti **sotuvga nusxa (snapshot) qilib yozilsin**. Keyin mashina kartasi
tahrirlansa ham, tuzilgan shartnomadagi "kimdan olingan" ma'lumoti o'zgarmasin.

`sales` jadvaliga yangi ustunlar (`POST /sales` paytida mashinaning `seller_*` qiymatlaridan nusxa olinadi):
`prev_owner_name`, `prev_owner_phone`, `prev_owner_passport`, `prev_owner_pinfl`. Rasmlar uchun nusxa shart emas —
mashinaning rasm yo'llari ishlatiladi.

`GET /sales`, `GET /sales/:id` javobi:

```json
{
  "id": "…",
  "car": { "id": "…", "model": "Cobalt", "plate": "01A123BC", "year": 2021 },

  "previous_owner": {
    "name": "Aliyev Vali",
    "phone": "+998901234567",
    "passport_number": "AD1234567",
    "passport_pinfl": "50208037340059",
    "passport_photo": "/cars/{car_id}/passport-photo",
    "passport_photo_back": "/cars/{car_id}/passport-photo-back"
  },

  "buyer_name": "Karimov Ali",
  "buyer_phone": "+998911234567",
  "passport_number": "AB7654321",
  "passport_pinfl": "31234567890123",
  "passport_photo": "/sales/{id}/passport-photo",
  "passport_photo_back": "/sales/{id}/passport-photo-back"
}
```

- Yangi egasi maydonlari (`buyer_*`, `passport_*`) — **o'zgarmaydi**, eski formatda qoladi (ilova va veb ularni
  ishlatadi).
- `previous_owner` — yangi obyekt. Ma'lumot yo'q bo'lsa ham obyekt kelsin, ichida `""` qiymatlar bilan.
- Eski sotuvlar (snapshot yo'q): `previous_owner` mashinaning hozirgi `seller_*` qiymatlaridan to'ldirilsin.
- `GET /clients` bo'lsa — u ham har bir sotuv uchun shu `previous_owner` ni qaytarsin.
- `PUT /cars/:id` da sotuvchi ma'lumoti o'zgartirilsa va mashina hali sotilmagan bo'lsa — hech qanday sotuv
  yangilanmaydi (snapshot faqat sotuv paytida olinadi).

## 4. `POST /sales/legacy` — Avvalgi mashina (arxiv sotuv, bitta so'rovda)

Ilovadan oldin daftarda nasiyaga sotilgan mashina, uning eski egasi (sotuvchi), yangi egasi (xaridor) va oyma-oy jadval bitta so'rovda yaratiladi:

```json
POST /sales/legacy
{
  "car": {
    "model": "Labo", "year": 2020, "plate": "01A123BC", "price": 5000,
    "seller_name": "Anvar", "seller_phone": "+998901112233",
    "seller_passport": "AA1112233", "seller_pinfl": "31234567890124"
  },
  "sale": {
    "buyer_name": "Azizbek", "buyer_phone": "+998901234567",
    "passport_number": "AD1234567", "passport_pinfl": "50208037340059",
    "sale_date": "2023-01-15", "price": 5000, "down_payment": 4000,
    "months": 4, "first_due_date": "2023-02-15"
  },
  "schedule": [
    { "due_date": "2023-02-15", "amount": 400, "paid": true },
    { "due_date": "2023-03-15", "paid": true },
    { "due_date": "2023-04-15" },
    { "due_date": "2023-05-15" }
  ]
}
```

### Qoidalar va hisob-kitob:
1. `car` obyektidagi mashina avtomatik ravishda `status: "sold"` holatida saqlanadi. `seller_passport` va `seller_pinfl` ham `cars` jadvaliga yoziladi.
2. `sale` — sotuv ma'lumotlari (`is_legacy: true`). `sale_date` 2023-01-01 dan bugungacha bo'lgan sana bo'lishi mumkin.
3. `schedule` ichida `amount` ixtiyoriy: bo'sh oylarga qoldiqning (`price - down_payment - sum(aniq kiritilgan summa)`) taqsimlanmagan qismi teng bo'linadi. Summalar yig'indisi qoldiqqa qat'iy teng bo'lishi shart emas (daftardagi summa saqlanadi).
4. Kelajakdagi oyni `paid: true` qilib bo'lmaydi (xato → 422). O'tgan oy `paid: true` bo'lsa, avtomatik to'lov sifatida yoziladi.
5. Javobda yaratilgan sotuv va mashina id si qaytsin:
```json
{
  "success": true,
  "data": {
    "id": "uuid-sale-id",
    "car_id": "uuid-car-id"
  }
}
```
Mobil ilova shu javobdan so'ng xaridor rasmlarini `POST /sales/{id}/passport-photo(-back)` ga, sotuvchi rasmlarini `POST /cars/{car_id}/passport-photo(-back)` ga yuklaydi.

## 5. Xavfsizlik

- Pasport raqami, JShShIR va rasmlar faqat shu salonning (shu `dealer`/foydalanuvchi) tokeni bilan ko'rinsin.
  Boshqa salonning mashinasi/sotuvi so'ralsa — 404.
- Loglarga pasport raqami va JShShIR yozilmasin.
- Mashina o'chirilsa, pasport rasm fayllari ham o'chirilsin.

## 6. Tekshirish ro'yxati (topshirishdan oldin)

- [ ] `POST /cars` `seller_passport` va `seller_pinfl` bilan → 201; `GET /cars` va `GET /cars/:id` ularni qaytaradi.
- [ ] Noto'g'ri `seller_passport` (`"AD12"`) yoki `seller_pinfl` (`"123"`) → 422.
- [ ] `PUT /cars/:id` ularsiz yuborilsa — eski qiymatlar o'chib ketmaydi.
- [ ] `POST /cars/:id/passport-photo` va `-back` → rasm saqlanadi; `GET /cars` da yo'l keladi; tokensiz `GET` → 401.
- [ ] Mashina sotiladi (`POST /sales`) → `GET /sales/:id` da `previous_owner` to'la, `buyer_*` / `passport_*`
      ham to'la.
- [ ] Sotuvdan keyin mashinaning `seller_name` tahrirlanadi → `GET /sales/:id` dagi `previous_owner.name`
      o'zgarmaydi.
- [ ] `POST /sales/legacy` — arxiv mashina, sotuv va jadvalni bitta so'rovda yaratadi, `data.id` va `data.car_id` qaytaradi.
- [ ] Eski sotuv (v1.7 dan oldingi) → `previous_owner` mashina ma'lumotidan to'ldirilgan.
- [ ] Swagger yangilangan: `CreateCarDto`, `UpdateCarDto`, sotuv javobidagi `previous_owner`, `POST /sales/legacy`.

Tayyor bo'lgach versiyani (`v1.7`) va o'zgargan endpointlar ro'yxatini yozib yuboring — mobil ilova va vebda
"Eski egasi / Yangi egasi" kartalari shu ma'lumotga ulanadi.
