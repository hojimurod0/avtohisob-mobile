# AvtoHisob backend — v1.4 vazifalari (pasport va bildirishnomalar)

Mobil ilova 1.4.0 va sayt shu o'zgarishlar bilan chiqdi. Backend tayyor bo'lguncha ikkalasi ham vaqtinchalik
yechim bilan ishlaydi (pastda yozilgan). Eski endpointlar va javoblar **buzilmasin**.

Umumiy qoidalar o'zgarmaydi: `{ "data": ... }` javob, `snake_case`, sanalar `YYYY-MM-DD`, xatolar o'zbekcha,
har bir so'rov faqat o'z dilerligi (`dealership_id`) ma'lumotini ko'radi.

---

## 1. Sotuvda mijoz pasporti

### 1.1. Ma'lumotlar bazasi (`sales`)

| Ustun | Turi | Izoh |
|---|---|---|
| `passport_number` | `varchar(9) default ''` | ID-karta / pasport: 2 lotin harfi + 7 raqam, masalan `AD1234567` |
| `passport_pinfl` | `varchar(14) default ''` | JShShIR (shaxsiy raqam): 14 raqam, masalan `50208037340059` |
| `passport_photo` | `varchar default ''` | Bu ustun TZ da bor edi. Endi rasm yuklanganda to'ldiriladi |

Rasm fayli diskda yoki obyekt omborida (S3/MinIO) saqlanadi, bazada faqat yo'li turadi. Rasm **ochiq URL bo'lmasin**:
bu shaxsiy hujjat, uni faqat avtorizatsiyali so'rov bilan berish kerak.

### 1.2. `POST /sales` — yangi ixtiyoriy maydonlar

```json
{ "passport_number": "AD1234567", "passport_pinfl": "50208037340059" }
```

Tekshiruv (har biri ixtiyoriy, lekin yuborilgan bo'lsa to'g'ri bo'lishi shart, aks holda **422**):
- `passport_number`: avval bo'shliqlar olib tashlanadi va katta harfga o'tkaziladi, keyin `^[A-Z]{2}[0-9]{7}$`.
  Xato matni: `"Karta raqami: 2 ta harf va 7 ta raqam (masalan: AD1234567)"`.
- `passport_pinfl`: `^[1-6][0-9]{13}$`. Xato matni: `"JShShIR 14 ta raqamdan iborat bo‘lishi kerak"`.
- Bo'sh satr (`""`) yoki maydon yo'qligi — xato emas.

`GET /sales`, `GET /sales/:id` javobiga qo'shiladi: `passport_number`, `passport_pinfl`, `passport_photo`.

### 1.3. `PUT /sales/:id/passport` — sotuvdan keyin tahrirlash

Body: `{ "passport_number": "...", "passport_pinfl": "..." }`. Tekshiruv 1.2 dagi bilan bir xil.
Javob: yangilangan sotuv.

### 1.4. `POST /sales/:id/passport-photo` — pasport rasmini yuklash (mobil ilova ishlatadi)

- `multipart/form-data`, fayl maydoni: **`photo`**.
- Ruxsat etilgan turlar: `image/jpeg`, `image/png`, `image/webp`. Hajmi 8 MB gacha. Boshqasi bo'lsa **422**:
  `"Rasm JPG/PNG formatda va 8 MB dan kichik bo'lishi kerak"`.
- Bekor qilingan sotuvga rasm yuklab bo'lmaydi (**409**).
- Qayta yuklansa eski fayl o'chiriladi va o'rniga yangisi yoziladi.
- Rasm saqlangach `sales.passport_photo = "/sales/{id}/passport-photo"` qilinadi. Bu nisbiy API yo'li bo'lib,
  mobil ilova va sayt shu manzildan rasmni o'qiydi.
- Javob:
  ```json
  { "data": { "passport_photo": "/sales/7b1c…/passport-photo" } }
  ```

### 1.5. `GET /sales/:id/passport-photo` — rasmni olish

- Avtorizatsiya talab qilinadi (`Authorization: Bearer …`), faqat o'z dilerligining sotuvi.
- Javob — rasmning o'zi (binary), to'g'ri `Content-Type` bilan, `Cache-Control: private, max-age=3600`.
- Rasm yo'q bo'lsa **404**.

### 1.6. Bekor qilish

`POST /sales/:id/cancel` qilinganda pasport rasmi fayli ham o'chirilsin (shaxsiy ma'lumot saqlanib qolmasin).

### 1.7. Hozirgi vaqtinchalik yechim (ko'chirish skripti uchun)

- **Sayt** backend bu maydonlarni bilmaguncha ularni shartnoma izohiga belgi qilib yozadi:
  `[[PASPORT AD1234567;50208037340059]]`.
  Bir martalik skript yozing: izohida shu belgi bor sotuvlarda raqamlarni `passport_number` / `passport_pinfl` ga
  o'tkazsin va belgini izohdan olib tashlasin. Qayta ishga tushirilsa hech narsani buzmasin.
- **Mobil ilova** rasmni sotuvdan keyin darhol `POST /sales/:id/passport-photo` ga yuboradi. Endpoint yo'q bo'lsa
  (404) rasm faqat o'sha telefonda qoladi. Endpoint ishga tushgach yangi sotuvlarning rasmi serverga tushadi va
  saytda ham ko'rinadi.
- Backend tayyor bo'lgach saytda `.env` ichida `VITE_API_PASSPORT=1` qilinadi.

---

## 2. Bildirishnomalar: bir mijozning ketma-ket to'lovlari

Mobil ilova va sayt bir mijozning (bir shartnomaning) **bir kundagi** to'lov xabarlarini o'zi bitta kartaga
yig'adi. Kartani bosganda to'lovlar ketma-ketligi ochiladi, pastida "Mijoz kartasi" tugmasi turadi. Buning ishlashi
uchun backenddan quyidagilar kerak:

1. `GET /notifications` dagi har bir to'lov xabarida **`type = "payment"`** (bekor qilingani `payment_voided`),
   **`sale_id`** va aniq vaqt bilan **`created_at`** (ISO 8601) bo'lishi shart.
2. Push (FCM) yuborishda:
   - `data` ichida `type`, `sale_id` bo'lsin (ilova shu ikkisi bo'yicha guruhlaydi).
   - Android uchun `android.notification.tag = "payment-{sale_id}-{YYYY-MM-DD}"` va
     `android.collapse_key = "payment-{sale_id}"` qo'ying. Shunda ilova yopiq turganda ham bir mijozning yangi
     to'lovi telefondagi oldingi xabarning **o'rnini egallaydi**, ustma-ust 5 ta alohida xabar chiqmaydi.
   - Shu kunda shu shartnomaga bir nechta to'lov bo'lsa, push matni:
     sarlavha `"{Mijoz ismi}: {N} ta to'lov"`, matn `"Bugun jami {summa} to'landi"`.
3. Ixtiyoriy (tavsiya): `GET /notifications?group=payments` qo'shing. U bir shartnomaning bir kundagi to'lovlarini
   bitta yozuvga yig'ib qaytarsin:
   ```json
   { "id": "…", "type": "payment_group", "sale_id": "…", "created_at": "…", "count": 3,
     "total": 1500, "items": [ { "id", "amount", "date", "created_at", "receipt_number" } ] }
   ```
   Hozircha ilovalar guruhlashni o'zi qiladi, shuning uchun bu shoshilinch emas.

---

## 3. Testlar (majburiy)

- `POST /sales`: noto'g'ri `passport_number` (`AD12`, `1D1234567`, `ADX234567`) → 422; to'g'risi saqlanadi va
  `GET /sales/:id` da qaytadi; kichik harf bilan yuborilgani (`ad1234567`) katta harfga o'tadi.
- `POST /sales`: `passport_pinfl` 13 raqam, harf aralash, `7…` bilan boshlangani → 422.
- Rasm yuklash: jpeg → 200 va `passport_photo` to'ldiriladi; 9 MB → 422; pdf → 422; boshqa dilerlik sotuvi → 404;
  bekor qilingan sotuv → 409.
- `GET /sales/:id/passport-photo`: tokensiz → 401, boshqa dilerlik → 404, bor rasm → 200 va `image/jpeg`.
- Bekor qilinganda fayl o'chadi.
- Ko'chirish skripti: belgi o'tkaziladi, izoh tozalanadi, ikkinchi marta ishga tushganda o'zgarish yo'q.
- Push: bir shartnomaga ketma-ket 2 ta to'lov → ikkalasida bir xil `tag`.

---

## 4. v1.4.1 qo'shimchasi — pasportning ORQA tomoni (mobil ilova 1.4.3 dan)

Mobil ilova endi pasportning **oldi va orqa** tomonini alohida rasmga oladi. Oldi tomoni — yuqoridagi 1.4–1.5
bandlardagi endpointlar (o'zgarmaydi). Orqa tomoni uchun xuddi shunday, alohida endpointlar kerak:

| Ustun (`sales`) | Turi | Izoh |
|---|---|---|
| `passport_photo_back` | `varchar default ''` | Orqa tomoni yuklanganda `"/sales/{id}/passport-photo-back"` |

- `POST /sales/:id/passport-photo-back` — `multipart/form-data`, fayl maydoni `photo`, qoidalar 1.4 bilan bir xil
  (jpeg/png/webp, 8 MB, bekor qilingan sotuvga 409). Javob: `{ "data": { "passport_photo_back": "/sales/{id}/passport-photo-back" } }`.
- `GET /sales/:id/passport-photo-back` — 1.5 bilan bir xil (faqat Bearer token, o'z dilerligi, yo'q bo'lsa 404).
- `GET /sales`, `GET /sales/:id` javobiga `passport_photo_back` qo'shilsin.
- Sotuv bekor qilinganda orqa tomoni fayli ham o'chirilsin.

**Muhim:** oldi tomonini `POST /sales/:id/passport-photo` ga, orqasini `…/passport-photo-back` ga yuboramiz —
bitta endpointga ikkalasini yuborsak oldingisi ustidan yozilib ketadi.

Mobil ilova serverga yetib bormagan rasmlarni (endpoint hali yo'q yoki internet bo'lmagan) keyingi safar
o'zi qayta yuboradi — backend yangilangach eski sotuvlarning rasmlari ham serverga tushadi.
