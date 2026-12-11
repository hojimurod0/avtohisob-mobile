# AvtoHisob — loyihaning to'liq holati

Sana: 2026-12-02.

## 0. Umumiy rasm

AvtoHisob — avtosalonlar uchun hisob tizimi: mashina kirimi, sotuv (naqd va nasiya), to'lovlar, qarzdorlar, xarajatlar, foyda va hisobotlar.

- **Bitta server, bitta domen, ko'p salon.** Ma'lumotlarning hammasi bitta bazada turadi. Har salonning ma'lumoti alohida ajratilgan.
- **Valyuta faqat dollar.** Pul butun dollarda saqlanadi, kasr yo'q.
- **4 ta kirish nuqtasi:**
```
 Flutter mobil ─┐                          ┌─ PostgreSQL (Prisma)
 React veb ─────┼─ HTTPS /api/v1 ─ NestJS ─┼─ disk: rasmlar, pasportlar
 /admin panel ──┤                          └─ Firebase (push xabarlar)
 /q/<token> ────┘ (mijozning qarz sahifasi, loginsiz)
```
- **3 ta alohida git repo:**
  - ildiz — mobil, `main` branch;
  - `backend/` — `avtohisob` branch;
  - `frontend/` — `avtohisob` branch.
- **Holat:** kod tayyor, audit qilingan, P1 muammolar tuzatilgan, yakuniy test o'tgan, admin panel jonli sinalgan.
  - Commit hali qilinmagan.
  - Server va domen yo'q.

---

## 1. Backend (`backend/`)

**Texnologiyalar:**
- Node 22, NestJS 12, Express 5, TypeScript 6, ESM
- Baza: Prisma 7 + PostgreSQL
- Kirish: JWT (`passport-jwt`), `bcrypt`
- Himoya: `helmet`, `compression`, `@nestjs/throttler` (so'rovlar sonini cheklash), CORS ro'yxati
- Cron (`@nestjs/schedule`), health (`@nestjs/terminus`), Swagger (`/api/docs`, parol bilan)
- `multer` (fayl yuklash), `exceljs` (parolli Excel eksport), `firebase-admin` (push)
- Test va lint: Vitest 4, supertest, oxlint, prettier

**Uslub: har domen uchun alohida modul (NestJS).** Katta servislar kichik yordamchi fayllarga bo'lingan: `sales-create.ts`, `sales-legacy.ts`, `payments-create.ts`, `*-format.ts` va hokazo.

**Hamma so'rovga umumiy qatlam:**
- `TransformInterceptor` — javobni bir xil `{data}` ko'rinishiga o'raydi.
- `HttpExceptionFilter` + `prisma-error.mapper` — xatolar bir xil kod bilan chiqadi (`FORBIDDEN_FOR_STAFF`, `DEALERSHIP_BLOCKED` va hokazo).
- `ValidationPipe` — DTO tekshiruvi.
- Javob kalitlari `snake_case`.
- `request-logger` — log yozadi, parol va tokenni yashiradi.

**Modullar:**

| Modul | Nima qiladi |
|---|---|
| `auth` | Login (telefon + 4 xonali PIN), refresh token (30 kun), logout, `me`, PIN almashtirish. PIN'ni taxmin qilishdan himoya (S-1): bloklash 15 daqiqa → 1 soat → 24 soatgacha o'sib boradi, javobda `Retry-After`. Xodim PIN bilan ham shu yerda kiradi. |
| `admin` | Super-admin: salon ochish, bloklash, obuna muddati, PIN tiklash, statistika (4-bo'limda batafsil). |
| `staff` | Egasi xodim qo'shadi, bloklaydi, PIN'ini tiklaydi. |
| `cars` | Mashinalar: ombor, xarajatlar, rasm galereyasi (8 tagacha), sotuvchining pasport rasmi. |
| `sales` | Sotuv (naqd/nasiya), oldindan hisob (preview), eski qarzlarni kiritish, bekor qilish (faqat egasi), to'lov jadvali, xaridor pasporti. |
| `payments` | To'lov qabul qilish (`Idempotency-Key` bilan, ikki marta yozilmaydi), to'lovni bekor qilish (faqat egasi, qatorni qulflab), chek. |
| `clients` | Mijozlar va qarzdorlar ro'yxati. |
| `reports` | Kassa, bugungi to'lovlar, oylik hisobot, muddati o'tganlar. |
| `overheads` | Salonning umumiy xarajatlari (ijara, svet va hokazo). |
| `notifications` | Ichki bildirishnomalar; har 5 daqiqada cron eslatmalarni tekshiradi. |
| `devices` + `firebase` | Telefon tokenlari, push xabarlar. |
| `public-links` | Mijozga qarz havolasi `/q/<token>`: pasport va telefon ko'rinmaydi. |
| `settings` | Salon sozlamalari (faqat egasi). |
| `health` | `/health`: baza va diskni tekshiradi. |

Eski `sync/import` moduli audit natijasida **olib tashlandi**: u qoidalarni chetlab o'tardi.

**Baza:** 13 model.
- Modellar: `Dealership`, `Staff`, `RefreshToken`, `Car`, `Sale`, `Payment`, `SaleSchedule`, `DeviceToken`, `Notification`, `AuditLog`, `CarExpense`, `Overhead`, `CarPhoto`.
- 22 ta migratsiya, oxirgisi `20261202100000_staff_and_public_links`.
- Har jadvalda `dealershipId` bor. Salonlarni ajratish servis qatlamida (`dealership-access.ts`, `CurrentDealership`).

**Rollar:**
- **Egasi (`owner`)** — hammasini qiladi.
- **Xodim (`staff`):**
  - qila oladi: mashinalar va mijozlarni ko'rish, mashina olish va sotish, to'lov qabul qilish;
  - ko'radi: har bir mashinaning olingan narxi, xarajatlari va shu sotuvning foydasi (egasining qarori, 2026-12-10: xodim sotadi, shuning uchun narxni bilishi kerak);
  - qila olmaydi: salonning umumiy hisobotlari (davr foydasi, kassa, umumiy xarajatlar), zaxira, avvalgi mashinalarni ko'rish, sotuvni yoki to'lovni bekor qilish, mashinani o'chirish, sozlamalar, xodimlar.
  - Bular kodda `RolesGuard`, `@OwnerOnly()` va `staff-response.interceptor` bilan ta'minlangan. Interceptor xodimga ketadigan javobdan faqat salon bo'yicha umumiy ko'rsatkichlarni (`STAFF_HIDDEN_KEYS`: sof foyda, umumiy xarajat va h.k.) olib tashlaydi.

**Obuna tugashi (egasining qarori, 2026-12-10):** tugashidan oldin egaga ogohlantirish chiqadi; muddat o'tgach salon yopiladi (403 `SUBSCRIPTION_EXPIRED`, ma'lumot saqlanadi); diler bog'langach super-admin obunani uzaytirib ochadi.
  - Taqiqlangan joyga xodim kirmoqchi bo'lsa — 403 `FORBIDDEN_FOR_STAFF`.

**Throttle (so'rovlar soni chegarasi):**
- Chelak har foydalanuvchi va har endpoint uchun alohida.
- Login uchun bitta IP'dan daqiqasiga 10 ta urinish.
- Qarz havolasi uchun daqiqasiga 20 ta.

**Deploy:**
- GitHub Actions → SSH → PM2 (1 nusxa, 1 GB) → nginx HTTPS.
- Zaxira skriptlari: `scripts/backup/`.
- Batafsil: `DEPLOY.md`.

---

## 2. Veb (`frontend/`)

**Texnologiyalar:**
- React 18.3, TypeScript 5.5, Vite 5.4, React Router 6.26, `lucide-react` ikonkalari, oddiy CSS
- State kutubxonasi yo'q: React Context (`src/store/`)
- HTTP kutubxonasi yo'q: o'z `fetch` o'rami (`src/api/http.ts`)
- Test: Vitest

**Uslub (papkalar):**
- `pages/` — ekranlar.
- `components/` — qayta ishlatiladigan bo'laklar.
- `store/` — ilova holati: `app.tsx` (kirish, offline).
- `api/` — `remote.ts` haqiqiy server bilan ishlaydi, `mock.ts` faqat `VITE_MOCK` rejimida.
- `lib/` — sof hisob funksiyalari: qarz, foyda, davr va hokazo.

**Sahifalar:** Mashinalar, mashina kartasi, mashina qo'shish, Mijozlar, Shartnoma, Nasiya hisoboti, Kirim, Foyda va xarajat, Umumiy hisobot, Sotilganlar, Avvalgi mashinalar (eski qarzlar), Bildirishnomalar, Sozlamalar, Xodimlar, Ma'lumotlarni saqlash (Word/Excel; kun, hafta, oy, yil kesimida), Login.
- Menyuda "Sotish" tabi yo'q: sotuv mashina kartasidan boshlanadi.

**Imkoniyatlar:**
- **Rasmlar:** serverda saqlanadi, token bilan ochiladi (`useProtectedImage`). Eski IndexedDB rasmlari serverga ko'chiriladi.
- **Offline:** IndexedDB'da so'nggi holat saqlanadi, `public/sw.js` (service worker) ishlaydi. Server javob bermasa (5xx yoki tarmoq yo'q) — chiqarib yubormaydi, "offline" deb ko'rsatadi.
- **Yuklanishda:** shimmer.
- **Ro'yxatlar:** `limit=500` bilan yuklanadi. 429 kelsa — "keyinroq urinib ko'ring" deb ko'rsatib, avtomatik qayta urinadi.
- **Pul yozadigan so'rovlar:** `Idempotency-Key` bilan.

**Kirish nuqtalari (2 ta):**
- `index.html` — asosiy ilova va `/admin` (admin alohida lazy chunk, kerak bo'lganda yuklanadi).
- `q.html` — mijozning ochiq qarz sahifasi (`src/public/`).

**Deploy:** `production` branch → GitHub Actions → serverdagi nginx (statik). Vercel ishlatilmaydi. Yagona qo'llanma: `backend/DEPLOY.md`.

---

## 3. Mobil (ildiz, Flutter)

**Texnologiyalar:**
- Flutter, Dart ≥3.8
- `flutter_bloc` 9 + `equatable`
- `get_it` 9 (DI)
- `dio` 5 (HTTP)
- `json_serializable` (`*.g.dart`)
- `flutter_secure_storage` (token), `shared_preferences`
- `firebase_messaging` + local notifications
- `image_picker`, `share_plus`, `url_launcher`, `path_provider`
- Lint: `flutter_lints` + strict rejim

**Uslub — Clean Architecture:**
- `lib/features/<bo'lim>/` ichida uch qatlam:
  - `data` — API, model, repository implementatsiyasi;
  - `domain` — entity, repository interfeysi, usecase;
  - `presentation` — BLoC/Cubit va ekranlar.
- Bo'limlar: `auth`, `cars`, `clients`, `costs`, `notifications`, `reminders`, `reports`, `sales`, `settings`, `staff`.
- `lib/core/` — network (ApiClient, offline kesh), di (`injection.dart`), theme, widgets, demo, utils, error.
- Pastki menyu: **Mashinalar · Mijozlar · Hisobot · Foyda** (`HomeTab`). Xodimga Hisobot va Foyda ko'rinmaydi.

**Imkoniyatlar:**
- **Offline:** GET javoblari faylga keshlanadi (`OfflineCache`).
- **Ma'lumotni yangilash:** yozuvdan keyin faqat o'zgargan obyekt yangilanadi; ilova qayta ochilganda to'liq yangilash 5–10 daqiqada bir marta.
- **Demo rejim:** `core/demo/`, internetsiz ishlaydi. Demo xodim: 90 111 22 33 / 1111.
- **Android:** `uz.avtohisob.mobile`, versiya 1.0.0. Test uchun `flutter test --concurrency=1`.

---

## 4. Admin panel — to'liq mantiq

**Kim:** faqat biznes egasi. Salonlar bu panelni ko'rmaydi.

### Backend qismi (`backend/src/modules/admin/`)

| Fayl | Vazifa |
|---|---|
| `admin-config.ts` | Sozlama faqat env'dan: `ADMIN_LOGIN`, `ADMIN_PASSWORD_HASH` (`npm run admin:hash` bilan olinadi), `ADMIN_JWT_SECRET` (kamida 32 belgi, salonlarnikidan boshqa), ixtiyoriy `ADMIN_ALLOWED_IPS`. Uchtasidan biri bo'lmasa, butun `/admin` 404 qaytaradi, ya'ni panel "yo'q" bo'lib ko'rinadi. |
| `admin-auth.service.ts` | Login va parol tekshiruvi (bcrypt), alohida admin JWT. |
| `admin.guard.ts` | Faqat admin tokeni o'tadi; IP ro'yxati berilgan bo'lsa, faqat o'sha IP'lar. |
| `admin.controller.ts` | Endpointlar (pastdagi jadval). |
| `admin.service.ts` | Ro'yxat, yaratish, o'zgartirish, PIN tiklash, statistika. |
| `admin-dates.ts` | Obuna muddati hisobi. |
| `admin-storage.ts` | Disk hajmi: yuklangan fayllar va bo'sh joy. |
| `dto/admin.dto.ts` | Kiruvchi ma'lumot tekshiruvi. |

**Endpointlar (`/api/v1/admin/...`):**

| Endpoint | Nima qiladi |
|---|---|
| `POST auth/login {login, password}` | Admin kirishi (daqiqasiga 10 urinish). |
| `GET dealerships?search=&page=` | Salonlar ro'yxati: nom, telefon, holat, obuna, oxirgi kirish. |
| `POST dealerships {dealership_name, owner_name, phone, password}` | Salon va egasining akkauntini ochadi. Telefon band bo'lsa — 409. |
| `PATCH dealerships/:id {status, paid_until, ...}` | Bloklash yoki ochish, obuna muddati, nomni tahrirlash. |
| `POST dealerships/:id/reset-password {password}` | Egasiga yangi PIN. Eski tokenlar bekor bo'ladi. |
| `GET stats` | Jami, faol, bloklangan, muddati o'tgan salonlar va disk. |

Har admin amali `AuditLog`'ga yoziladi: `ADMIN_CREATE`, `BLOCK`, `UNBLOCK` va hokazo.

**Bloklash mantig'i:**
- `status: blocked` bo'lsa:
  - egasi ham, xodimlari ham kira olmaydi (`403 DEALERSHIP_BLOCKED`);
  - eski tokenlari ham darhol ishlamay qoladi;
  - boshqa salonlarga ta'sir qilmaydi.
- `paid_until` o'tib ketsa — `403 SUBSCRIPTION_EXPIRED`. Muddat uzaytirilsa, kirish darhol qaytadi.

### Frontend qismi (`frontend/src/admin/`)

| Fayl | Vazifa |
|---|---|
| `AdminApp.tsx` | Admin ilovasining ildizi va marshrutlar. |
| `store.tsx` | Admin tokeni va holat (salonlarnikidan alohida). |
| `api.ts` | Admin API chaqiruvlari. |
| `mock.ts` | Serversiz sinash uchun soxta ma'lumot. |
| `types.ts`, `lib.ts`, `admin.css` | Turlar, yordamchi funksiyalar, uslub. |
| `pages/AdminLoginPage.tsx` | Login va parol kiritish. |
| `pages/DealershipsPage.tsx` | "Avtosalonlar" sahifasi: yuqorida statistika kartalari, ostida qidiruv, ro'yxat, sahifalash, "Yangilash" tugmasi. |
| `components/parts.tsx` | Statistika kartalari: Jami salonlar, Faol, Bloklangan, Muddati o'tgan, Disk. |
| `components/DealershipList.tsx` | Jadval: Salon, Telefon, Holat, Obuna, Oxirgi kirish. |
| `components/CreateDealershipModal.tsx` | "Yangi salon" oynasi: salon nomi, egasining ismi, telefon (login), PIN. Saqlangach "Akkaunt ochildi" oynasida kirish ma'lumoti chiqadi — uni egasiga berasiz. |
| `components/DealershipModal.tsx` | Salon kartasi: ma'lumotni tahrirlash, bloklash yoki ochish, obuna muddati (tayyor variantlar yoki aniq sana), "Parolni tiklash" (yangi PIN). |

**Ish jarayoni:**
1. Admin salonga akkaunt ochadi, masalan: telefon 912345678, PIN 1234.
2. Salon egasi shu telefon va PIN bilan veb yoki mobil ilovaga kiradi.
3. Egasi "Xodimlar" bo'limida xodim qo'shadi. Xodim ham o'z telefoni va PIN'i bilan kiradi.
4. To'lov qilinmasa, admin salonni bloklaydi yoki obuna muddati o'zi tugaydi.

**Jonli sinov natijasi:** 10 salon va 50 xodim bilan 123 ta tekshiruvdan 123 tasi o'tdi, panel tugmalari bilan bloklash ham ishladi.

---

## 5. Biznes mantig'i (asosiy oqimlar)

**Mashina olish:**
- Kiritiladi: model, yil, raqam, olingan narx.
- Ixtiyoriy: sotuvchining pasporti, rasmlar.
- Har mashinaga alohida xarajat qo'shiladi: ta'mir, yoqilg'i va hokazo. Bu tannarxga qo'shiladi.

**Sotish:**
- Naqd — darhol yopiladi.
- Nasiya — boshlang'ich to'lov va oylar soni kiritiladi, `SaleSchedule` (to'lov jadvali) yaratiladi.
- Xaridor pasporti ixtiyoriy.

**To'lov:**
- Jadval bo'yicha qabul qilinadi, qarz qayta hisoblanadi.
- Oxirgi to'lovdan keyin sotuv avtomatik yopiladi (`CLOSED`).
- To'lovni bekor qilish faqat egasida. Bunda qator qulflanadi va holat qayta hisoblanadi.

**Qarzdorlar:**
- Muddati o'tganlar ro'yxatda va bildirishnomalarda chiqadi.
- "Eslatma yuborish" tugmasi: SMS, Telegram yoki matnni nusxalash — qo'lda yuboriladi.
- Qarz havolasi `/q/<token>`: mijoz qolgan qarz va jadvalni ko'radi. Pasport va telefon ko'rinmaydi. Havolani bekor qilish mumkin.

**Foyda:**
- Formula: sotuv narxi − (olingan narx + mashina xarajatlari).
- Davr bo'yicha umumiy xarajatlar ham ayriladi.
- Hisob uch platformada bir xil (audit tasdiqlagan).

**Eski qarzlar ("Avvalgi mashinalar"):** tizimdan oldin sotilgan nasiyalarni kiritish uchun.

---

## 6. Sifat, test va audit

**Testlar:**
- Backend: 198/198, oxlint 0, tsc 0
- Veb: 21/21
- Mobil: 274/274, `flutter analyze` 0 xato

**Audit ballari (10 dan):**

| Yo'nalish | Ball |
|---|---|
| Backend arxitektura | 8 |
| Backend kod | 8 |
| Baza | 7 |
| Backend xavfsizlik | 7 |
| Veb arxitektura | 6 |
| Veb kod | 7 |
| Flutter | 8 |
| Katta hajmdagi ma'lumot | 3 |
| Moslik | 7 |
| Testlar | 6 |
| Tezlik | 5 |
| Production tayyorligi | 5 |

- P0 (jiddiy) — yo'q.
- P1 (4 ta) — hammasi tuzatildi: PIN himoyasi, `sync` olib tashlandi, veb va mobil yuklash.
- P2 — 8 ta qolgan (ixtiyoriy). Masalan: hisobotlar xotirada hisoblanadi, ya'ni juda ko'p ma'lumotda sekinlashadi; monitoring yo'q.

**Hujjatlar:**
- `docs/ISH-REJA-v2.md` — asosiy reja
- `docs/audit/YAKUNIY-HISOBOT.md` — audit
- `docs/API-v2-xodimlar-havola.md`
- `backend/DEPLOY.md`

---

## 7. Qolgan ishlar

1. **Commit** — egasi aytganda.
2. **Server va domen** — server tayyor bo'lganda. Kerak bo'ladi:
   - env'da `TRUST_PROXY=1`;
   - admin sozlamalari;
   - zaxira.
3. **Mobil reliz** — yangi AvtoHisob imzo kaliti va server manzili bilan APK/AAB. Hozirgi sinov APK'si eski kalit bilan imzolangan.
4. **Ixtiyoriy:**
   - P2 tuzatishlar;
   - login chegarasini daqiqasiga 10 tadan 30 taga ko'tarish.
