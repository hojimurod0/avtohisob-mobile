# Frontendchi AI uchun prompt — mijoz pasporti (web, v1.4)

> Quyidagi matnni to'liq nusxalab AI ga (Cursor, Claude, ChatGPT va h.k.) bering. AI `frontend-final` loyihasi
> ichida ishlasin.

---

Sen tajribali React + TypeScript dasturchisan. Bizda **AvtoHisob** veb-ilovasi bor (`frontend-final`: React 18,
TypeScript, Vite, react-router, lucide-react). U avtosalon uchun: mashinalar ombori, naqd va nasiya sotuv, to'lovlar.
Mobil ilova (Flutter) bilan bitta backendga ulangan:
- API: `http://45.151.122.12:4000/api/v1` (saytda `VITE_API_URL=/api/v1` proxy orqali);
- Swagger: `/api/docs`;
- javob `{ success, data, error }` konvertida keladi, maydonlar `snake_case`;
- token `Authorization: Bearer …`.

Avval loyihani o'qib chiq: `src/api/` (`http.ts`, `remote.ts`, `mappers.ts`, `mock.ts`, `types.ts`), `src/lib/passport.ts`,
`src/components/PassportCard.tsx`, `src/pages/SellPage.tsx`, `src/pages/ContractPage.tsx`. Hamma o'zgarishni **mavjud kod
uslubida** qil, ortiqcha kutubxona qo'shma. Mock rejim (`npm run dev:mock`) ham ishlab tursin. Oxirida
`npm run build` (tsc + vite) xatosiz o'tsin.

## Hozirgi holat (bilib ol)

- Sotish sahifasida 2 ta ixtiyoriy maydon allaqachon bor: **ID-karta / pasport raqami** (`AD1234567`) va **JShShIR**
  (14 raqam). Kiritishda keraksiz belgi tashlanadi (`cleanDocNumber`, `cleanPinfl`), tekshiruv `validateDocNumber`,
  `validatePinfl` da (`src/lib/passport.ts`).
- Backend v1.4 bo'lmagani uchun hozir raqamlar shartnoma izohiga belgi bo'lib yoziladi:
  `[[PASPORT AD1234567;50208037340059]]`. Bu `VITE_API_PASSPORT=0` holati. O'qishda belgi
  `parsePassportNote` → `withLegacyInfo` orqali ajratiladi.
- `PassportCard` faqat **bitta** rasmni (oldi tomoni) token bilan blob qilib ko'rsatadi.
- Mobil ilova pasportning **oldi va orqa** tomonini alohida rasmga oladi va serverga yuboradi.
- **Backend v1.4 serverda ishga tushgan:** `POST/GET /sales/:id/passport-photo` va `PUT /sales/:id/passport` mavjud.
  Shuning uchun ish oxirida `.env.production.local` (Vercel'da esa Environment Variables) ichida `VITE_API_PASSPORT=1`
  qilinadi. Orqa tomon endpointlari (`…/passport-photo-back`) backendchida tayyorlanmoqda: ular hali yo'q bo'lsa,
  orqa tomoni katagi 404 → "Rasm yo‘q" holatida tursin, sahifa buzilmasin.

## Backend v1.4 / v1.4.1 shartnomasi (shunga moslab yoz)

- `POST /sales` ixtiyoriy maydonlari: `passport_number` (`^[A-Z]{2}[0-9]{7}$`) va `passport_pinfl` (`^[1-6][0-9]{13}$`).
  Noto'g'ri bo'lsa server 422 qaytaradi, xato matni o'zbekcha.
- `PUT /sales/:id/passport`, body: `{ "passport_number": "...", "passport_pinfl": "..." }`. Javob — yangilangan sotuv.
- `GET /sales`, `GET /sales/:id` javoblarida keladi: `passport_number`, `passport_pinfl`, `passport_photo`
  (`"/sales/{id}/passport-photo"` yoki `""`) va `passport_photo_back` (`"/sales/{id}/passport-photo-back"` yoki `""`).
- Rasmlar:
  - `GET /sales/:id/passport-photo` (oldi) va `GET /sales/:id/passport-photo-back` (orqasi) — **faqat Bearer token bilan**,
    binary rasm qaytaradi, yo'q bo'lsa 404. Rasm ochiq URL emas, `<img src>` ga to'g'ridan-to'g'ri qo'yib bo'lmaydi.
  - `POST /sales/:id/passport-photo` va `POST /sales/:id/passport-photo-back` — `multipart/form-data`, fayl maydoni `photo`,
    jpeg/png/webp, 8 MB gacha. Bekor qilingan sotuvga 409 qaytadi.

## Vazifalar

### 1. Tur va mapper
- `Sale` ga `passportPhotoBack: string` qo'sh.
- `mapSale` da `passport_photo_back` ni o'qi. `mock.ts` dagi barcha `Sale` obyektlariga ham qo'sh.

### 2. Server maydonlariga o'tish (flag bilan)
- `VITE_API_PASSPORT=1` bo'lganda `createSale` raqamlarni `passport_number` / `passport_pinfl` bilan yuborsin (kod bor, tekshir).
- Izohdagi `[[PASPORT …]]` belgini o'qish **qolsin**: eski sotuvlarda serverdagi maydon bo'sh bo'lsa, izohdagisi ko'rsatiladi.
- `.env.example` dagi izohni yangila: "backend v1.4 serverga chiqqach `VITE_API_PASSPORT=1`".

### 3. Shartnoma sahifasida pasportni tahrirlash
- `Repository` ga `updatePassport(saleId, number, pinfl)` qo'sh: remote → `PUT /sales/:id/passport`, mock → xotirada.
- `PassportCard` ga "Tahrirlash" tugmasi qo'y. U `Modal` ochsin, ichida o'sha 2 maydon (sotish sahifasidagi bilan bir xil
  tozalash va tekshiruv). Saqlangach `reload()` va `toast('Pasport ma’lumotlari saqlandi')`.
- 422 kelsa server xabari maydon ostida yoki `Banner` da chiqsin.
- `VITE_API_PASSPORT=0` holatida tahrirlash tugmasi ko'rinmasin (eski server `PUT` ni bilmaydi).

### 4. Pasport rasmlari: oldi va orqasi yonma-yon
- `PassportCard` da ikki katakni yonma-yon chiqar: **"Old tomoni"** va **"Orqa tomoni"**. Telefon kengligida ham yonma-yon
  tursin: 2 ustunli grid, `aspect-ratio` ≈ 1.25.
- Har biri token bilan `fetch` → `blob` → `URL.createObjectURL`. Komponent yopilganda `revokeObjectURL` qil
  (hozirgi `usePassportImage` ni ikki tomon uchun umumiylashtir).
- Holatlar:
  - yuklanmoqda — `Spinner`;
  - rasm bor — rasm ko'rinadi, bosilganda `Modal wide` da katta ochiladi;
  - rasm yo'q (bo'sh yoki 404) — "Rasm yo‘q" degan kulrang placeholder va pastida kichik matn
    "Telefondagi ilovada olinadi";
  - xato (401/500) — "Rasm ochilmadi".
- Ixtiyoriy, lekin tavsiya: har bir katakda **"Kompyuterdan yuklash"** tugmasi bo'lsin. `<input type=file accept="image/*">`
  orqali fayl tanlanadi, jpeg/png/webp va 8 MB dan oshmasligi brauzerda tekshiriladi, keyin tegishli `POST …/passport-photo`
  yoki `…/passport-photo-back` ga `FormData` yuboriladi. Bu tugma faqat `VITE_API_PASSPORT=1` da ko'rinsin. `http.ts`
  `Content-Type: application/json` ni majburlamasin: `FormData` uchun boundary'ni brauzer o'zi qo'yadi.
- Rasmlar ham, raqamlar ham bo'lmasa karta umuman chiqmasin (hozirgidek).

### 5. Mayda narsalar
- Shartnoma hujjatida (`ContractDoc`) raqamlar `AD 1234567` ko'rinishida chiqsin (bor, tekshir).
- Hamma matnlar o'zbek tilida (lotin), mavjud uslubda bo'lsin: `o‘`, `g‘`, `’`.
- Yorug' va qorong'i mavzuda ikkalasida ham chiroyli ko'rinsin: faqat `styles.css` dagi CSS o'zgaruvchilardan foydalan.

## Qabul qilish (o'zing tekshir)
1. `npm run build` xatosiz o'tadi.
2. `npm run dev:mock` da: sotuvda `1ad-12abc345678999` yozilsa `AD1234567` bo'ladi; JShShIR'ga harf yozib bo'lmaydi;
   chala JShShIR'da "JShShIR 14 ta raqam bo‘lishi kerak (hozir N ta)" xatosi chiqadi.
3. Mock'da shartnomada "Tahrirlash" → raqamlar o'zgaradi va sahifada yangilanadi.
4. Pasport kartasida ikki katak yonma-yon; rasm yo'q bo'lsa placeholder chiqadi; 375 px kenglikda ham buzilmaydi.
5. `VITE_API_PASSPORT=0` da eski xatti-harakat saqlanadi: raqamlar izohga yoziladi, tahrirlash va yuklash tugmalari yashirin.
6. `VITE_API_PASSPORT=1` bilan haqiqiy serverda: telefonda pasport rasmi olingan sotuvning oldi tomoni ko'rinadi, raqamlarni
   tahrirlash saqlanadi va sahifa yangilangach ham turadi.
7. Oxirida qisqa hisobot ber: qaysi fayllar o'zgardi va nimalarni qanday tekshirding.
