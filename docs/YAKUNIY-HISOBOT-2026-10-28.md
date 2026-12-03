# AvtoHisob — yakuniy hisobot (2026-10-28)

Backend, web va mobil ilovada qilingan tuzatishlar, sinov natijalari va **production'ga chiqarishdan oldin siz qilishingiz kerak bo'lgan ishlar**.

Hech narsa commit, push yoki deploy qilinmagan. Production server va production bazaga hech qanday so'rov yuborilmadi: hamma sinov lokal baza (5433-port) va lokal backend (4000-port) ustida o'tkazildi. Parol va kalitlar bu hujjatga yozilmagan.

---

## 1. Qisqa xulosa

| Qism | Holati | Testlar |
|---|---|---|
| Backend | Kod orqali tuzatiladigan barcha xavfsizlik muammolari tuzatildi, 2 ta migratsiya qo'shildi | **68 / 68** (e2e bilan) + jonli API sinovlari |
| Web | Avvalgi mashinalar va sotuvchi backendga ulandi; parol almashtirish yangi tokenlarni saqlaydi | TypeScript xatosiz, production build o'tdi, brauzerda sinaldi |
| Mobil | Sotuvchi, avvalgi mashinalar va qo'lda kiritilgan jadval backendga ulandi; 2 ta xato tuzatildi | **143 / 143**, analyze toza (faqat `promo/` dagi eski 2 ta ogohlantirish), haqiqiy backendga ulab sinaldi |

**Topshirishga tayyormi?** Kod tomoni — ha. Lekin production'ga chiqishdan oldin **3-bo'limdagi ishlar** albatta bajarilishi kerak: HTTPS, yangi JWT kalitlari va migratsiyalar. Ularsiz yangi backend ishga tushmaydi, bu ataylab shunday qilingan.

---

## 2. Nima qilindi

### 2.1 Backend (`avto-diller-backend`)

| # | Muammo | Tuzatish | Sinov natijasi |
|---|---|---|---|
| 1 | **Rate-limit hamma uchun umumiy edi:** soxta token bilan barcha foydalanuvchilarni bloklash mumkin edi | Token imzosi tekshiriladi; to'g'ri token → diler chelagi, soxta token → IP chelagi (`custom-throttler.guard.ts`) | 305 ta soxta so'rovdan keyin ham haqiqiy foydalanuvchi **200** oldi (oldin 429) |
| 2 | **JWT kalitlari kodga yozilgan edi** (git tarixidagi va `.env` dagi ochiq kalitlar bilan bir xil) | Production'da kalit berilmasa, 32 belgidan qisqa bo'lsa, eski qiymat bo'lsa yoki ikkalasi bir xil bo'lsa, **server ishga tushmaydi** va aniq xabar beradi (`app-config.service.ts`) | Eski kalitlar bilan production ishga tushmadi; yangi kalitlar bilan ishladi |
| 3 | **Xavfli xizmat endpointlari ochiq edi** | `cleanup-test-data`, `migrate-legacy`, `migrate-passport`, `test-push`, `trigger-reminders` production'da **404** qaytaradi (`ENABLE_MAINTENANCE_ENDPOINTS=true` bilan vaqtincha ochiladi); `sales/*` dagilari faqat egasi uchun | Production rejimida beshalasi ham 404 |
| 4 | `test-push` istalgan begona telefonga push yuborardi | Faqat shu dilerning o'z qurilmasiga yuboradi | Begona token → 404 |
| 5 | **Ro'yxatdan o'tish hammaga ochiq edi** | Production'da yopiq (`ALLOW_REGISTRATION=true` bilan ochiladi). Web ham, mobil ham bu endpointni ishlatmaydi | Production rejimida 403 |
| 6 | **Parol almashganda eski sessiyalar ishlayverardi** | Yangi `password_changed_at` ustuni: undan oldingi access tokenlar rad etiladi, barcha refresh tokenlar bekor qilinadi, joriy qurilma yangi tokenlarni oladi | Boshqa qurilmaning tokeni 401, eski refresh 401, yangi tokenlar 200 |
| 7 | Eski PIN'ni cheksiz taxmin qilish mumkin edi | 5 ta xato → 15 daqiqa blok; xato eski PIN endi 401 emas, **422** (ilova foydalanuvchini tizimdan chiqarib yubormaydi) | 422 qaytdi, sessiya saqlandi |
| 8 | Fayl to'liq xotiraga o'qilgandan keyin hajm tekshirilardi; tur faqat MIME bo'yicha aniqlanardi | Multer `fileSize: 8 MB` limiti; tur fayl baytlaridan aniqlanadi (JPEG, PNG, WebP) | 30 MB → 413 (o'zbekcha xabar), PNG deb yuborilgan HTML → 422, haqiqiy JPEG → 200 |
| 9 | Swagger'ning zaxira paroli kodga yozilgan edi | Kodda parol yo'q. `SWAGGER_PASSWORD` (kamida 12 belgi) berilmasa, production'da Swagger o'chiq. Parolni solishtirish vaqtga bog'liq emas | Production'da parolsiz → 404 |
| 10 | CORS istalgan `*.vercel.app` domenidan so'rovlarga ruxsat berardi | Faqat `avto-diler-frontend` loyihasi va uning preview domenlari | — |
| 11 | v1.6.0 o'zgarishlari uchun migratsiya yo'q edi | `20261028120000_v1_6_0_legacy_seller_schedule`: toza bazada ham, `db push` qilingan bazada ham xatosiz o'tadi | Ikkala holatda sinaldi, sxema bilan farq yo'q |

Yangi testlar: soxta rasm (HTML) rad etilishi. Mavjud testlar haqiqiy JPEG baytlariga moslashtirildi. `.env.example` ga yangi sozlamalar izohlari bilan qo'shildi.

### 2.2 Web (`avto-diler-frontend`)

- **Avvalgi mashinalar** bitta so'rov bilan saqlanadi (`POST /sales/legacy`, server tranzaksiyasi). Oldin 3 ta alohida so'rov ketardi va chala yozuv qolish xavfi bor edi.
- Avvalgi mashina formasiga **"Kimdan olingan" va uning telefoni** qo'shildi. **"Yili" majburiy** bo'ldi (oldin backend rad etardi va umumiy xato chiqardi).
- **Sotuvchi** endi serverda saqlanadi. Brauzerda qolgan eski yozuvlar bir marta avtomatik serverga ko'chadi (sinovda ko'chdi).
- Xato xabarlarida "Validatsiya xatoligi" o'rniga **aniq sabab** ko'rsatiladi.
- **"Hammasini o'qilgan qilish"** bitta so'rov bilan ishlaydi.
- **Parol almashtirilgandan keyin** shu brauzer yangi tokenlarni saqlaydi va tizimdan chiqmaydi.
- **To'lashga va'da** butunlay olib tashlandi.
- **Mashinalar sahifasi** mobil ilovadagidek: sarlavha, tugmalar, qidiruv va tablar joyida turadi, faqat kartalar scroll bo'ladi.
- Qo'ng'iroq va SMS siz aytganingizdek **asl holiga qaytarildi**.
- `.env` va `.env.example` da `VITE_API_V2=1`.

### 2.3 Mobil (`avtohisob`)

- **Sotuvchi** (`seller_name`, `seller_phone`) serverdan o'qiladi va serverga yoziladi. Telefonda qolgan eski yozuvlar bir marta serverga ko'chadi.
- **Avvalgi mashinalar va qo'lda kiritilgan jadval** serverdan o'qiladi (`is_legacy`, `schedule`). Oldin mobil oylarni har doim teng bo'lardi, shuning uchun webda kiritilgan notekis jadvallar noto'g'ri hisoblanardi. Eski web yozuvlaridagi `[[AVVALGI]]` va `[[JADVAL …]]` belgilari ham o'qiladi.
- **Xato tuzatildi:** token yangilash paytida internet yoki server vaqtincha ishlamasa, ilova foydalanuvchini **tizimdan chiqarib yuborardi**. Endi faqat server tokenni haqiqatan rad etganda chiqaradi.
- **Parol almashtirilgandan keyin** telefon yangi tokenlarni saqlaydi va tizimdan chiqmaydi.
- Barcha so'rov maydonlari backend DTO'lari bilan solishtirildi, nomlari mos keladi.
- Yangi testlar qo'shildi: sotuvchi, avvalgi mashina va jadval, eski izoh belgilari, refresh paytidagi tarmoq xatosi.

---

## 3. Production'ga chiqarishdan OLDIN siz qilishingiz kerak

Bu tartibda bajaring:

1. **HTTPS** (siz hal qilaman dedingiz): domen + sertifikat. Keyin:
   - mobil `env/prod.json` → `API_BASE_URL` ni `https://…/api/v1` ga o'zgartiring;
   - web `vercel.json` va `deploy/nginx.conf` dagi `http://45.151.122.12:4000` ni HTTPS manzilga almashtiring;
   - Android `network_security_config.xml` dagi cleartext ruxsatini olib tashlang.
2. **Yangi JWT kalitlari** (production serverning `.env` faylida). Hozirgi kalitlar git tarixida ochiq, shuning uchun yangi backend ular bilan **ishga tushmaydi**. Har biri uchun alohida yangi qiymat yarating:
   ```bash
   node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"
   ```
   va uni `JWT_ACCESS_TOKEN_SECRET_KEY` hamda `JWT_REFRESH_TOKEN_SECRET_KEY` ga yozing (ikkalasi har xil bo'lsin). Kalitlar almashganda hamma foydalanuvchi bir marta qayta kirishi kerak bo'ladi — bu normal holat.
3. **Production `.env` ga qo'shing:** `NODE_ENV=production`, `ALLOWED_ORIGINS=` (web domeningiz), Swagger kerak bo'lsa `SWAGGER_PASSWORD` (kamida 12 belgi).
4. **Baza zaxira nusxasini oling**, keyin backendni deploy qilib, migratsiyalarni qo'llang:
   ```bash
   pnpm prisma:deploy
   ```
   Ikkala yangi migratsiya ham xavfsiz: ular `IF NOT EXISTS` bilan yozilgan.
5. **Webni deploy qiling.** Bu backend va migratsiyadan **keyin** bo'lishi kerak, chunki `VITE_API_V2=1` yangi maydonlarni ishlatadi.
6. **Mobil ilovani yig'ib, haqiqiy telefonda sinang:** kamera va pasport rasmi, push bildirishnoma, parol almashtirish.
7. **Bazaning har kunlik avtomatik zaxira nusxasini** sozlang.

---

## 4. Qilinmagan ishlar (keyinroq gaplashamiz)

- **HTTPS** — siz hal qilasiz.
- **Telegram bot / server SMS:** `SmsService` sozlangan, lekin hech qayerda chaqirilmaydi; hisobchi uchun Telegram ID saqlanadi, lekin bot yo'q.
- **Web hisobotlarini `/reports/*` ga o'tkazish:** hozir web barcha ma'lumotni yuklab, o'zi hisoblaydi. Hozircha to'g'ri ishlaydi, lekin ma'lumot ko'payganda sekinlashadi.
- **Pasport va JShShIR shifrlanmagan holda saqlanadi** — shaxsiy ma'lumotlar bo'yicha siyosatni belgilash kerak.
- `DELETE /devices/:token` avtorizatsiyasiz (xavfi past). 4 xonali PIN zaif — 6 xonaga o'tishni o'ylab ko'ring.
- Mobil ilova telefonda ochib sinalmadi (faqat testlar va haqiqiy backendga ulangan integratsion sinov).
- Push bildirishnomalar sinalmadi (lokal sinovda Firebase o'chirilgan edi).

---

## 5. Kompyuteringizda nimalar o'zgardi

- **Backend:** `node_modules` qayta o'rnatildi (eskisi buzilgan edi), `dist/` qayta yig'ildi.
- **Web:** sinov uchun `.env.localtest` yaratildi (lokal backendga ulanish uchun). Uni **commit qilmang** yoki o'chirib tashlang.
- **Mobil repo:** `.claude/launch.json` ga `web-local` sozlamasi qo'shildi.
- **Lokal sinov muhiti hozir ham ishlab turibdi:** PostgreSQL (5433), backend (4000), web (5192). Lokal bazada sinov ma'lumotlari bor (seed + sinov sotuvlari). Production'ga bularning hech biri ta'sir qilmaydi.
- **Hech narsa commit qilinmagan.** Commit uchun:
  - backendda — 13 ta fayl o'zgargan, 3 ta yangi (2 ta migratsiya + `maintenance.guard.ts`);
  - webda — 14 ta fayl;
  - mobilda — men tegingan fayllar `lib/core/network`, `lib/features/auth|cars|sales` va `test/` ichida. Mobil repoda siz avvaldan boshlagan commit qilinmagan boshqa o'zgarishlar ham bor, ularga tegmadim.

---

## 6. Sinovlar ro'yxati

**Brauzerda (web + lokal backend):** kirish; mashina olish; nasiya va naqd sotuv; to'lov qabul qilish (ikki marta bosish dublikat yaratmadi); naqd va nasiya hisobotlari; avvalgi mashina (yilsiz xato, yil bilan muvaffaqiyat, sotuvchi va to'langan oylar serverda); dark/light rejim; mobil kenglik; parol almashtirish (shu brauzer tizimda qoldi, boshqa sessiyalar yopildi); qo'ng'iroq va SMS (`tel:`, `sms:`); va'da yo'qligi; mashinalar sahifasida faqat kartalar scroll bo'lishi.

**API (lokal, development):** rate-limit; parol almashtirish (422 / 401 / 200 holatlari); fayl yuklash (413 / 422 / 200); `test-push` begona tokenga; Swagger; mashina olish va takroriy raqam; nasiya sotuv va qayta sotish (409); idempotent to'lov (1 ta yozildi); ortiqcha to'lov (422); naqd sotuv; `POST /sales/legacy`; hisobot; read-all.

**API (lokal, production rejimi):** eski kalitlar bilan ishga tushmaslik; register 403; 5 ta xizmat endpointi 404; parolsiz Swagger 404; oddiy so'rovlar 200.

**Mobil kodi haqiqiy backendga ulanib:** login, 110 ta mashina (sotuvchilar bilan), 11 ta sotuv, 3 ta avvalgi mashina qo'lda kiritilgan jadvali bilan, "Arxiv Ikkinchi" jadvali to'g'ri hisoblandi (2 oy to'langan, 2 oy kechikkan).
