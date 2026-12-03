# Backendchi AI uchun prompt — v1.4 (nusxa olib, AI ga bering)

> Quyidagi matnni to'liq nusxalab AI ga (Claude, ChatGPT, Cursor va h.k.) bering. Yoniga `BACKEND-VAZIFALAR-v1.4.md`
> va asosiy `BACKEND_TZ.md` fayllarini ham biriktiring.

---

Sen tajribali backend dasturchisan. Bizda ishlab turgan **AvtoHisob** backendi bor (avtosalon: mashinalar ombori,
naqd va nasiya sotuv, to'lovlar, kassa, bildirishnomalar). API: `http://45.151.122.12:4000/api/v1`, Swagger:
`/api/docs`, ma'lumotlar bazasi PostgreSQL. Javob formati `{ "data": ... }`, xatolar
`{ "error": { "code", "message" } }`. Maydon nomlari `snake_case`, sanalar `YYYY-MM-DD`. Xato matnlari o'zbek tilida
(lotin yozuvida) bo'ladi.

Avval loyihani o'qib chiq: jadvallar, endpointlar, validatsiya, fayl tuzilishi va testlar qanday yozilganini ko'r.
Keyin quyidagilarni **mavjud kod uslubida** qo'sh. Eski endpointlar va javoblar **buzilmasin**, chunki mobil ilova
(Flutter) va sayt (React) ishlab turibdi. Har bir o'zgarish uchun migratsiya va testlar yoz. Batafsil talablar
`BACKEND-VAZIFALAR-v1.4.md` da.

### Vazifa 1 — mijoz pasporti (sotuvda)
1. `sales` jadvaliga `passport_number varchar(9) default ''` va `passport_pinfl varchar(14) default ''` qo'sh
   (`passport_photo` ustuni bor).
2. `POST /sales` ikkala maydonni ixtiyoriy qabul qilsin:
   - `passport_number`: bo'shliqni olib tashla, katta harfga o'tkaz, keyin `^[A-Z]{2}[0-9]{7}$` bilan tekshir.
   - `passport_pinfl`: `^[1-6][0-9]{13}$`.
   - Mos kelmasa 422 qaytar. Bo'sh qiymat xato emas.
3. `PUT /sales/:id/passport` — sotuvdan keyin ikkala raqamni tahrirlash (tekshiruv xuddi shunday).
4. `GET /sales`, `GET /sales/:id` javobiga `passport_number`, `passport_pinfl`, `passport_photo` qo'sh.

### Vazifa 2 — pasport rasmi
1. `POST /sales/:id/passport-photo`: `multipart/form-data`, fayl maydoni `photo`. Faqat jpeg/png/webp, 8 MB gacha,
   aks holda 422. Bekor qilingan sotuvga yuklansa 409. Qayta yuklanganda eski fayl o'chirilsin.
   Saqlangach `passport_photo = "/sales/{id}/passport-photo"` qilinsin va
   `{ "data": { "passport_photo": "/sales/{id}/passport-photo" } }` qaytarilsin.
2. `GET /sales/:id/passport-photo` faqat Bearer token bilan va faqat o'z dilerligi uchun ishlasin. Rasmni binary
   holda to'g'ri `Content-Type` va `Cache-Control: private, max-age=3600` bilan qaytarsin. Rasm yo'q bo'lsa 404.
   Rasm hech qachon ochiq (tokensiz) URL orqali berilmasin, chunki bu shaxsiy hujjat.
3. Sotuv bekor qilinganda rasm fayli ham o'chirilsin.
4. Fayllar loyihadagi mavjud saqlash usulida saqlansin. Usul bo'lmasa, `UPLOAD_DIR` env bilan diskka yoz.

### Vazifa 2b — pasportning orqa tomoni (v1.4.1)
Mobil ilova oldi va orqa tomonni alohida yuboradi. `sales.passport_photo_back varchar default ''` qo'sh,
`POST /sales/:id/passport-photo-back` va `GET /sales/:id/passport-photo-back` ni xuddi Vazifa 2 dagidek yoz
(fayl maydoni `photo`, javob `{ "data": { "passport_photo_back": "/sales/{id}/passport-photo-back" } }`),
`GET /sales` javobiga `passport_photo_back` qo'sh, bekor qilinganda faylni o'chir.

### Vazifa 3 — ko'chirish skripti
Sayt hozircha pasport raqamlarini izohga `[[PASPORT AD1234567;50208037340059]]` ko'rinishida yozadi. Bir martalik
skript yoz: shunday izohli sotuvlarda raqamlarni ustunlarga o'tkazsin va belgini izohdan olib tashlasin (qolgan
matn va boshqa `[[...]]` belgilar saqlansin). Skript qayta ishga tushsa hech narsani o'zgartirmasin.

### Vazifa 4 — to'lov bildirishnomalarini guruhlash
1. `GET /notifications` dagi to'lov xabarlarida `type = "payment"` (bekor qilinganda `payment_voided`), `sale_id` va
   ISO 8601 formatdagi `created_at` doim bo'lsin.
2. FCM push uchun:
   - `data` ichiga `type` va `sale_id` qo'y.
   - `android.notification.tag = "payment-{sale_id}-{YYYY-MM-DD}"` va `android.collapse_key = "payment-{sale_id}"` ber.
   - Shu kunda shu shartnomaga 2 va undan ko'p to'lov bo'lsa, sarlavha `"{Mijoz ismi}: {N} ta to'lov"`, matn
     `"Bugun jami {summa} to'landi"` bo'lsin.
3. (Ixtiyoriy) `GET /notifications?group=payments` — bir shartnomaning bir kundagi to'lovlarini bitta yozuv qilib
   qaytarsin (`type: "payment_group"`, `count`, `total`, `items[]`). Format `BACKEND-VAZIFALAR-v1.4.md` da.

### Talablar
- Barcha yangi endpointlar avtorizatsiyali bo'lsin va faqat o'z dilerligi (`dealership_id`) ma'lumotini ko'rsatsin.
- Swagger'ni yangila (multipart endpoint va rasm javobi ham bo'lsin).
- Quyidagilarga testlar yoz:
  - noto'g'ri karta raqami va JShShIR → 422;
  - kichik harfli karta raqami katta harfga o'tadi;
  - rasm yuklash: to'g'ri fayl, katta fayl, noto'g'ri tur, boshqa dilerlik, bekor qilingan sotuv;
  - tokensiz rasm olish → 401;
  - bekor qilinganda fayl o'chadi;
  - ko'chirish skripti ikki marta ishga tushganda natija o'zgarmaydi;
  - ketma-ket to'lov push'larida `tag` bir xil.
- Oxirida qisqa hisobot ber: qaysi fayllar o'zgardi, migratsiyalar, yangi endpointlar va namunaviy `curl`
  so'rovlar (rasm yuklash uchun `curl -F "photo=@passport.jpg"` misoli bilan).
