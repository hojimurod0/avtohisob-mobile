# Web (frontend) AI prompt — v1.7.1: sotuvchi pasporti serverga saqlansin

> Quyidagi matnni web loyihasi (`avto-diler-frontend`, React + Vite, Vercel) ochiq turgan AI yordamchiga to'liq bering.

---

## Muammo (sinovda tasdiqlangan, 2026-11-01)

Web'da **"Mashina olish"** yoki mashinani tahrirlashda "Kimdan olindi" bo'limiga kiritilgan ma'lumotlar serverga
**yuborilmaydi**:

| Maydon | Hozir nima bo'ladi |
|---|---|
| Ism (`seller_name`) | Faqat shu brauzerning `localStorage` ida qoladi (`saveSellerLocal`) |
| Telefon (`seller_phone`) | Faqat `localStorage` da qoladi |
| ID-karta (`seller_passport`) | Hech qayerga saqlanmaydi, **yo'qoladi** |
| JShShIR (`seller_pinfl`) | Hech qayerga saqlanmaydi, **yo'qoladi** |
| Oldi/orqa rasm | ✅ Serverga yuklanadi (`/cars/:id/passport-photo[-back]`) |

Oqibati: telefon ilovasida va boshqa kompyuterda shu mashina "Ismi kiritilmagan, Pasport: Kiritilmagan" bo'lib
ko'rinadi. Bazada `cars.seller_name`, `seller_phone`, `seller_passport`, `seller_pinfl` bo'sh qoladi.

**Asl sabab:** `src/api/remote.ts` → `saveCar()` da sotuvchi maydonlari faqat `if (API_V2) { ... }` ichida yuboriladi
(`API_V2 = import.meta.env.VITE_API_V2 === '1'`, `src/lib/legacy.ts`). Vercel'dagi production build bu o'zgaruvchisiz
yig'ilgan, shuning uchun Vite bu blokni build'dan butunlay olib tashlagan. Deploy qilingan `assets/index-C0E6kf2G.js` da
`saveCar` faqat `{model, plate, year, price}` yuboradi va `seller_*` qiymatlarini hisoblab, tashlab yuboradi.

Telefon ilovasi shu ma'lumotlarni to'g'ri yuboradi (`POST/PUT /cars` → `seller_name`, `seller_phone`,
`seller_passport`, `seller_pinfl`). Backend ham ularni qabul qiladi (`CreateCarDto` / `UpdateCarDto`).

## Nima qilish kerak

### 1. Bayroqni olib tashlang (asosiy tuzatish)
Backend v1.7 allaqachon production'da. Shuning uchun `API_V2` shartini kod ichidan **butunlay olib tashlang**: bayroq
yana unutilsa, xato qaytmasin.

- `saveCar()` doimo yuborsin:
  - **yangi mashina (POST):** `seller_name`, `seller_phone`, `seller_passport`, `seller_pinfl`. Bo'sh qiymatlarni
    yubormang.
  - **tahrir (PUT):** to'rttalasini ham yuboring. Foydalanuvchi o'chirgan maydon uchun bo'sh satr `""` yuboring,
    shunda serverdagi qiymat tozalanadi.
  - Formatlar: `seller_phone` → `+998XXXXXXXXX`; `seller_passport` → `AA1234567` (2 lotin katta harf + 7 raqam,
    bo'shliqsiz); `seller_pinfl` → 14 raqam.
- `saveSellerLocal(...)` ni chaqirmang. Endi manba — server.
- Sotuv (`addSale`) va avvalgi mashina (`/sales/legacy`) dagi `API_V2` shartlarini ham olib tashlang: `is_legacy`,
  `schedule`, izoh formati doimo yangi API bo'yicha bo'lsin.
- `API_PASSPORT` bayrog'ini ham olib tashlang (pasport API production'da bor).

### 2. Eski `localStorage` yozuvlarini bir marta serverga ko'chiring
`src/store/app.tsx` dagi `pendingLocalSellers()` / `forgetSellerLocal()` mantig'i `API_V2` sababli o'chiq turibdi.
Kirishdan keyin bir marta ishlasin. Brauzerda qolgan har bir `{carId: {name, phone}}` uchun:
- serverdagi `seller_name` / `seller_phone` bo'sh bo'lsa → `PUT /cars/:id {seller_name, seller_phone}`;
- muvaffaqiyatli bo'lsa → `forgetSellerLocal(carId)`.

Allaqachon serverda qiymat bo'lsa, ustidan yozmang.

### 3. Mashina sahifasida sotuvchi hujjatini to'liq ko'rsating
`/cars/:id` → "Sotuvchi hujjati" bo'limida hozir faqat rasmlar bor. Telefon ilovasidagi kabi
**ID-karta raqami** (`AA 1234567` ko'rinishida) va **JShShIR** ham chiqsin. Ular "Tahrirlash" orqali o'zgartirilsin.

### 4. Vercel sozlamalari
- Vercel → Project → Settings → Environment Variables (Production): `VITE_API_V2` va `VITE_API_PASSPORT` endi kerak
  emas (1-banddan keyin). Agar 1-bandni hozir qilolmasangiz, **vaqtincha** ikkalasini `1` qilib, qayta deploy qiling.
- `vercel.json` dagi rewrite'lar backend'ga **shifrlanmagan HTTP va IP** orqali boradi:
  ```json
  { "source": "/api/:path*", "destination": "http://45.151.122.12:4000/api/:path*" }
  ```
  Bu yo'lda PIN, token, pasport raqami va rasmlar ochiq uzatiladi. Domen HTTPS bilan tayyor, uchala rewrite'ni
  (`/api`, `/uploads`, `/health`) ham almashtiring:
  ```json
  { "source": "/api/:path*", "destination": "https://avto-diler.uz/api/:path*" }
  ```

### 5. Kichik tuzatishlar
- Mijoz sahifasida pasport rasmi yo'q bo'lsa ham `GET /sales/:id/passport-photo[-back]` so'rovlari ketib, 404 qaytadi
  (har sahifada 4 ta). Sotuvda `passport_photo` / `passport_photo_back` bo'sh bo'lsa, rasm so'ramang va darhol
  "Rasm yo'q" ni ko'rsating.
- Mijoz sahifasidagi "Telefondagi ilovada olinadi" yozuvini olib tashlang: web'da ham "Yuklash" tugmasi bor.

## Qabul mezonlari (hammasini lokal yoki staging'da sinab ko'ring)

- [ ] Web'da yangi mashina: ism, telefon, ID-karta, JShShIR va 2 ta rasm kiritiladi. Bazada `cars` qatorida 6 ta
      maydon ham to'ldirilgan.
- [ ] Shu mashina telefon ilovasida ochiladi: "Kimdan olindi — pasport" kartasida ism, telefon, `AA 1234567`, JShShIR
      va 2 ta rasm chiqadi.
- [ ] Tahrirda ID-karta o'chirilsa, bazada `seller_passport = ''` bo'ladi.
- [ ] Boshqa brauzerda (yoki inkognitoda) kirilganda ham sotuvchi ma'lumotlari ko'rinadi.
- [ ] Sotuvda xaridor pasporti (raqam, JShShIR, 2 rasm) avvalgidek ishlaydi. Bu sinovda ✅ edi, buzilmasin.
- [ ] Rasmsiz mijoz sahifasida 404 so'rovlar yo'q.
- [ ] `vercel.json` da `45.151.122.12` qolmagan, saytdan kirish va to'lov ishlaydi.
- [ ] `npm run build` va lint toza.
