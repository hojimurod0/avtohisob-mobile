# Backend vazifalari — ilova v1.5.0

Ilova (Android, iOS, veb) shu o'zgarishlarni kutadi. Hammasi orqaga mos: hozirgi server bilan ham ishlaydi, lekin quyidagilarsiz ba'zi himoyalar to'liq ishlamaydi.

## 1. HTTPS va domen (majburiy, iOS uchun)

- API `https://api.<domen>/api/v1` manzilida, haqiqiy TLS sertifikat bilan (Let's Encrypt yetadi).
- Hozirgi `http://45.151.122.12:4000` da parol, PIN, pasport raqami va JShShIR shifrlanmasdan ketadi.
- App Store IP manzilli HTTP serverga ruxsat bermaydi — HTTPS bo'lmaguncha iPhone ilovasi serverga ulanmaydi.
- Ilova manzili `env/prod.json` da (`API_BASE_URL`); domen tayyor bo'lgach shu fayl o'zgaradi.

## 2. To'lov takrorlanmasligi — `Idempotency-Key`

`POST /sales/:id/payments` so'rovida ilova `Idempotency-Key: <noyob satr>` sarlavhasini yuboradi. Javob kelmay qolsa (internet uzildi), ilova shu kalit bilan qayta yuboradi.

- Shu diler uchun shu kalit bilan to'lov 24 soat ichida yozilgan bo'lsa — yangi to'lov **yaratmang**, avvalgi javobni (o'sha to'lov, o'sha kvitansiya raqami) qaytaring.
- Sarlavha bo'lmasa — hozirgidek ishlang.

Ilova bunga qo'shimcha ravishda serverdagi to'lovlar ro'yxatini ham tekshiradi, lekin server himoyasi eng ishonchlisi.

## 3. `POST /notifications/read-all`

- Joriy foydalanuvchining hamma o'qilmagan xabarlarini o'qilgan qiladi. Javob: `{ success: true, data: { updated: <son> } }`.
- Hozir ilova 404 olsa, har bir xabarni alohida (`/notifications/:id/read`) yuboradi — xabarlar ko'p bo'lsa daqiqasiga 100 ta so'rov chegarasiga urilib qoladi.

## 4. Push: ikki marta chiqmasligi

- Kunlik eslatma (09:00) va to'lov xabarlari bir telefonga **bir marta** yuborilsin.
- To'lovni qabul qilgan xodimning o'z telefoniga "To'lov qabul qilindi" push yubormang (u ekranda kvitansiyani ko'rib turibdi) — faqat boshqa xodimlarga.
- Android kanali: `channelId: 'reminders'` (ilova bu kanalni yaratadi).

## 5. PIN himoyasi

- 4 xonali PIN — 10 000 variant. Hozir IP bo'yicha daqiqasiga 10 urinish; bir nechta IP dan tez topiladi.
- **Telefon raqami bo'yicha** 5 ta noto'g'ri urinishdan keyin 15 daqiqa blok (429), IP dan qat'i nazar.

## 6. CORS

- `Access-Control-Allow-Origin: *` o'rniga faqat veb-sayt manzili (`https://avto-diler-frontend.vercel.app` va kelajakdagi domen).

## 7. Katta ro'yxatlar

- `GET /payments`, `GET /sales`, `GET /cars` da `limit` hozir 100 dan oshsa 400 qaytaradi. 500 gacha ruxsat bering — keyin ilovada `ApiClient.pageLimit` ko'tariladi va so'rovlar soni 5 baravar kamayadi.
- `meta.total_pages` doim to'g'ri bo'lsin.

## 8. `GET /health`

- `200 { status: "ok" }` — server ishlayotganini kuzatish (monitoring) uchun.

## 9–10. Oylik to'lov yaxlitlansin va xabarda shu summa chiqsin

- Hozir jadvalda 170 000 000 / 12 = har oy 14 166 666, oxirgi oy 14 166 674. Xabarda esa "14 166 000 so'm" —
  sayt va xabar bir-biriga to'g'ri kelmaydi.
- Qoida (mobil ilovada shunday): so'mda oylik to'lov **mingtagacha pastga** yaxlitlanadi (14 166 000), oxirgi oy
  qoldiqni oladi (170 000 000 − 11 × 14 166 000 = 14 174 000). Dollarda — butun songacha.
- Jadval, qarz, kechikish va xabardagi summa — hammasi shu jadvaldan olinsin.
- Yangi shartnomalar uchun; eskilarini o'zgartirmang.

## 11. Kechikish xabarlari — kuniga bitta

- Hozir har kuni har bir qarzdor uchun alohida xabar va push (bugun 6 ta). 100 ta qarzdor bo'lsa — kuniga 100 ta.
- Kuniga **bitta** umumiy xabar: "Bugun 6 ta mijozning to'lovi kechikkan — jami 133 166 666 so'm".
  Push ham bitta.
- Xabarlar ro'yxati uzayib ketmasin: 30 kundan eski o'qilgan xabarlarni o'chiring (yoki ro'yxatda ko'rsatmang).

## 12. Topshirishdan oldin ma'lumotlarni tozalash

- Production bazada sinov yozuvlari bor: "Wwssss", "Aaaaaa", "Hyyy" ismli sotuvlar va namuna mijozlar
  (Sardor Karimov, Bobur Mirzayev va boshqalar). Diler bilan kelishib, sinov yozuvlarini o'chiring
  (sotuv, uning to'lovlari va xabarlari bilan birga).
- Sinov uchun **alohida test dilerlik** oching — keyingi sinovlar haqiqiy hisobotga aralashmasin.

## 13. Veb-sayt (frontend) uchun

- Mijozlar ro'yxatida 3 oygacha nasiya "Naqd" guruhida turadi (mobil ilova bilan bir xil).
- Mashinada rang, probeg, VIN, rasm va "olingan narxi" endi ishlatilmaydi; foyda hisoboti olib tashlandi.
