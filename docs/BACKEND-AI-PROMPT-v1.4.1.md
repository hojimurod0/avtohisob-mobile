# Backendchi AI uchun prompt — v1.4.1 (pasportning orqa tomoni)

> Quyidagi matnni to'liq nusxalab AI ga (Claude, ChatGPT, Cursor va h.k.) bering. AI backend loyihasi ichida ishlasin.

---

Sen tajribali backend dasturchisan. Bizda ishlab turgan **AvtoHisob** backendi bor (avtosalon: mashinalar, naqd va
nasiya sotuv, to'lovlar, bildirishnomalar).
- API: `http://45.151.122.12:4000/api/v1`, Swagger: `/api/docs`, ma'lumotlar bazasi PostgreSQL.
- Javob formati: `{ "success", "data", "error": { "code", "message" } }`.
- Maydonlar `snake_case`, xato matnlari o'zbek tilida (lotin).

v1.4 allaqachon serverda ishlayapti:
- `POST/GET /sales/:id/passport-photo` — pasport rasmini yuklash va olish;
- `PUT /sales/:id/passport` — pasport raqamlarini tahrirlash.

Endi mobil ilova (1.4.3 va undan yangi versiyalar) pasportning **oldi va orqa** tomonini **alohida** rasmga olib yuboradi.
Orqa tomon uchun endpoint hali yo'q: `POST /api/v1/sales/:id/passport-photo-back` so'roviga server "Cannot POST" deb
javob beryapti. Shuni qo'shish kerak.

Avval loyihani o'qib chiq: `passport-photo` endpointi, fayl saqlash, avtorizatsiya va testlar qanday yozilganini ko'r.
Keyin hammasini **aynan o'sha uslubda** yoz. Mavjud endpointlar va javoblar **buzilmasin**, chunki mobil ilova va sayt ishlab turibdi.

## Vazifa 1 — ma'lumotlar bazasi
- `sales` jadvaliga `passport_photo_back varchar default ''` qo'sh (migratsiya bilan).

## Vazifa 2 — orqa tomonni yuklash: `POST /sales/:id/passport-photo-back`
- So'rov `multipart/form-data`, fayl maydoni **`photo`** bo'ladi, xuddi oldi tomondagidek.
- Qoidalar `passport-photo` bilan bir xil:
  - faqat jpeg/png/webp, 8 MB gacha, aks holda 422 (o'zbekcha xabar bilan);
  - faqat o'z dilerligining sotuvi, boshqasi bo'lsa 404;
  - bekor qilingan sotuv bo'lsa 409;
  - qayta yuklanganda eski fayl o'chiriladi.
- Saqlangach `sales.passport_photo_back = "/sales/{id}/passport-photo-back"` qilinsin va shu javob qaytsin:
  ```json
  { "data": { "passport_photo_back": "/sales/{id}/passport-photo-back" } }
  ```
- **Muhim:** bu endpoint oldi tomon faylini (`passport_photo`) hech qachon o'zgartirmasin. Ikkala tomon alohida saqlanadi.

## Vazifa 3 — orqa tomonni olish: `GET /sales/:id/passport-photo-back`
- Faqat `Authorization: Bearer …` bilan va faqat o'z dilerligi uchun ishlasin. Tokensiz so'rovga 401 qaytsin.
- Javob — rasmning o'zi (binary), to'g'ri `Content-Type` va `Cache-Control: private, max-age=3600` bilan.
- Rasm yo'q bo'lsa 404. Rasm ochiq (tokensiz) URL orqali berilmasin, chunki bu shaxsiy hujjat.

## Vazifa 4 — javoblar va bekor qilish
- `GET /sales`, `GET /sales/:id` va `POST /sales` javoblariga `passport_photo_back` maydonini qo'sh. Rasm yo'q bo'lsa `""` bo'ladi.
- `POST /sales/:id/cancel` bajarilganda orqa tomon fayli ham o'chirilsin, xuddi oldi tomondagidek.

## Vazifa 5 — tekshirib qo'y (v1.4 dan)
Quyidagilar serverda ishlashini tekshir. Ishlamasa, `BACKEND-VAZIFALAR-v1.4.md` bo'yicha tuzat:
- `GET /notifications?group=payments` bir shartnomaning bir kundagi to'lovlarini bitta yozuv qilib qaytaradi.
  Yozuv formati: `type: "payment_group"`, `sale_id`, `created_at`, `count`, `total`, `items: [{ id, amount, date, created_at, receipt_number }]`.
- FCM push'da `data.type = "payment"`, `data.sale_id` bor va `android.notification.tag = "payment-{sale_id}-{YYYY-MM-DD}"` qo'yilgan.

## Talablar
- Swagger'ni yangila (multipart endpoint va rasm javobi ham bo'lsin).
- Quyidagilarga testlar yoz:
  - jpeg → 200 va `passport_photo_back` to'ldiriladi, `passport_photo` o'zgarmaydi;
  - 9 MB fayl → 422;
  - pdf → 422;
  - boshqa dilerlik → 404;
  - bekor qilingan sotuv → 409;
  - tokensiz GET → 401;
  - bekor qilinganda ikkala fayl ham o'chadi.
- O'zgarishlarni serverga (`45.151.122.12`) **joylab qo'y**, faqat kodni yozish bilan cheklanma.
- Oxirida qisqa hisobot ber:
  - qaysi fayllar o'zgardi va qanday migratsiya qo'shildi;
  - namunaviy `curl` so'rovlar, jumladan `curl -H "Authorization: Bearer $TOKEN" -F "photo=@back.jpg" .../passport-photo-back`.
