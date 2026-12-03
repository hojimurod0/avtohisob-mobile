# Frontendchi AI uchun prompt — ishonchlilik va tozalash (web, v1.5)

> Quyidagi matnni to'liq nusxalab AI ga (Cursor, Claude, ChatGPT va h.k.) bering. AI `frontend-final` loyihasi
> ichida ishlasin.

---

Sen tajribali React + TypeScript dasturchisan. Bizda **AvtoHisob** veb-ilovasi bor (`frontend-final`: React 18,
TypeScript, Vite, react-router, lucide-react). U avtosalon uchun: mashinalar ombori, naqd va nasiya sotuv, to'lovlar,
qarzdorlar, kassa. Mobil ilova (Flutter, v1.5.0) bilan bitta backendga ulangan:
- API: `VITE_API_URL=/api/v1` (Vercel proxy → backend);
- javob `{ success, data, error, meta }` konvertida, maydonlar `snake_case`, ID lar UUID (satr);
- token `Authorization: Bearer …`, 401 da refresh token bilan yangilanadi.

Mobil ilovada quyidagi muammolar topilib tuzatildi. Veb-sayt ham **xuddi shunday** ishlashi kerak, aks holda sayt va
telefon bir xil ma'lumotni har xil ko'rsatadi yoki pul ikki marta yozilib qoladi.

**Ish tartibi:**
1. Avval loyihani o'qib chiq: `src/api/` (`http.ts`, `remote.ts`, `mappers.ts`, `mock.ts`, `types.ts`), `src/lib/`,
   `src/pages/` (ayniqsa sotish, mijoz/shartnoma, mijozlar ro'yxati, mashina formasi, kassa/hisobot, bildirishnomalar).
2. Har bir bo'limni alohida tekshir: muammo saytda **bor-yo'qligini** kodda aniqla. Yo'q bo'lsa, tegma va hisobotda
   "muammo yo'q" deb yoz.
3. O'zgarishlarni **mavjud kod uslubida** qil, yangi kutubxona qo'shma. Mock rejim (`npm run dev:mock`) ham ishlasin.
4. Oxirida `npm run build` (tsc + vite) xatosiz o'tsin. Test bo'lsa — ular ham o'tsin.
5. Oxirida qisqa hisobot ber: har bo'lim bo'yicha nima topding, nima o'zgartirding (fayl nomlari bilan), nima qoldi.

---

## 1. To'lov ikki marta yozilmasin (eng muhim)

**Muammo:** internet sekin bo'lsa, `POST /sales/:id/payments` serverda yozilib ulguradi, lekin javob kelmaydi
(timeout / tarmoq xatosi). Foydalanuvchi xato ko'radi, qayta bosadi — to'lov **ikkinchi marta** yoziladi.

**Talab:**
- Har bir to'lov urinishiga noyob kalit yarat (`crypto.randomUUID()`) va `Idempotency-Key` sarlavhasida yubor.
  Backend uni hali qo'llamasligi mumkin — e'tiborsiz qoldiradi, zarari yo'q.
- Yuborishdan **oldin** shu shartnomaning to'lovlari ID larini eslab qol (`GET /sales/:id/payments`).
- Javob **kelmasa** (tarmoq xatosi, timeout — 4xx/5xx emas): `GET /sales/:id/payments` ni qayta o'qi. Oldin bo'lmagan,
  bekor qilinmagan (`is_voided=false`), **summasi va sanasi bir xil** to'lov bo'lsa — bu muvaffaqiyat: kvitansiyani shu
  to'lovdan ko'rsat, yana yuborma.
- Tekshirib ham bo'lmasa: xato ko'rsat — "To‘lov saqlanganini tekshirib bo‘lmadi. Internet tiklangach qayta bosing —
  takror yozilmaydi". Shu to'lov (shartnoma + summa + sana + usul) uchun **kalit va oldingi ID larni saqlab qol**.
  Qayta bosilganda avval yana tekshir, topilmasa **o'sha kalit** bilan yubor.
- Tugma yuborish paytida bloklansin (ikki marta tez bosish ham ikkita so'rov yubormasin).

## 2. Sotuv ham ikki marta yaratilmasin

**Muammo:** `POST /sales` javobi kelmay qolsa, qayta bosganda server 409 "Bu mashina allaqachon sotilgan" qaytaradi —
foydalanuvchi sotuv bo'lmadi deb o'ylaydi.

**Talab:** tarmoq xatosi yoki 409 kelsa, `GET /sales?status=all` dan **shu mashina + shu xaridor ismi** (katta-kichik
harfsiz) bo'yicha bekor qilinmagan sotuvni qidir. Topilsa — muvaffaqiyat (shu sotuv sahifasiga o't). Topilmasa va 409 bo'lsa —
"Bu mashina boshqa joyda sotilgan" deb ko'rsat va ro'yxatlarni yangila.

## 3. Naqd / Nasiya guruhi — 3 oygacha nasiya "Naqd" da

Qoida (mobil ilovada shunday, o'zgartirma — faqat saytda bir xil ekanini tekshir):
- **Naqd** guruhi: naqd sotuv (`type === 'cash'`) **va** muddati 3 oy yoki undan kam nasiya (`type === 'plan' && months <= 3`).
- **Nasiya** guruhi: muddati 3 oydan ko'p nasiya (`type === 'plan' && months > 3`).
- Bu faqat guruhlash: shartnomaning o'zi nasiya bo'lib qoladi — oylik jadval, qarz, kechikish hisoblanadi; shartnoma
  sahifasida turi "Nasiya (N oy)" deb ko'rinadi.
- Tab sonlari, filtr va qidiruv shu qoida bo'yicha bo'lsin. Qoida bitta joyda (masalan, `isCashLike(sale)` yordamchi
  funksiyasida) yozilsin, sahifalarda takrorlanmasin.

## 4. Mashina: keraksiz maydonlar va foyda olib tashlansin

Mobil ilovada olib tashlandi, saytda ham olib tashla:
- mashinaning **rangi, probegi, VIN, rasmi** — forma, karta, tafsilot sahifasi, qidiruv, tiplar, mapper, mock;
- **olingan narxi** (purchase price) va uni xarajat sifatida yozish ("Mashina olingan narxi");
- **mashina xarajatlari** bo'limi (`/cars/:id/expenses`) va **foyda / marja** hisoboti, kartasi, sahifasi.

Mashinada qoladi: nomi (model), yili, davlat raqami (yoki "Raqamsiz"), narxi, "Kimdan olindi" (ism, telefon — izohda),
holati (omborda / sotilgan). Serverga `POST/PUT /cars` da faqat `model, year, plate, price, note` yuboriladi
(server ortiqcha maydonga 400 qaytaradi).

## 5. Pasport: saytda rasm yuklanmaydi

- Saytda pasport **rasmini yuklash** tugmalarini olib tashla. Uning o'rniga **ID-karta raqami** (`AD1234567`) va
  **JShShIR** (14 raqam) kiritiladi — sotishda va shartnoma sahifasida tahrirlash (`PUT /sales/:id/passport`).
- Telefon yuklagan rasmlar bo'lsa, ko'rish (faqat ko'rish) qolishi mumkin; yo'q bo'lsa (404) sahifa buzilmasin.

## 6. Bildirishnomalar ko'p bo'lsa

**Muammo:** "Hammasini o'qildi" har bir xabar uchun alohida so'rov yuborardi; server daqiqasiga 100 ta so'rovga ruxsat
beradi — xabarlar ko'p bo'lsa 429 kelib, ekranda "o'qildi", serverda esa o'qilmagan bo'lib qoladi.

**Talab:**
- Avval `POST /notifications/read-all` ni sina. 404/405 kelsa — eslab qol (keyin qayta sinama) va zaxira yo'lga o't.
- Zaxira: `POST /notifications/:id/read` ni **5 tadan**, oralig'ida ~600 ms pauza bilan yubor. 429 kelsa — to'xta.
- Ekranda darhol "o'qildi" ko'rsat, lekin serverga **yetmagan** xabarlarni yana "o'qilmagan" qilib qaytar.
- "O'qildi" jarayonida tugma bloklansin (ikki marta bosilmasin).

## 7. Ma'lumot ko'payganda

- Ro'yxatlarni (`/cars`, `/sales`, `/payments`) `limit=100` bilan sahifalab ol (server hozir 100 dan kattasiga 400
  qaytaradi), `meta.total_pages` bo'yicha hamma sahifani yig'.
- Brauzer oynasiga qaytilganda (focus / visibilitychange) hamma ro'yxatni har safar qayta yuklama — oxirgi yuklashdan
  kamida 1 daqiqa o'tgan bo'lsin.
- **429** kelsa: faqat GET so'rovlarini `x-ratelimit-reset` (sekund, ko'pi bilan 20) kutib, **3 martagacha** qayta yubor.
  POST/PUT/DELETE ni avtomatik qayta yuborma (1-bo'limdagi tekshiruv bilan hal qilinadi).
- Bir vaqtda bir xil ro'yxat uchun bir nechta so'rov ketmasin: ketma-ket yangilashlar bitta so'rovga birlashsin
  (masalan, to'lovdan keyin ro'yxatlar 3 marta emas, 1 marta yuklansin).
- Sahifalar orasida o'tganda (masalan, kassa ↔ mijozlar) ma'lumot keraksiz qayta yuklanmasin — qisqa kesh yetadi.

## 8. Tarmoq qatlami (`src/api/http.ts`) tekshiruvi

- 401 kelsa refresh **bir marta** chaqirilsin: bir vaqtda 5 ta so'rov 401 olsa ham bitta refresh, qolganlari uni kutsin.
  Refresh ham o'xshamasa — tokenlarni o'chir va login sahifasiga qaytar.
- Login, register, refresh so'rovlariga `Authorization` qo'shilmasin.
- Server xatosi foydalanuvchiga **o'zbekcha** ko'rsatilsin: `error.details[0]` bo'lsa shu, aks holda `message`.
  Kutilmagan format (JSON emas, `data` yo'q) sahifani buzmasin va tugmani "yuklanmoqda" holatida qotirib qo'ymasin.
- Server manzili kodda yozilmasin — faqat `VITE_API_URL` (va Vercel proxy sozlamasi). Kodda `45.151.122.12` qolmasin.

## 9. Xavfsizlik

- Parol/PIN, tokenlar konsolga yozilmasin (`console.log` larni tekshir).
- Pasport raqami, JShShIR, telefon URL query parametrlariga qo'yilmasin.
- Chiqishda (logout) xotiradagi (localStorage/sessionStorage) ma'lumot va keshlar tozalansin — keyingi foydalanuvchi
  oldingisining ma'lumotini ko'rmasin.
- "Namuna ma'lumot yuklash" kabi tugma bo'lsa — faqat dev rejimda (`import.meta.env.DEV`) ko'rinsin, production'da
  haqiqiy serverga soxta ma'lumot qo'shib yubormasin.

## 10. Sanalar va pul

- Pul doim butun son (so'm), `number` bilan qo'shib-ayirishda kasr chiqmasin.
- `"2026-10-17"` kabi kun sanasi `new Date("2026-10-17")` bilan UTC deb o'qilib, Toshkentda bir kun orqaga surilmasin —
  kun sanasini lokal sana sifatida o'qi.
- To'lov sanasi kelajakda yoki sotuv sanasidan oldin bo'lmasin; summa qoldiq qarzdan ko'p bo'lmasin (server ham tekshiradi,
  lekin sayt oldindan aytsin).

---

**Hisobot formati (oxirida):**

| Bo'lim | Saytda muammo bormidi | Nima qilindi (fayllar) |
|---|---|---|
| 1. To'lov dublikati | ha/yo'q | … |
| … | … | … |

Va: `npm run build` natijasi, qolgan ishlar (backend kutilayotgan narsalar: `read-all`, `Idempotency-Key`).
