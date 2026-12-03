# AvtoHisob — QA hisoboti (o'z ishimni tekshirish), 2026-10-28

Bugun backend, web va mobil ilovaga kiritilgan o'zgarishlarning hammasi qatorma-qator qayta ko'rib chiqildi. Logika, chekka holatlar va deploy xavflari tekshirildi. Topilgan xatolar tuzatildi va qayta sinaldi.

Asosiy hisobot: [YAKUNIY-HISOBOT-2026-10-28.md](YAKUNIY-HISOBOT-2026-10-28.md). Bu hujjat QA bosqichida topilgan narsalar haqida.

---

## 1. Natija

| Qism | Testlar | Holati |
|---|---|---|
| Backend | **68 / 68** (e2e bilan), build va lint xatosiz | ✅ |
| Web | TypeScript xatosiz, oddiy va mock rejimdagi build o'tdi | ✅ |
| Mobil | **143 / 143**, `flutter analyze` toza (faqat `promo/` dagi eski 2 ta ogohlantirish) | ✅ |

**Kod topshirishga tayyor.** Production'ga chiqish 4-bo'limdagi shartlarga bog'liq.

---

## 2. QA'da topilgan va TUZATILGAN xatolar

| # | Qayerda | Xato | Oqibati | Tuzatish |
|---|---|---|---|---|
| 1 | Web | Eski sotuvchini serverga ko'chirish **har sahifa yangilanishida** qayta urinardi | Server rad etsa (masalan, telefon noto'g'ri saqlangan bo'lsa), har amaldan keyin cheksiz muvaffaqiyatsiz so'rov ketardi | Har bir mashina uchun sessiyada faqat bir marta urinadi; server rad etsa, eski yozuv o'chiriladi; internet xatosida keyingi safar yana uriniladi |
| 2 | Mobil | Xuddi shu xato | Xuddi shu | Xuddi shunday tuzatildi |
| 3 | Mobil | Bir nechta mashina bir vaqtda ko'chirilganda telefondagi yozuvni o'chirishlar bir-birining ustiga yozilishi mumkin edi | Ba'zi eski yozuvlar qolib, qayta yuborilardi | O'chirishlar ketma-ket bajariladi |
| 4 | Web | Sotish sahifasi havola orqali yoki yangilanib ochilganda **mashina narxi to'ldirilmasdi** | Narxni qo'lda kiritish kerak edi | Mashina ma'lumoti yuklangach narx bir marta avtomatik to'ldiriladi (sinovda 1 000 to'ldi) |
| 5 | Web + mobil | Qo'lda kiritilgan jadvalli (avvalgi) shartnomada SMS matni va "Ko'chadagi pul" sahifasida **"har oy X"** deb faqat birinchi oy summasi yozilardi | Oylar har xil bo'lsa, mijozga noto'g'ri summa ketardi | "grafik bo'yicha" deb yoziladi, aniq summalar grafikda ko'rsatiladi |
| 6 | Backend | 413 xabari har qanday katta so'rovga "rasm 8 MB" derdi | Chalg'ituvchi xabar | Umumiy xabar: "Yuborilgan ma'lumot juda katta (pasport rasmi 8 MB dan kichik bo'lishi kerak)" |

---

## 3. Tekshirildi — muammo topilmadi

- **Dilerlar izolyatsiyasi:** begona diler boshqa dilerning sotuv, to'lov, mashina va pasport rasmini ko'ra olmaydi (404).
- **Rate-limit:** soxta tokenlar endi IP bo'yicha hisoblanadi; imzosi to'g'ri token esa o'z dilerining chelagiga tushadi.
- **Parol almashtirish:**
  - noto'g'ri eski PIN → 422 (sessiya saqlanadi), 5 ta xato → 15 daqiqa blok;
  - to'g'ri PIN → boshqa qurilmalar chiqariladi, joriy qurilma qoladi (web va mobil ikkalasida ham).
- **Login limiti** (daqiqasiga 10 ta) ishlaydi — sinov paytida o'zim ham unga urildim.
- **Idempotent to'lov:** bir xil kalit bilan ikki marta yuborilganda bitta to'lov yozildi. Ortiqcha to'lov → 422. Sotilgan mashinani qayta sotish → 409. Takroriy davlat raqami → rad etildi.
- **Avvalgi mashina:** bitta tranzaksiyada yoziladi; yilsiz bo'lsa aniq xato chiqadi; sotuvchi, jadval va to'langan oylar to'g'ri saqlanadi.
- **Mobil ↔ backend:** barcha so'rov maydonlarining nomlari backend DTO'lari bilan solishtirildi; sahifalash formati (`meta.total_pages`, limit 500) mos keladi.
- **Mobil pasport rasmi:** rasm JPEG'ga qayta kodlanadi; server turni baytlardan aniqlaydi.
- **Sotilgan mashinani tahrirlash:** web ham, mobil ham faqat omborda turgan mashinani tahrirlashga ruxsat beradi, shuning uchun backendning 409 javobiga urilmaydi.
- **Migratsiyalar:** toza bazada ham, `db push` qilingan bazada ham xatosiz o'tdi.
- **CI/CD** (`deploy.yml`): `prisma generate` → `prisma:deploy` → `build` → `pm2 restart` tartibi to'g'ri; yangi ustun uchun Prisma client serverda qayta generatsiya qilinadi.

---

## 4. ⚠️ Deploy xavflari — albatta o'qing

1. **Backend `main` yoki `production` branchiga push qilinishi bilan avtomatik deploy bo'ladi** (`.github/workflows/deploy.yml`).
   Yangi kod production'da eski (ochiq) JWT kalitlari bilan **ishga tushmaydi** — bu ataylab shunday. Shuning uchun:
   **avval serverdagi `.env` da `JWT_ACCESS_TOKEN_SECRET_KEY` va `JWT_REFRESH_TOKEN_SECRET_KEY` ni yangi qiymatlarga almashtiring, keyin push qiling.** Aks holda PM2 backendni qayta-qayta ishga tushirishga urinib turadi va API ishlamay qoladi.
2. **Kalitlar almashganda hamma foydalanuvchi bir marta qayta kirishi kerak** (web va mobil). Bu normal holat.
3. **Serverdagi Node.js versiyasi:** `nest build` Node 22.13 da `ERR_REQUIRE_CYCLE_MODULE` xatosi bilan yiqiladi (bu NestJS CLI muammosi, bizning kodimiz emas). CI'da `node-version: 22`, ya'ni so'nggi 22.x ishlatiladi va u muammosiz. Serverda ham Node **22.14 yoki undan yangi** (yoki 24) bo'lishi kerak.
4. **Tartib:** backend (migratsiya bilan) → web → mobil. Web `VITE_API_V2=1` bilan yangi maydonlarni ishlatadi, shuning uchun migratsiyadan oldin deploy qilinsa, avvalgi mashinani saqlash ishlamaydi.
5. **`ALLOWED_ORIGINS="*"`** — lokal `.env` da shunday turibdi. Production'da ham shunday bo'lsa, CORS hamma domenga ochiq qoladi. Web domeningizni yozib qo'ying.
6. **Swagger** production'da faqat `SWAGGER_PASSWORD` kamida 12 belgi bo'lsa ochiladi. Lokal `.env` dagi parol bu talabga javob beradi.

---

## 5. Qolgan kamchiliklar (xavfi past, keyinroq)

- **`POST /sales/legacy` da takroriy so'rovdan himoya (Idempotency-Key) yo'q.** Web tugmani saqlash paytida bloklaydi, mobil esa bu endpointni ishlatmaydi, shuning uchun amalda dublikat ehtimoli past.
- **Login va parol urinishlari hisoblagichi server xotirasida.** PM2 `instances: 1` bo'lgani uchun to'g'ri ishlaydi, lekin server qayta ishga tushsa hisob nolga tushadi. Noma'lum raqamlar uchun xarita vaqt o'tishi bilan o'sib boradi (avvaldan bor muammo).
- **Parol almashtirilgan soniyaning o'zida, almashtirishdan oldin berilgan token** amal qilib qolishi mumkin. Ehtimoli juda kichik.
- **Rate-limit:** o'g'irlangan, lekin hali muddati tugamagan token egasi o'sha dilerning daqiqalik limitini sarflashi mumkin.
- **Development rejimida `SWAGGER_PASSWORD` bo'sh bo'lsa,** Swagger'ga kirib bo'lmaydi (production'ga ta'siri yo'q).
- **Webda qolgan eski muammolar** (auditdan): har sahifada barcha ma'lumot yuklanadi; xavfsizlik sarlavhalari (CSP, HSTS) yo'q; forma maydonlari `<label>` bilan bog'lanmagan.
- **Telegram bot va server SMS** ulanmagan; pasport ma'lumotlari shifrlanmagan.
- **Telefonda qo'lda sinalmagan:** kamera, push bildirishnomalar, iPhone (HTTPS'siz ishlamaydi).

---

## 6. Chuqur QA: pul hisob-kitobi (backend, web, mobil)

### 6.1 Uchala implementatsiyani solishtirish
Generator **400 ta holat** yaratdi: tasodifiy va qo'lda tanlangan chekka holatlar. Ular orasida oy oxiri sanalari (31-yanvar, 29-fevral), qisman, ortiqcha va bekor qilingan to'lovlar, boshlang'ich to'lovning kam olinishi, qo'lda kiritilgan notekis jadval, 1 oydan 36 oygacha muddat, naqd sotuv bor edi. Har bir holatni backend (`sale-summary.service`), web (`installment.ts`) va mobil (`installment.dart`) kodi alohida hisobladi. So'ng jami summa, to'langan, qoldiq, kechikkan summa va kunlar, to'langan oylar, keyingi to'lov va jadvalning har bir oyi (sana, summa, qoplangan qism, holat) solishtirildi.

| Juftlik | Natija |
|---|---|
| Backend ↔ Web | **400 / 400 bir xil** |
| Backend ↔ Mobil | Bir xil, faqat amalda yuzaga chiqmaydigan bitta qoida bundan mustasno (6.3) |

### 6.2 Topilgan va TUZATILGAN xatolar

| # | Xato | Oqibati | Tuzatish | Sinov |
|---|---|---|---|---|
| 1 | **Qo'lda kiritilgan jadval** (avvalgi mashinalar) faqat sotuv sahifasida yuklanardi. Kunlik eslatmalar, hisobotlar, qarzdorlar, mijozlar ro'yxati va to'lov taqsimotida oylar teng bo'lingan deb hisoblanardi | **Mijozga noto'g'ri summa va kun bilan eslatma ketardi**, hisobotlarda kechikkan summa noto'g'ri chiqardi | Summary hisoblaydigan barcha 11 ta so'rovga `schedules` qo'shildi | Notekis jadval (2500 / 1000 / 500): sotuv sahifasi, qarzdorlar, kechikkanlar hisoboti va taqsimot — hammasida **2500 / 57 kun** (oldin 1333) |
| 2 | **Parallel to'lovlar:** qoldiq tranzaksiyadan tashqarida tekshirilardi | Ikki qurilmadan bir vaqtda kiritilsa, **qarzdan ortiq pul** yozilishi mumkin edi | Tranzaksiyada shartnoma qatori qulflanadi (`SELECT … FOR UPDATE`), qoldiq qulf ostida qayta tekshiriladi | Qoldiq 4000, bir vaqtda 6 × 1000 → aynan 4 tasi o'tdi, jami **4000** |
| 3 | **Idempotency kalitida unikal cheklov yo'q edi:** bir xil kalitli parallel so'rovlar ikkalasi ham o'tib ketardi | Javob kechikib, mobil qayta yuborsa, **to'lov ikki marta** yozilishi mumkin edi | Takror ham qulf ostida tekshiriladi | Bir xil kalit bilan bir vaqtda 6 ta so'rov → **1 ta** to'lov |
| 4 | **Kasr summa** (100.5) | Server 500 xato berardi | Barcha pul maydonlariga yagona `@IsMoney` qoidasi: butun dollar, 1 milliardgacha (sotuv, avvalgi mashina, to'lov, xarajat, mashina narxi) | 400 va aniq xabar |
| 5 | **Juda katta summa** (10¹⁸) qabul qilinardi | 2⁵³ dan keyin hisob-kitob aniqligini yo'qotadi | Yuqoridagi qoida | 400 "Summa juda katta" |
| 6 | **Amalda olingan boshlang'ich to'lov kelishilgandan ko'p** bo'lsa ham qabul qilinardi | Qarz va jadval bir-biriga zid chiqardi | Rad etiladi | 422 |
| 7 | **Birinchi to'lov sanasi sotuvdan oldin** bo'lishi mumkin edi | Shartnoma darhol "kechikkan" bo'lardi | Rad etiladi | 422 |
| 8 | **Kelajakdagi sana bilan sotuv** qabul qilinardi | Hisobotlar va kechikish noto'g'ri chiqardi | Rad etiladi | 422 |

To'g'ri sotuv va to'lovlar avvalgidek qabul qilinadi (nazorat holatlarida tekshirildi). Web va mobil hech qachon kasr summa yubormaydi, shuning uchun yangi qoidalar ularga ta'sir qilmaydi.

### 6.3 Boshlang'ich to'lov qoldig'i — qaror: o'zgartirilmaydi
Mobil ilova boshlang'ich to'lov qoldig'ini birinchi oylik to'lov kunidan keyin "kechikkan" deb hisoblaydi, backend va web esa sotuvning ertasidan. Siz tushuntirganingizdek, ish jarayonida boshlang'ich to'lov sifatida **amalda olingan pul** yoziladi, qolgani esa oylarga bo'linadi. Saytda ham, telefonda ham "kelishilgandan kam olindi" degan maydon yo'q (kod bilan tekshirildi). Shuning uchun bu farq yangi sotuvlarda **hech qachon yuzaga chiqmaydi**. Sizning qaroringiz bilan bu qism avvalgidek qoldirildi.

### 6.4 Tekshirildi — muammo topilmadi
- To'lovni bekor qilish: yopilgan shartnoma qayta faol bo'ladi; boshlang'ich to'lovni bekor qilib bo'lmaydi.
- Sotuvni bekor qilish: barcha to'lovlar bekor qilinadi, mashina omborga qaytadi, kassa hisobotiga tushmaydi.
- Oy oxiri sanalari (31 → 28/29/30) uchala joyda bir xil siljiydi.
- Taqsimot (FIFO): avval boshlang'ich qoldig'i, keyin eski oylardan boshlab.
- Mobil sotuv oynasida ustama foiz har doim 0 — backend bilan mos.

## 7. Bu bosqichda o'zgargan fayllar

- **Backend:** `src/common/filters/http-exception.filter.ts`; chuqur QA'da: `src/common/decorators/money.decorator.ts` (yangi), `payments.service.ts`, `sales.service.ts`, `clients.service.ts`, `reports.service.ts`, `notifications.service.ts`, pul summasi bor DTO'lar (sotuv, avvalgi mashina, to'lov, xarajat, mashina), 2 ta spec fayli (yangi tranzaksiya qadamlari uchun mock)
- **Web:** `src/store/app.tsx`, `src/pages/SellPage.tsx`, `src/lib/texts.ts`
- **Mobil:** `lib/features/cars/data/repositories/remote_inventory_repository.dart`, `lib/core/services/sms_service.dart`, `lib/features/report/presentation/screens/kassa/street_money_page.dart`
