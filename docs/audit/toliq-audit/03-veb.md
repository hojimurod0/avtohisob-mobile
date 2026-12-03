# 3-faza: Veb frontend (React) — admin panel, mijoz sahifasi, PWA

> Asosiy hisobot: [`../TOLIQ-AUDIT-2026-12-03.md`](../TOLIQ-AUDIT-2026-12-03.md) — 11-bo'lim va 6-bo'limning veb qismi.
> Kod o'qilgan vaqt: 2026-12-03 (3-faza sessiyasi). `frontend/src/**` (~15 300 qator, 110+ fayl), `public/sw.js`, `index.html`, `q.html`, `vite.config.ts`, `vercel.json`, `deploy/nginx*.conf`, mavjud `dist/` (build 2026-12-03 02:48; `src/` undan keyin o'zgarmagan — `find -newer` bo'sh).
> Jonli tekshiruv: veb `:5190` audit vaqtida **ishlamayotgan edi** (port tinglanmaydi) — UI brauzerda ishga tushirilmadi, server ham ishga tushirilmadi. Backend `:4000` ga faqat `GET` + 1 ta egasi login `POST` (faqat `last_login_at` yozadi); login ma'lumoti `release/lokal-sinov.txt` dan skript ichida o'qildi, qiymati hech qayerga chiqarilmadi. Bazaga boshqa yozuv yo'q.
> Belgilar: **[F]** — koddan yoki jonli so'rovdan tasdiqlangan fakt; **[T]** — taxmin/xulosa; **[?]** — tekshirilmagan.

---

## Qisqa xulosa

- **Veb puxta yozilgan "yupqa API + qalin klient" ilova [F].** Barcha mashina/sotuv/to'lovlar har yangilanishda to'liq yuklanadi (`remote.ts:84-95`), qarz, jadval, kechikish, kassa, tannarx va foyda brauzerda hisoblanadi (`store/app.tsx:320-355`, `lib/{installment,kassa,costs}.ts`). Backend qaytaradigan `summary` va `/reports/cash` **ishlatilmaydi** — `/reports/cash` har yangilanishda so'raladi, lekin natija hech qaysi sahifaga berilmaydi (WEB-01). Bu BL-01/BL-02/BL-03 ning veb tomonini tasdiqlaydi.
- **Xatolar bilan ishlash yaxshi [F]:** 30/120 s timeout, 401 → bitta umumiy refresh, 429 → `Retry-After` bo'yicha avtomatik qayta urinish, 5xx/tarmoqda IndexedDB'dagi oxirgi nusxa (faqat o'qish), to'lovda `Idempotency-Key`, `reloadSeq` poygasiga qarshi, `TOO_MANY_RECORDS` da jim kesish o'rniga aniq xato.
- **Auth/authz:** xodim UI cheklovlari (`owner()` yo'naltirish, menyu, tugmalar) backend `@OwnerOnly` matritsasi bilan mos [F]. Veb UI'da xodim uchun `is_legacy` yo'li **yo'q** — BL-04 faqat to'g'ridan-to'g'ri API orqali ochiq [F].
- **Asosiy zaif joylar:** bekor qilingan to'lovlar va bekor qilingan sotuvlar vebda umuman ko'rinmaydi, dialog esa aksini aytadi (WEB-02); tannarx saqlash atomik emas va bitta chekka holatda tannarxni ikki marta yozadi (WEB-03, BL-06); tokenlar `localStorage` da, hostingda CSP/xavfsizlik sarlavhalari yo'q (WEB-04); vebning moliyaviy yadrosi uchun unit test yo'q (WEB-05).
- **Mock kodi prod bundle'ga tushmaydi [F]** (`dist/` da `avtohisob.mock`, `mock-admin-token`, `mockPublicSale` yo'q). Mijoz sahifasi (`q.html`) alohida yengil kirish nuqtasi, javob maydonlari backend oq ro'yxati bilan to'liq mos [F].
- Yangi **Critical/High yo'q**. Medium: 5 (WEB-01…WEB-05); qolganlari Low/Info.

---

## 11. Web Frontend Audit

### 11.1 Tuzilma va holat boshqaruvi

| Qatlam | Holat | Dalil |
|---|---|---|
| Kirish | `index.html` → `main.tsx`: `/q/<token>` → `PublicDebtPage` (lazy), `/admin…` → `AdminApp` (lazy), aks holda `UiProvider → AppProvider → NotificationsProvider → App`. `q.html` — alohida kirish (`src/public/main.tsx`) | `main.tsx:12-51`; `vite.config.ts:31` [F] |
| Marshrutlar | 21 yo'l; xodimga yopiq: `/foyda`, `/saqlash`, `/nasiya`, `/naqd`, `/hisobot`, `/legacy`, `/legacy/new`, `/xodimlar` → `/cars` ga `Navigate` | `App.tsx:48-93` [F] |
| `ErrorBoundary` | faqat ichki marshrutlar atrofida; xato matnini ko'rsatadi va `/` ga qaytaradi. Login va admin panel o'ralmagan | `App.tsx:26-43,66` [F] |
| Repository | `Repository` interfeysi (`types.ts`), `remote.ts` / `mock.ts`; tanlov build vaqtida `VITE_MOCK==='1'` | `api/index.ts:6-12` [F] |
| Global holat | bitta `AppProvider` (386 qator): foydalanuvchi, barcha `cars/sales/payments`, sozlamalar, `cashReport`, xarajatlar keshi; hosilalar `summaryOf`, `costOf`, `profitOf`, `overdueSales`, `dueTodaySales` bitta `useMemo` da (har o'zgarishda barcha sotuvlar qayta hisoblanadi) | `store/app.tsx:63-380` [F] |
| Yangilash triggerlari | ilova ochilganda, login, har amaldan keyin `reload()`, oyna fokusida (30 s dan keyin), `online` hodisasi, kun almashganda, 429 dan keyin taymer | `app.tsx:191-255,175-178` [F] |
| Poyga | `reloadSeq` — faqat oxirgi `reload` natijasi qo'llanadi | `app.tsx:121-138` [F] |
| Bildirishnomalar | 60 s polling (`/notifications?page=1&limit=50`), oyna ko'ringanda 15 s dan eskirgan bo'lsa yangilash | `store/notifications.tsx:12,135-141` [F] |

Baho: kichik va o'qilishi oson; asosiy muammo arxitekturaviy (ARX-01/02) — veb backend hisobini takrorlaydi va hajmga chiziqli bog'liq.

### 11.2 API integratsiyasi (`api/http.ts`, `remote.ts`, `mappers.ts`)

| Jihat | Holat | Dalil |
|---|---|---|
| Javob formati | `{success,data}` dan `data` olinadi; `success:false` 200 bo'lsa ham xato | `http.ts:144-147,291` [F] |
| Xato matni | 5xx da server matni o'rniga o'zbekcha umumiy matn; "Validatsiya xatoligi" o'rniga `error.details`; `FORBIDDEN_FOR_STAFF` → "Bu amal faqat salon egasiga…" | `http.ts:85-97,291-307` [F] |
| Timeout | oddiy 30 s, fayl 120 s (`AbortController`) | `http.ts:249-251` [F] |
| 429 | faqat GET: `Retry-After` ≤ 20 s bo'lsa 2 martagacha qayta; aks holda tushunarli matn + `retryAfter`; store 5–120 s dan keyin o'zi qayta yuklaydi | `http.ts:269-275,300-305`; `app.tsx:174-178` [F] |
| 401 / refresh | bitta umumiy `refreshing` promise; tarmoq xatosida sessiya o'chirilmaydi; rad etilsa `tokenStore.clear()` + kirish sahifasi; asl so'rov sarlavhalari (shu jumladan `Idempotency-Key`) bilan qayta yuboriladi | `http.ts:330-367` [F] |
| Blok/obuna | 403 `DEALERSHIP_BLOCKED`/`SUBSCRIPTION_EXPIRED`, 401 `STAFF_BLOCKED` → tokenlar o'chadi, sabab `sessionStorage` orqali kirish sahifasida | `http.ts:50-83,323-328`; `LoginPage.tsx:15-16` [F] |
| `getAll` | sahifa 500, ≤ 200 sahifa; `meta.total_pages` bo'lmasa to'liq sahifa kelganda davom; oshsa `TOO_MANY_RECORDS` (jim kesmaydi). **Offset sahifalash** — yuklash paytida yozuv qo'shilsa dublikat/tushib qolish mumkin, `id` bo'yicha dublikat olib tashlanmaydi (WEB-08) | `http.ts:311-316,373-388` [F] |
| Idempotentlik | to'lov: oyna ochiq turgan paytda bitta kalit (`useRef`) → "Server javob bermadi"dan keyin qayta bosish ikkinchi to'lov yozmaydi. Sotuv, avvalgi sotuv, xarajat — kalitsiz (sotuvda backend `CAR_ALREADY_SOLD` himoya qiladi) | `ReceivePayment.tsx:27,41`; `remote.ts:353-358` [F] |
| Mapperlar | `mapSale` `summary`ni o'qimaydi; `promise_date/promise_note` — backendda yo'q maydon (jonli: `promise_date` kaliti 0 ta sotuvda), hech qayerda ko'rsatilmaydi; `mapUser` noma'lum rolni `owner` deb oladi (WEB-11) | `mappers.ts:109-144,169-180` [F] |
| Moslik bayroqlari | `VITE_API_V2!=='0'`, `VITE_API_PASSPORT!=='0'` (default yoqiq). O'chirilsa avvalgi belgisi, qo'lda jadval va pasport `note` ichiga `[[AVVALGI]]`, `[[JADVAL …]]`, `[[PASPORT …]]` bo'lib yoziladi, sotuvchi `localStorage` da — eski backend uchun o'lik kod (WEB-14) | `lib/legacy.ts:9,17-59,61-107`; `lib/passport.ts:7` [F] |
| URL xavfsizligi | `toSafeApiUrl`/`resolveMediaUrl`: HTTPS sahifada `http://` manzil nisbiy yo'lga aylantiriladi (Mixed Content yo'q) | `http.ts:174-227` [F] |
| `/cars?status=all`, `/sales?status=all` | backend `all` ni maxsus o'tkazib yuboradi — API-01 (500) veb yuboradigan qiymatlarda ro'y bermaydi | `cars-format.ts:133`; `sales-format.ts:133` [F] |

### 11.3 Auth va avtorizatsiya

- **Tokenlar:** diler — `localStorage['avtohisob.tokens.v3']` (access + 30 kunlik refresh); admin — `localStorage['avtohisob.admin.token.v1']` (12 soat, muddati klientda ham tekshiriladi). Ikkalasi **bir origin**da: dilerning sahifasidagi XSS admin tokenini ham o'qiy oladi (agar admin shu brauzerda kirgan bo'lsa) (WEB-04) [F] `http.ts:107-132`; `admin/api.ts:11-48`.
- **Chiqish:** `/auth/logout` (refresh bilan), xato bo'lsa ham lokal tozalanadi; `clear()` IndexedDB nusxasini ham o'chiradi [F] `remote.ts:61-72`; `app.tsx:90-105,310-318`.
- **Parol almashtirish:** yangi tokenlar saqlanadi (server boshqa sessiyalarni yopadi) [F] `remote.ts:74-82`. Egasi "paroli" ham 4 xonali PIN (`ChangePasswordDto`, admin `CreateDealershipDto`: `^\d{4}$`) — vebga xos emas, 5-fazaga savol [?].
- **Xodim UI cheklovlari ↔ backend:**

| UI joyi | Xodimda | Backend | Mos |
|---|---|---|---|
| Hisobot, foyda, saqlash, avvalgi mashinalar, xodimlar | marshrut `/cars` ga; menyuda yashirin (`navItems.ts` `owner: true`) | `/reports/cash`, `/overheads`, `/staff`, `/sales/legacy` — 403 | ✅ |
| Kassa hisoboti va sozlamalar so'rovi | umuman so'ralmaydi (`staffSettings`) | 403 | ✅ `app.tsx:131-137` |
| Mashina o'chirish, xarajat o'chirish | tugma yo'q | 403 | ✅ `CarDetailPage.tsx:155`; `CarCosts.tsx:89` |
| Olingan narx | faqat hali kiritilmagan bo'lsa (almashtirish = o'chirish → 403) | xodim qo'sha oladi, o'chira olmaydi | ✅ `CarCosts.tsx:41`; `CarFormPage.tsx:63` |
| To'lov void, sotuvni bekor qilish | tugma yo'q | 403 | ✅ `ContractPage.tsx:160,228` |
| To'lov qabul, sotish, ochiq havola | ruxsat | ruxsat | ✅ |
| `is_legacy` | `createSale` faqat `d.legacy` bo'lsa yuboradi; UI'da hech kim `legacy:true` bermaydi (`SellPage.tsx:116-130`) | `POST /sales` xodimga ochiq (BL-04) | UI yo'li yo'q [F]; API orqali ochiq |

- **Fail-open joylar (faqat UI):** `isOwner = role !== 'staff'` (`app.tsx:361`), noma'lum rol → `owner` (`mappers.ts:176`), internetsiz va nusxasiz ochilganda vaqtinchalik `role:'owner'` foydalanuvchi (`app.tsx:210`). Ma'lumot yo'q va backend himoya qiladi — WEB-11 (Low).

### 11.4 Forma validatsiyasi (UI ↔ backend)

| Forma | UI tekshiruvi | Backend | Farq |
|---|---|---|---|
| Mashina (`CarFormPage.tsx:75-96`) | nom ≥ 2, yil 1980…MAX_YEAR, raqam formati + ombordagi dublikat, sotuvchi telefoni 9 raqam, pasport formati, rang ≤ 30, probeg | `CreateCarDto`: rang ≤ 30, probeg 0…2 000 000, 409 `CAR_ALREADY_IN_STOCK` | mos [F] |
| Sotish (`lib/sellValidation.ts:51-72`) | ism ≥ 3 harf, telefon, pasport, mashina `stock`, narx > 0, sana ≤ bugun, nasiyada `0 ≤ down < price`, 1…120 oy, birinchi to'lov sotuvdan keyin va ≤ 3 oy | `CreateSaleDto` + `sales-create.ts` | sanada pastki chegara yo'q (BL-15, ikkala tomonda) [F] |
| To'lov (`ReceivePayment.tsx:31-32`) | 0 < summa ≤ qoldiq, sotuv sanasi ≤ sana ≤ bugun | `amount ≥1 ≤1e9`, 422 `AMOUNT_EXCEEDS_REMAINING`/`FUTURE_PAYMENT_DATE`/`PAYMENT_BEFORE_SALE` | mos; `note` uzunligi cheklanmagan (API-04) |
| Void / bekor qilish (`ContractDialogs.tsx:19,69`) | sabab ≥ 3 | 3–200 / 3–255 | yuqori chegara UI'da yo'q — server 400 matnini ko'rsatadi (Info) |
| Avvalgi mashina (`LegacyFormPage.tsx:68-97`) | jadval yig'indisi = qoldiq, kelajak oyi "To'landi" belgilanmaydi (checkbox `disabled`) | `INVALID_LEGACY_SALE_DATE`, `FUTURE_PAID_MONTH`, … | mos |
| Xodim (`StaffModals.tsx:44,100-101`) | PIN aynan 4 raqam, takror | `^\d{4}$`, telefon tizimda yagona (409) | mos |
| Admin salon (`CreateDealershipModal.tsx:26-40`) | nom/egasi ≥ 2, telefon, PIN 4 raqam, obuna | `CreateDealershipDto` | mos |

Testlar: faqat `sellValidation` va sana maydoni uchun (`__tests__/sellValidation.test.ts`, `dateField.test.ts`).

### 11.5 Xato, yuklanish va bo'sh holatlar

- Har sahifada skeleton (`loading && !lastLoaded`), bo'sh holatlar (`Empty`) va `Banner` xatolari bor [F] (`NasiyaReportPage.tsx:118`, `SellPage.tsx:141-155`, `CarFormPage.tsx:98-103`).
- `Layout`: yuklash xatosi, 429 va internetsiz rejim bannerlari [F] (`Layout.tsx:31`).
- Jim yutiladigan xatolar [F]: `getCashReport` → `null` (`remote.ts:97-103`); sotuvdagi xaridor pasport rasmi yuklanmasa — xabarsiz (`remote.ts:259-277`, WEB-09; mashina formasida esa `toast` bor, `CarFormPage.tsx:119-127`); `loadExpenses` bo'lak xatosi (`app.tsx:285-291`); `getReportText` → `null`; umumiy xarajatlar yuklanmasa faqat `toast`, foyda esa ularsiz hisoblanadi (WEB-06).
- Sessiya formani to'ldirish paytida tugasa — kirish sahifasiga o'tadi, kiritilgan ma'lumot yo'qoladi [F] `app.tsx:90-105` (Info).

### 11.6 Responsive va UX

- `styles.css` da 40 ta `@media` (1180/1100/1023/900/760/640/600/520/420 px), telefon uchun pastki menyu (`navItems.ts` `NAV`, 4 tugma), xavfsiz hudud (`env(safe-area-inset-bottom)`), `prefers-reduced-motion` [F]. Admin panel: 3 ta `@media` (`admin.css`).
- Jonli brauzerda tekshirilmadi (veb ishlamayotgan edi) — [?] 5/6-faza yoki qo'lda.
- Sozlamalarda faqat salon nomi va hisobchi telefoni tahrirlanadi; eslatma yoqish/vaqti vebda yo'q (`SettingsPage.tsx:39`), hisobchi telefonini bo'shatib bo'lmaydi (`remote.ts:387-390` bo'sh qiymatni yubormaydi) — WEB-13.

### 11.7 Xavfsizlik

| Jihat | Holat | Dalil |
|---|---|---|
| XSS (render) | `dangerouslySetInnerHTML`, `innerHTML`, `eval`, `new Function` — **0 ta**; React avtomatik escape [F] | grep `src/` |
| XSS (hujjatlar) | PDF: `renderToStaticMarkup(<ReportDoc/>)` (escape bilan) → `iframe.srcdoc`; sarlavha `escapeHtml`. Word: shu HTML Blob'ga, nomdan `<>&` olib tashlanadi [F] | `BackupPage.tsx:30`; `savePdf.ts:42-50,88`; `saveWord.ts:24-26` |
| Tashqi havolalar | `t.me/share` — `encodeURIComponent`, `target=_blank` + `rel=noreferrer`; `tel:`/`sms:` faqat raqamlar [F] | `texts.ts:137-145`; `ShareModal.tsx:26` |
| Token saqlash | `localStorage` (diler + admin, bir origin) — XSS yoki zararli kengaytma sessiyani o'g'irlaydi (WEB-04) | `http.ts:107-132`; `admin/api.ts:11-48` |
| CSP va sarlavhalar | `vercel.json` va `deploy/nginx*.conf` da **CSP, `X-Frame-Options`/`frame-ancestors`, `X-Content-Type-Options`, `Strict-Transport-Security`, `Referrer-Policy` (asosiy ilova) yo'q**; `index.html` da meta CSP ham yo'q. Faqat `/q/` uchun `noindex` + `no-referrer` [F] | `vercel.json:24-72`; `nginx.conf:34-61` |
| Offline nusxa | IndexedDB'da barcha sotuvlar (xaridor pasport raqami, JShShIR, telefon), sotuvchi pasporti — shifrlanmagan; chiqishda/401 da o'chadi, lekin brauzer yopilsa qoladi (WEB-12) | `lib/offline.ts`; `app.tsx:225-229` |
| Pasport rasmlari | `useProtectedImage` — token bilan `fetch` → blob URL (rasm URL'i tokensiz ochiq emas) [F] | `PassportPhoto.tsx:39-75`; `lib/carPhotos.ts` |
| Admin panel | kodi alohida chunk, lekin har kim yuklab oladi (statik); himoya backendda (`ADMIN_ALLOWED_IPS` → 404, alohida JWT) [F] | `main.tsx:13-14`; 9.3 |
| Mijoz sahifasi | `noindex`, `no-referrer` (meta + sarlavha), token faqat yo'lda, diler tokeni yuborilmaydi (`fetch` sarlavhasiz) [F] | `q.html:7-8`; `public/api.ts:51` |
| Klientdagi sir | `dist/` da `localhost:` manzili, `BACKEND_DOMAIN` o'rinbosari, mock tokenlar yo'q [F] | grep `dist/assets` |

### 11.8 Performance

- **Bundle [F]** (`dist/`, 2026-12-03 02:48): `main-*.js` 395 KB (gzip ≈ 120 KB) + umumiy `types-*.js` 146 KB (gzip ≈ 47 KB) + CSS 70 KB; admin chunk 28 KB, mijoz sahifasi 5 KB (+ umumiy chunk). Asosiy ilova sahifalari lazy emas (`App.tsx:7-24`) — hozircha maqbul (WEB-15, Info).
- **Mock prod'ga tushmaydi [F]:** `IS_MOCK` build vaqtida doimiy, Rollup `mock.ts`, `mockSeed.ts`, `admin/mock.ts`, `mockPublic.ts` ni tashlab yuboradi — `dist/` da ularning satrlari yo'q.
- **Yuklash hajmi [F]:** har `reload` = 3 ta `getAll` (`/cars`, `/sales`, `/payments` 2000–2100) + egasida `/reports/cash` (ishlatilmaydi) + `/settings` (+ birinchi marta `/auth/me`). Har amal, oyna fokusi (30 s), `online`, kun almashishi `reload` chaqiradi; bildirishnomalar har 60 s. `BackupPage` barcha mashinalar xarajatini yuklaydi (`BackupPage.tsx:13-16`, 200 tadan bo'lak); mashina sahifasi har ochilganda `/cars/:id/photos`. ARX-02 ning veb tomoni.
- **Hisob [F]:** `summaries` har `cars/sales/payments/expenses/day` o'zgarishida barcha sotuvlar uchun qayta hisoblanadi (`app.tsx:320-355`); `NasiyaReportPage`/`IncomePage` da ichma-ich filtrlar (`months.map → rows.filter`) — O(oylar × to'lovlar), minglab yozuvgacha sezilmaydi [T].

### 11.9 Admin panel (`src/admin/`)

| UI amali | Endpoint | Moslik |
|---|---|---|
| Kirish | `POST /admin/auth/login` → `access_token`, `expires_in` | ✅ (404 → "Admin panel serverda yoqilmagan", 401 → "Login yoki parol noto'g'ri") `admin/api.ts:115-126` |
| Statistika | `GET /admin/stats` | ✅ maydonlar `dealerships_total, active, blocked, expired, storage_bytes_total, disk_free_bytes` |
| Ro'yxat | `GET /admin/dealerships?page&limit=20&search&status` | ✅ DTO: `search`, `status ∈ active/blocked/expired`, `limit ≤ 100` |
| Salon yaratish | `POST /admin/dealerships` (nom, egasi, telefon `toApiPhone`, PIN, oylar, narx) | ✅; 409 → aniq matn; yaratilgach login/PIN kartasi (`CredentialsCard`) va Telegram ulashish |
| Tahrir/blok/`paid_until` | `PATCH /admin/dealerships/:id` | ✅ `status ∈ active/blocked` |
| Obuna uzaytirish | `POST …/subscription` | ✅ |
| Egasi parolini tiklash | `POST …/reset-password` | ✅ |

Admin tokeni 401 da o'chadi va kirishga qaytadi; refresh yo'q (ataylab) [F]. Admin test: `adminSubscription.test.ts`. Salon o'chirish UI'da yo'q (backendda ham yo'q) [F].

### 11.10 Mijoz sahifasi `/q/<token>`

- Marshrut: dev/preview — Vite middleware `/q/<token>` → `q.html` (`vite.config.ts:6-15`); prod — `vercel.json` rewrite va nginx `location /q/` [F]. `index.html` orqali ochilsa ham `main.tsx:16-31` zaxira yo'li bor.
- `public/api.ts` diler `http.ts`/repository'ni yuklamaydi; 404 → "topilmadi", 429 → "band", boshqasi → "tarmoq" [F].
- Javob maydonlari backend `formatPublicSale` bilan **to'liq mos** [F]: `dealership_name, buyer_name, car{model,year}, sale_date, price, down_payment, schedule[number,due_date,amount,paid,left,status], paid_total, remaining, next_due{date,amount}, overdue{days,amount}, updated_at`; holatlar `paid|partial|overdue|upcoming` (`public-sale.format.ts:43-68`; `sale-summary.types.ts:16`). Jonli: soxta 43 belgili token → 404 [F].
- `publicTokenFromPath` ichidagi `decodeURIComponent` noto'g'ri `%` ketma-ketligida istisno tashlaydi → render'dan oldin oq sahifa (WEB-16, Info) `public/types.ts:21`; `main.tsx:17`.
- Ochiq havola kartasi faqat nasiya sotuvida (`ContractPage.tsx:206`); bekor qilish tasdiq bilan (`PublicLinkCard.tsx:37-46`) [F].

### 11.11 PWA: `public/sw.js`, `lib/offline.ts`

- `sw.js` faqat prod'da ro'yxatga olinadi (`main.tsx:54-57`); `/api/`, `/uploads/`, `/health` keshlanmaydi; navigatsiya — avval tarmoq, bo'lmasa `/` keshidan; `/assets/` — avval kesh; eski hash'li JS/CSS `pruneAssets` bilan tozalanadi [F].
- **Muammo [F kod / T ta'sir]:** har qanday navigatsiya javobi `'/'` kaliti ostida saqlanadi (`sw.js:180-196`). SW butun `/` scope'ni boshqaradi, shuning uchun shu brauzerda `/q/<token>` ochilsa `q.html` asosiy qobiq o'rniga yoziladi va `pruneAssets(q.html)` asosiy ilova JS/CSS ini keshdan o'chiradi → keyingi internetsiz ochilishda diler ilovasi o'rniga mijoz sahifasi qobig'i chiqadi (WEB-07).
- `nginx.conf` da `/sw.js` uchun `Cache-Control: no-cache` yo'q (Vercel'da bor) — brauzer SW yangilanishini 24 soatgacha kechiktirishi mumkin [T] (Info).
- `offline.ts`: bitta `last` kaliti, faqat o'qish rejimi; `offlineAt` bo'lsa yozish tugmalari bloklanadimi — [?] (UI jonli tekshirilmadi).

### 11.12 PDF va Word eksport

- `savePdf`: yashirin `iframe` + `srcdoc` + `window.print()` (kutubxonasiz; foydalanuvchi "PDF sifatida saqlash"ni tanlaydi), `afterprint`/120 s da tozalash [F] `savePdf.ts:56-90`. `saveWord`: HTML'ni `application/msword` Blob sifatida `.doc` — haqiqiy DOCX emas, Word ochganda ogohlantirishi mumkin [T]. Ishlatilishi: `BackupPage` (asosiy — PDF, ikkinchi — Word). Test: `reportPdf.test.ts` [F].

### 11.13 2-faza savollariga javoblar

| Savol | Javob |
|---|---|
| Kassa server qiymatini yoki o'z hisobini ko'rsatadimi (BL-02/03) | **Faqat o'z hisobi [F].** `NasiyaReportPage` `computeCash(plan, …, null, t)` — `report` ataylab `null` (`NasiyaReportPage.tsx:50-52`), `IncomePage` `computeCash` dan ham foydalanmaydi. `cashReport` store'ga yuklanadi (`app.tsx:135,159`), lekin faqat offline nusxaga yoziladi — hech bir sahifa o'qimaydi (grep). Natija: joriy oy kartasi "qoldi" kechikkan elementlarni ham qo'shadi va "Kechikkan to'lovlar" plitkasida ham ko'rinadi (BL-02 vebda tasdiqlandi); nasiya ro'yxati `!isCashLike` — ACTIVE + CLOSED + legacy (BL-03) (WEB-01) |
| `promiseDate/promiseNote` | `mapSale` o'qiydi (`mappers.ts:133-134`), backend bermaydi (jonli: 8 sotuvdan 0 tasida kalit), UI'da ishlatilmaydi — o'lik maydon (WEB-14) |
| Avvalgi sotuv yo'li, `API_V2`, `is_legacy` (BL-04) | Veb avvalgi sotuvni faqat `LegacyFormPage → createLegacySale → POST /sales/legacy` bilan yuboradi (`remote.ts:283-321`; marshrut `owner()` bilan). `remote.ts:243` (`is_legacy` `POST /sales` da) — faqat `SaleDraft.legacy` bo'lsa; UI'da uni o'rnatuvchi chaqiruv yo'q (faqat `mock.ts:439`). `API_V2` default `true`. **Xodim UI'da `is_legacy` ga yo'l yo'q [F]**; BL-04 faqat API'ni to'g'ridan-to'g'ri chaqirganda |
| `summary` nega ishlatilmaydi | Tarixiy: veb backend `summary` qo'shilishidan oldin yozilgan va `lib/installment.ts` bilan o'zi hisoblaydi; `mapSale` maydonni e'tiborsiz qoldiradi [F]. Jonli: `summary` kalitlari `total, paid, remaining, overdue_amount, overdue_days, paid_months, is_closed, is_overdue, progress, next, schedule` — veb `SaleSummary` ni almashtirish uchun yetarli [F] |
| Tannarx 2-so'rov xatosi (BL-06) | Veb: `setPurchasePrice` = ketma-ket `DELETE` (har bir eski yozuv) + `POST` (`CarCosts.tsx:14-17`), `CarFormPage.tsx:130-134` dan ham chaqiriladi. Xato `toast` bilan ko'rsatiladi (jim emas), lekin holat qisman qoladi; xarajatlar yuklanmagan holatda eski yozuv o'chirilmay ikkinchisi qo'shiladi (WEB-03) |
| Admin UI ↔ `/admin/*` | To'liq mos (11.9) [F] |
| `/q/<token>` maydonlari | To'liq mos (11.10) [F] |

---

## 6. Feature Inventory — veb qismi

Holat: ✅ to'liq va tekshirilgan (UI → API → backend kodda kuzatildi, kontrakt mos; jonli UI ishga tushirilmagan) · 🟡 qisman tekshirilgan · 🟠 qisman amalga oshirilgan · 🔵 faqat backend · ⚪ mock/hardcode · ❌ yo'q · 🔴 buzilgan yoki buzilishi mumkin.

| # | Funksiya | Sahifa / komponent | Endpointlar | Holat |
|---|---|---|---|---|
| 1 | Kirish (egasi parol / xodim PIN, bir maydon) | `LoginPage`, `remote.login` | `POST /auth/login` | ✅ (blok sababi, 429 sanoq) |
| 2 | Sessiyani tiklash, refresh, chiqish | `app.tsx:191-219`, `http.ts:330-367` | `/auth/me`, `/auth/refresh`, `/auth/logout` | ✅ |
| 3 | Parol/PIN almashtirish | `SettingsPage` | `PUT /auth/change-password` | ✅ |
| 4 | Xodim UI cheklovlari | `App.tsx owner()`, `navItems`, tugmalar | — (backend 403) | ✅ (UI fail-open — WEB-11) |
| 5 | Mashinalar ro'yxati, qidiruv | `CarsPage`, `CarCard` | `GET /cars?status=all` (getAll) | ✅ (klient filtri; ARX-02) |
| 6 | Mashina qo'shish/tahrir (+ rang, probeg, sotuvchi) | `CarFormPage` | `POST/PUT /cars` | ✅ |
| 7 | "Mashina olingan narxi" | `CarFormPage`, `CarCosts` | `GET /cars/:id/expenses`, `DELETE /expenses/:id`, `POST /cars/:id/expenses` | 🔴 (atomik emas, chekka holatda 2× — WEB-03, BL-06) |
| 8 | Mashina xarajatlari | `CarCosts` | `/cars/:id/expenses`, `/expenses?car_ids=` | ✅ |
| 9 | Tannarx va mashina foydasi | `CarCosts`, `lib/costs.ts` | `/cars` (`cost_total`), xarajatlar | ✅ (klientda qayta hisob) |
| 10 | Sotuvchi pasporti (raqam, rasm) | `SellerPassportFields`, `PassportPhoto` | `PUT /cars/:id`, `/cars/:id/passport-photo*` | ✅ |
| 11 | Mashina o'chirish | `CarDetailPage` (egasi) | `DELETE /cars/:id` | ✅ |
| 12 | Mashina galereyasi | `CarPhotos canEdit={false}` | `GET /cars/:id/photos` | 🔵/⚪ — ko'rish bor, qo'shish UI yo'q (foydalanuvchi qarori); eski IndexedDB rasmlarini fonda serverga ko'chirish kodi bor (WEB-14) |
| 13 | Naqd sotuv | `SellPage` | `POST /sales` | ✅ |
| 14 | Nasiya sotuv (jadval ko'rinishi, shartnoma) | `SellPage`, `ContractDoc`, `lib/installment.ts` | `POST /sales` (preview klientda) | ✅ (`/sales/preview` ishlatilmaydi) |
| 15 | Qo'lda jadval (yangi sotuvda) | — | `POST /sales schedule` | ❌ vebda (faqat avvalgi sotuvda) |
| 16 | Xaridor pasporti (raqam, rasm) | `SellPage`, `PassportCard`, `PassportEditModal` | `PUT /sales/:id/passport`, `/sales/:id/passport-photo*` | 🟡 (sotishda rasm xatosi jim — WEB-09) |
| 17 | Avvalgi mashina qo'shish (egasi) | `LegacyFormPage`, `LegacyPage` | `POST /sales/legacy` | ✅ |
| 18 | Mijozlar, qarzdorlar | `ClientsPage` | — (klient hisobi; `/clients`, `/debtors` ishlatilmaydi) | ✅ (ARX-01) |
| 19 | Shartnoma sahifasi (jadval, tarix) | `ContractPage` | — (store) | 🟠 (void to'lovlar ko'rinmaydi — WEB-02) |
| 20 | To'lov qabul (taqsimot, kvitansiya, SMS/hisobchi matni) | `ReceivePayment` | `POST /sales/:id/payments` + `Idempotency-Key` | ✅ (preview klientda; `/payments/preview` ishlatilmaydi) |
| 21 | To'lovni bekor qilish (egasi) | `VoidDialog` | `POST /payments/:id/void` | 🟠 (bajariladi, lekin tarixda yo'qoladi — WEB-02) |
| 22 | Sotuvni bekor qilish (egasi) | `CancelSaleDialog` | `POST /sales/:id/cancel` | 🟠 (bajariladi; bekor qilingan sotuv vebda hech qayerda ko'rinmaydi — WEB-02) |
| 23 | Ochiq havola yaratish/bekor qilish/ulashish | `PublicLinkCard` | `POST/DELETE /sales/:id/public-link` | ✅ |
| 24 | Mijozga ochiq sahifa | `q.html`, `PublicDebtPage` | `GET /public/sales/:token` | ✅ (jonli 404) |
| 25 | Nasiya hisoboti (kassa, oylar karuseli, diagramma) | `NasiyaReportPage`, `lib/kassa.ts` | — (`/reports/cash` so'raladi, ishlatilmaydi) | 🟡 (BL-02/03 farqi — WEB-01) |
| 26 | Naqd hisobot | `IncomePage` | — | ✅ (klient hisobi) |
| 27 | Umumiy hisobot | `ReportAllPage` | — | 🟡 (kod qisman o'qildi) |
| 28 | Foyda va xarajat (oy/yil/hammasi, diagramma) | `ProfitPage`, `lib/costs.ts` | `/overheads` + store | 🟡 (backendda yo'q — BL-01; xarajatlar yuklanmasa ortiq foyda — WEB-06) |
| 29 | Umumiy xarajat qo'shish/o'chirish | `OverheadModal`, `store/overheads.ts` | `GET/POST/DELETE /overheads` | ✅ |
| 30 | Ma'lumotlarni saqlash (PDF/Word hisobot) | `BackupPage`, `ReportDoc`, `savePdf`, `saveWord` | store + barcha xarajatlar | 🟡 (Word — HTML `.doc`) |
| 31 | Bildirishnomalar (ro'yxat, o'qildi, desktop) | `NotificationsPage`, `store/notifications.tsx` | `/notifications…` | ✅ |
| 32 | Sozlamalar (salon nomi, hisobchi telefoni) | `SettingsPage` | `GET/PUT /settings` | 🟠 (eslatma sozlamasi yo'q, telefonni bo'shatib bo'lmaydi — WEB-13) |
| 33 | Xodimlar (qo'shish, tahrir, PIN, blok, o'chirish) | `StaffPage`, `StaffModals` | `/staff…` | ✅ |
| 34 | Admin: kirish, statistika, salonlar, yaratish, blok, obuna, parol | `src/admin/*` | `/admin/*` | ✅ |
| 35 | Internetsiz ko'rish | `lib/offline.ts`, `sw.js` | — | 🔴 (`/q/` ochilsa qobiq almashadi — WEB-07) |
| 36 | 429/blok/obuna xabarlari | `http.ts`, `Layout`, `LoginPage` | — | ✅ (`http429.test.ts`) |
| 37 | Sotuv hisobot matni | `remote.getReportText` | `GET /sales/:id/report-text` | 🔵 (vebda chaqiruvchi yo'q) |
| 38 | Mock rejim (`npm run dev:mock`) | `mock.ts`, `mockSeed.ts`, `admin/mock.ts`, `mockPublic.ts` | — | ⚪ (faqat dev; prod bundle'da yo'q) |
| 39 | Eski backend moslik rejimi (`VITE_API_V2=0`, `VITE_API_PASSPORT=0`) | `lib/legacy.ts`, `lib/passport.ts` | — | ⚪ (o'lik kod — WEB-14) |

---

## Muhim oqimlar (UI → API → backend)

| Oqim | UI | API mijozi | Endpoint → backend | Natija va ko'rinish |
|---|---|---|---|---|
| Login / refresh | `LoginPage` → `app.login` (`app.tsx:257-266`) | `remote.login` → `http.public` (tokensiz), `tokenStore.set` | `POST /auth/login` → `auth.service.ts:167-293`; 401 da `POST /auth/refresh` (`http.ts:330-350`) → `auth.service.ts:295-355` | `reload()`; blok/obuna 403 → tokenlar o'chadi, sabab kirish sahifasida |
| Mashina qo'shish + olingan narx | `CarFormPage.submit` (`:105-145`) | `saveCar` (`remote.ts:105-132`) → pasport rasmlari → `setPurchasePrice` (`CarCosts.tsx:14-17`) | `POST /cars` (tx) → `POST /cars/:id/passport-photo*` → `DELETE /expenses/:id`… + `POST /cars/:id/expenses` | 3–5 alohida so'rov, umumiy tranzaksiya yo'q; xato bo'lsa `toast` (WEB-03) |
| Sotish | `SellPage.next → confirmSale` (`:99-139`) | `createSale` (`remote.ts:217-281`) | `POST /sales` → `sales-create.ts:107-293` (tx: car SOLD, sale, schedule, down/cash payment) → ixtiyoriy pasport rasmlari | `reload()` → `/sold/:id`; 409 da `reload` |
| To'lov | `ReceivePayment.submit` (`:36-49`) | `addPayment` + `Idempotency-Key` (`remote.ts:346-362`) | `POST /sales/:id/payments` → `payments-create.ts:34-254` (`FOR UPDATE`, FIFO, CLOSED) | kvitansiya raqami, qoldiq klientdagi `summary.remaining − amount` dan |
| Void | `ContractPage` (egasi, faqat `installment`) → `VoidDialog` | `voidPayment` | `POST /payments/:id/void` → `payments.service.ts:117-209` | `reload()` → `/payments` void'larni bermaydi → to'lov tarixdan yo'qoladi (WEB-02) |
| Sotuvni bekor qilish | `ContractPage` (egasi) → `CancelSaleDialog` | `cancelSale` | `POST /sales/:id/cancel` → `sales.service.ts:234-305` | `reload()`; `remote.ts:92` cancelled'ni filtrlaydi → sotuv butunlay yo'qoladi, mashina omborda |
| Avvalgi sotuv | `LegacyFormPage.submit` (`:102-140`, egasi) | `createLegacySale` (`remote.ts:283-321`) | `POST /sales/legacy` (OwnerOnly) → `sales-legacy.ts:38-325` | bitta tx; `/legacy` ga qaytadi |
| Xodimlar | `StaffPage`/`StaffModals` | `getStaff/createStaff/updateStaff/resetStaffPin/deleteStaff` | `/staff…` (OwnerOnly) → `staff.service.ts` | o'chirish/blok tasdiq bilan; ro'yxat lokal yangilanadi |
| Kassa / foyda | `NasiyaReportPage`, `IncomePage`, `ProfitPage` | store (`loadAll`), `getOverheads` | `/cars`, `/sales`, `/payments`, `/overheads`; `/reports/cash` so'raladi, lekin ishlatilmaydi | hammasi klientda (BL-01/02/03, WEB-01) |
| Admin salon yaratish | `CreateDealershipModal` → `AdminProvider` | `admin/api.ts:144-159` (`httpRequest`, admin tokeni) | `POST /admin/dealerships` → `admin.service.ts` (tx + audit) | login/PIN kartasi, ro'yxat yangilanadi |
| Ochiq havola | `PublicLinkCard` → yaratish/ulashish; mijoz → `/q/<token>` | `createPublicLink`; `public/api.ts:loadPublicSale` | `POST /sales/:id/public-link`; `GET /public/sales/:token` (20/daq) | oq ro'yxat javob, 404/429 holatlari |

---

## 3-faza topilmalari

| ID | Severity | Tavsif | Fayl:qator | Dalil | Ta'sir | Tavsiya | Prioritet |
|---|---|---|---|---|---|---|---|
| WEB-01 | Medium | Kassa/Nasiya hisoboti to'liq klientda: `computeCash(…, null, …)` — server hisoboti ataylab berilmaydi; `/reports/cash` har `reload` da (egasida) so'raladi, lekin hech qayerda ishlatilmaydi. Joriy oy "qoldi" kechikkan elementlarni ham oladi (BL-02), ro'yxat ACTIVE + CLOSED + legacy (BL-03) | `NasiyaReportPage.tsx:50-52`; `store/app.tsx:135,159`; `lib/kassa.ts:132-137,159-171`; `remote.ts:97-103` | [F] kod + grep (`cashReport` faqat `offline.ts`/`app.tsx`) | Veb, telefon va backend turli kassa raqami; ortiqcha so'rov va backend yuki | Bitta ta'rifni tanlash; vebda `/reports/cash` (yoki kengaytirilgan endpoint) qiymatlarini ko'rsatish, klient hisobini o'chirish; hozircha so'rovni olib tashlash | P2 |
| WEB-02 | Medium | Bekor qilingan to'lovlar va bekor qilingan sotuvlar vebda umuman ko'rinmaydi: `loadAll` `GET /payments` (backend `isVoided:false` filtri) va `filter(status !== 'cancelled')` dan foydalanadi. `ContractPage` dagi "Bekor qilingan" tarmog'i o'lik; Void dialogi "Kassa tarixida 'bekor qilingan' bo'lib qoladi" deydi | `remote.ts:84-95`; `payments-format.ts:54`; `ContractPage.tsx:146-158`; `ContractDialogs.tsx:48` | [F] kod; jonli: bazada void to'lov 0 ta — UI'da kuzatib bo'lmadi | Egasi vebda kim, qachon, nima uchun to'lovni/sotuvni bekor qilganini ko'ra olmaydi; dialog matni chalg'itadi; javobgarlik pasayadi | Shartnoma sahifasida `GET /sales/:id/payments` (void bilan) ishlatish; bekor qilingan sotuvlar uchun alohida filtr/ro'yxat; yoki dialog matnini to'g'rilash | P2 |
| WEB-03 | Medium | Tannarx (`Mashina olingan narxi`) saqlash atomik emas: ketma-ket `DELETE` + `POST`. Tahrirda xarajatlar yuklanmagan va `getExpenses` ham xato bersa `current=[]` → eski yozuv o'chirilmay yangisi qo'shiladi → tannarx 2× (`bought` yig'indisi) | `components/CarCosts.tsx:14-17`; `pages/CarFormPage.tsx:130-134`; `lib/costs.ts:43-46` | [F] kod (BL-06 ning veb tomoni) | Oraliq uzilishda foyda `null` yoki noto'g'ri; xato `toast` bilan ko'rinadi, lekin holat qisman qoladi | Backendda bitta `PUT /cars/:id/purchase-price` (tx) — BL-06; vaqtincha: `current` yuklanmagan bo'lsa saqlashni to'xtatish | P2 |
| WEB-04 | Medium | Tokenlar (`access`, 30 kunlik `refresh`, admin) bir origin `localStorage` da; hosting konfiguratsiyasida CSP, `frame-ancestors`/`X-Frame-Options`, `X-Content-Type-Options`, HSTS yo'q | `api/http.ts:107-132`; `admin/api.ts:11-48`; `vercel.json:24-72`; `deploy/nginx.conf:34-61` | [F] konfiguratsiya; XSS manbai topilmadi (`dangerouslySetInnerHTML` 0) | Har qanday XSS, zararli kengaytma yoki keyin qo'shiladigan tashqi skript diler va admin sessiyasini o'g'irlaydi; clickjacking himoyasi yo'q | Qat'iy CSP (`default-src 'self'; connect-src 'self'; frame-ancestors 'none'`), `nosniff`, HSTS; admin panelni alohida subdomen/originga; refresh tokenni `HttpOnly` cookie'ga o'tkazishni ko'rib chiqish | P2 (deploydan oldin) |
| WEB-05 | Medium | Vebning moliyaviy yadrosi uchun unit test yo'q: `summarizeSale`, `calculatePlan`, `previewPaymentDistribution`, `computeCash`, `costs.ts`, `mappers.ts` — 11 test fayl (606 qator), `kassa.test.ts` faqat `reportWindow`/`receivedByMonth` | `src/__tests__/*`; `lib/installment.ts`; `lib/kassa.ts`; `lib/costs.ts` | [F] grep | ARX-01: backend formulasi o'zgarsa vebdagi farq hech qanday test bilan ushlanmaydi | Backend `sale-summary` testlari bilan umumiy JSON test vektorlari; yoki `summary`ga o'tish (BL-01) | P2 |
| WEB-06 | Low | `/overheads` yuklanmasa faqat `toast`; `ProfitPage` va `BackupPage` sof foydani umumiy xarajatlarsiz hisoblaydi (ogohlantirish bannerisiz) | `store/overheads.ts:17-27`; `pages/ProfitPage.tsx:31,46-54` | [F] | Sof foyda ortiq ko'rinadi | Yuklash xatosida foyda raqami o'rniga xato holati yoki "umumiy xarajatlarsiz" banneri | P3 |
| WEB-07 | Low | Service worker har qanday navigatsiya javobini `'/'` kalitiga yozadi; shu brauzerda `/q/<token>` ochilsa asosiy qobiq `q.html` bilan almashadi va `pruneAssets` asosiy JS/CSS ni o'chiradi | `public/sw.js:180-196,149-158` | [F] kod; [T] ta'sir (jonli tekshirilmadi) | Egasi mijoz havolasini o'z brauzerida tekshirsa, keyingi internetsiz ochilishda ilova ishlamaydi | Faqat `index.html` qaytaradigan navigatsiyalarni keshlash (`/q/` va `/admin` ni chiqarib tashlash) yoki `q.html` ni alohida kalitda | P3 |
| WEB-08 | Low | `getAll` offset sahifalash: yuklash paytida yangi yozuv qo'shilsa elementlar sahifalar orasida siljiydi (dublikat/tushib qolish), `id` bo'yicha dublikat olib tashlanmaydi; to'lov dublikati qarzni kam ko'rsatadi | `api/http.ts:373-388`; `store/app.tsx:325` | [T] (faqat > 500 yozuvda) | Kamdan-kam noto'g'ri qoldiq/kechikish | `id` bo'yicha dedupe; keyinroq kursor/`updated_since` (ARX-02) | P3 |
| WEB-09 | Low | Sotuvda xaridor pasport rasmi yuklanmasa xato jim yutiladi (mashina formasida esa `toast` bor) | `api/remote.ts:259-277` | [F] | Foydalanuvchi rasm saqlangan deb o'ylaydi | Natijada muvaffaqiyatsiz yuklashlarni qaytarib `toast` ko'rsatish | P3 |
| WEB-10 | Low | `createSale` `Idempotency-Key` siz: server tx tugagach javob yo'qolsa (30 s timeout) UI xato ko'rsatadi, qayta bosish 409 beradi | `pages/SellPage.tsx:112-138`; `remote.ts:255` | [F] kod; ma'lumot xavfsiz (`CAR_ALREADY_SOLD`) | Chalkash xabar, sotuv aslida yaratilgan | 409 `CAR_ALREADY_SOLD` da shu mashinaning sotuvini topib ochish yoki kalit qo'shish | P3 |
| WEB-11 | Low | UI rol tekshiruvi fail-open: noma'lum rol → `owner`; internetsiz va nusxasiz ochilganda vaqtinchalik `owner` foydalanuvchi | `api/mappers.ts:176`; `store/app.tsx:210,361` | [F] | Xodim egasi menyusini ko'rishi mumkin (ma'lumot va server ruxsati yo'q) | Default `staff`; noma'lum holatda yopiq menyu | P3 |
| WEB-12 | Low | Internetsiz nusxa (IndexedDB) shifrlanmagan va to'liq PII saqlaydi (xaridor pasporti, JShShIR, telefon, sotuvchi pasporti); chiqmasdan brauzer yopilsa qoladi | `lib/offline.ts:26-50`; `store/app.tsx:225-229` | [F] | Umumiy kompyuterda keyingi foydalanuvchi DevTools orqali o'qiy oladi | Pasport/JShShIR maydonlarini nusxadan chiqarish; "bu qurilmani eslab qolish" tanlovi | P3 |
| WEB-13 | Low | Sozlamalar qisman: eslatma yoqish/vaqti vebda tahrirlanmaydi; hisobchi telefonini bo'shatib bo'lmaydi (bo'sh qiymat yuborilmaydi) | `pages/SettingsPage.tsx:39`; `api/remote.ts:387-390` | [F] | Funksiya faqat mobilda; telefonni o'chirish imkonsiz | `reminder_*` maydonlarini qo'shish; bo'sh telefonni `null` sifatida yuborish (backend qabul qilsa) | P3 |
| WEB-14 | Info | O'lik/moslik kodi: `VITE_API_V2=0`/`VITE_API_PASSPORT=0` izoh-kodlash yo'llari, `saveSellerLocal`, `promiseDate/promiseNote`, `cashReport`, `getReportText`, `CarPhotos` `add/remove` (`canEdit={false}`); eski IndexedDB mashina rasmlarini fonda serverga yuklash (`addCarPhoto`) | `lib/legacy.ts:9-107`; `lib/passport.ts:7`; `mappers.ts:133-134`; `lib/carPhotos.ts:152-160` | [F] | Texnik qarz; "rasm qo'shish yo'q" qaroriga qaramay fon yuklash yo'li mavjud | Tozalash (eski backend endi yo'q) | P3 |
| WEB-15 | Info | Asosiy ilova sahifalari lazy emas: dastlabki JS ≈ 541 KB (gzip ≈ 167 KB) | `App.tsx:7-24`; `dist/assets/main-*.js`, `types-*.js` | [F] | Sekin mobil tarmoqda birinchi ochilish | Hisobot/foyda/saqlash/legacy sahifalarini `lazy` | P3 |
| WEB-16 | Info | `publicTokenFromPath` noto'g'ri `%` kodda `URIError` → render'dan oldin oq sahifa | `public/types.ts:21`; `main.tsx:17` | [F] kod | Buzilgan havolada tushunarsiz oq ekran | `try/catch` → "topilmadi" | P3 |

### Ijobiy tomonlar (kuchli joylar)
- Runtime'da atigi 4 paket; mock kodi prod bundle'ga tushmaydi; admin va mijoz sahifasi alohida chunk/kirish nuqtasi [F].
- HTTP qatlami puxta: timeout, 429 bilan avtomatik qayta urinish, umumiy refresh, blok/obuna sababini ko'rsatish, to'lovda idempotentlik, `TOO_MANY_RECORDS` da jim kesmaslik [F].
- XSS uchun xavfli API umuman ishlatilmaydi; PDF/Word HTML'i `renderToStaticMarkup` orqali escape bilan; pasport rasmlari tokenli `fetch` → blob [F].
- Xodim UI cheklovlari backend ruxsat matritsasi bilan to'liq mos; xodim uchun yopiq endpointlar umuman so'ralmaydi [F].
- Mijoz sahifasi diler kodini yuklamaydi, `noindex` + `no-referrer`, maydonlar backend oq ro'yxati bilan mos [F].
- "Bugun" va server sanalari `Asia/Tashkent` da (`lib/dates.ts:8-31`) — BL-08 vebda yo'q [F].

### Keyingi fazalarga savollar
- **4 (Flutter):** mobil ham bekor qilingan to'lov/sotuvni yashiradimi (WEB-02 bilan solishtirish); mobil kassa "shu oy qolgan" kechikkanni qo'shadimi (BL-02) va CLOSED'ni oladimi (BL-03); mobil `summary`/`/reports/cash` dan foydalanadimi; mobil tannarx saqlash ketma-ketligi va xarajatlar yuklanmaganda dublikat (WEB-03 analogi); mobil offline kesh PII shifrlanganmi (WEB-12).
- **5 (xavfsizlik/perf/test/DevOps):** vebni yurgizish (`npx tsc --noEmit`, `npx vitest run`, `npm run build`) va bundle o'lchamini qayta o'lchash; prod hosting sarlavhalari (WEB-04) va nginx `/sw.js` keshi; egasi paroli ham 4 xonali PIN — lockout yetarlimi; admin panelni alohida originga ko'chirish; UI'ni brauzerda (`:5190`) responsive va internetsiz rejimda jonli sinash (WEB-07); lokal mashinada disk 98,4% band (`/health` 503/ok almashinuvi kuzatildi).

---

## Ko'rib chiqilgan fayllar (3-faza)

Chuqur: `src/main.tsx`, `App.tsx`, `api/{index,http,remote,mappers}.ts`, `store/{app.tsx,overheads.ts}`, `lib/{kassa,costs,dates,legacy,sellValidation,savePdf,saveWord,offline,carPhotos(qisman)}.ts`, `pages/{CarFormPage,SellPage,NasiyaReportPage(1–200),IncomePage(1–80),ProfitPage(1–110),LegacyFormPage(60–140),CarsPage(qisman),SettingsPage(grep),StaffPage(grep),BackupPage(1–40),ContractPage(qisman)}.tsx`, `components/{ReceivePayment(1–110),ContractDialogs,CarCosts(1–120),PublicLinkCard(grep),navItems,MonthCarousel(planSlide)}.tsx`, `admin/{api.ts,AdminApp.tsx,components/CreateDealershipModal(grep)}`, `public/{api,types,main}.ts(x)`, `public/sw.js`, `index.html`, `q.html`, `vite.config.ts`, `vercel.json`, `deploy/nginx*.conf` (grep), `package.json`, `dist/` (grep, o'lchamlar), `src/__tests__/*` (ro'yxat, `kassa.test.ts`). Solishtirish uchun backend: `cars-format.ts:133`, `sales-format.ts:84,100,133`, `payments-format.ts:54,105`, `public-sale.format.ts`, `sale-summary.types.ts:16`, `admin/dto/admin.dto.ts`, `admin-auth.service.ts:88-94`.

O'qilmagan yoki yuzaki: `lib/installment.ts` (2-fazada formula solishtirilgan), `ClientsPage`, `ReportAllPage`, `NotificationsPage`, `SoldPage`, `CarDetailPage` (grep), `components/{ui,formFields,Skeleton,ReportDoc,ReportEntryCard,SellSections,PassportCard,PassportPhoto}.tsx`, `lib/{plate,format,texts,notify,notifyGroups,buildReport,reportPeriod,usePassportPhotos}.ts`, `admin/{store,lib,mock,pages,components}` (grep), `api/mock*.ts`, `styles.css` (faqat `@media`).
