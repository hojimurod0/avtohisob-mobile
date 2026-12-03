# 4-bosqich — Veb frontend (PART 3)

Sana: 2026-12-02. Rejim: faqat o'qish. Ko'rilgan: `frontend/` **ishchi daraxti** (oxirgi commit `421462e` ustiga ~30 ta commit qilinmagan o'zgarish bilan — audit shu holat bo'yicha). Kerak joyda backend kodi solishtirildi. Jonli server/brauzer ishga tushirilmagan.

## Bajarilgan buyruqlar (haqiqiy natija)
| Buyruq | Natija |
|---|---|
| `npx tsc --noEmit` (`frontend/`) | **0 xato** (≈29 s) |
| `npx vite build --outDir <scratchpad>/webdist` (loyiha `dist/` ga tegilmadi) | Muvaffaqiyatli, 1 671 modul. JS: `main` 381 KB (gzip 116 KB), umumiy `types` chunk 146 KB (gzip 47 KB), `AdminApp` 26 KB (8,6 KB), `PublicDebtPage` 5 KB (2 KB); CSS `main` 70 KB (13,5 KB) |
| `grep 'avtohisob.mock'` build natijasida | Topilmadi — mock qatlami prod bundle'ga **kirmaydi** (1-bosqich §12.7 yopildi) |
| `grep dangerouslySetInnerHTML\|innerHTML\|document.write\|eval\|new Function` (`src/`) | 0 ta |
| Vitest | **Ishga tushirilmadi** (reja bo'yicha 6-bosqichda). Sanoq: 5 fayl, 15 test, 122 qator |
| `npm audit` | Ishga tushirilmadi (tashqi so'rov) — 6-bosqichga |

---

## 1. Qisqa xulosa
Veb ixcham va tartibli: 4 ta runtime bog'liqlik (React 18, React Router 6, lucide), qat'iy TypeScript (`strict`, `noUnused*`), yagona `fetch` o'rami (timeout, 401→bitta umumiy refresh, 429→GET qayta urinish), xodim rejimi UI'da izchil yopilgan, ochiq qarz sahifasi alohida yengil entry. XSS sink'lari yo'q.

Asosiy muammo — **arxitektura "hamma narsani yukla va klientda hisobla"**: ilova har yangilanishda salonning barcha mashina, sotuv va to'lovlarini sahifama-sahifa qayta yuklaydi va qarz, kechikish, foyda, nasiya/naqd hisobotlarini brauzerda hisoblaydi. Kichik salonda tez va offline'ga qulay, lekin ma'lumot o'sishi bilan **throttle (100 so'rov/daqiqa) ga urilib ilova ochilmay qoladi** va 20 000 yozuvdan keyin ma'lumot jim kesiladi (W-1, P1). Moliyaviy hisob ikki joyda (backend `sale-summary.service.ts` va veb `lib/installment.ts`) — hozircha mos, lekin testsiz (W-2).

P0 yo'q. **P1: 1** (W-1). **P2: 4** (W-2 klientdagi moliyaviy hisob, W-3 to'lovda `Idempotency-Key` yo'q, W-4 olingan narxni atomik bo'lmagan almashtirish + S-2 bilan to'qnashuv, W-5 xavfsizlik sarlavhalari yo'q + tokenlar localStorage'da + admin bir origin'da). Qolgani P3.

---

## 2. 3-bosqich §7 savollariga javoblar

| Savol | Javob | Holat |
|---|---|---|
| Veb 401'da refresh qiladimi (S-6 TTL qisqartirish xavfsizmi)? | **Ha**: `http.ts:271-307` — 401'da bitta umumiy `refresh()` (parallel so'rovlar bitta va'dani kutadi), muvaffaqiyatda so'rov qayta yuboriladi, rad etilsa sessiya tozalanadi; tarmoq xatosida sessiya saqlanadi. **Istisno:** rasmlar (`carPhotos.ts:108`, `PassportPhoto.tsx:47`) xom `fetch` bilan — refresh'siz (W-6). TTL qisqartirilsa API ishlaydi, rasmlar vaqti-vaqti bilan ko'rinmay qoladi. | Tasdiqlandi (kod) |
| Xodim rejimida `GET /settings` chaqiriladimi? | **Yo'q**: `store/app.tsx:122-127` xodimda `/reports/cash` va `/settings` so'ramaydi, salon nomi `/auth/me` dan (`staffSettings`). `saveSettings` faqat `isOwner` bo'lganda (`SettingsPage.tsx:100,113`, `NotificationsPage.tsx:305`). | Yopildi |
| Veb xodimga "Mashina olingan narxi"ni ko'rsatadimi/yuboradimi (S-2)? | **Yuboradi — ataylab**: `CarFormPage.tsx:58-59` izohi: "Xodim yangi mashinaga olingan narxni kirita oladi, lekin keyin ko'rmaydi"; `showPurchase = isOwner \|\| !id` → `setPurchasePrice` → `POST /cars/:id/expenses {title:"Mashina olingan narxi"}`. Bundan tashqari xodim "Mashinaga xarajat" oynasida (`CarCosts.tsx:167-213`, erkin matn) aynan shu sarlavhani yozsa ham tannarxga qo'shiladi (`costs.ts:9,43`). Tahrirda maydon yo'q. **Natija:** 3-bosqich S-2 tavsiyasi ("xodimga 403") vebning yangi mashina oqimini buzadi → W-4 da muvofiqlashtirilgan tavsiya. | Tasdiqlandi (kod) → W-4 |
| Token qayerda saqlanadi? | Diler: `localStorage['avtohisob.tokens.v3']` (access + refresh, `http.ts:76-101`). Admin: `localStorage['avtohisob.admin.token.v1']` (12 soat, refresh yo'q, `admin/api.ts:11-47`) — **xuddi shu origin'da**. Offline nusxa: IndexedDB `avtohisob-offline` (pasport raqami, JSHSHIR, telefonlar bilan), chiqishda/sessiya tugaganda o'chiriladi. XSS ta'siri — W-5. | Tasdiqlandi |
| `/q/<token>`: `Referrer-Policy`, token URL'dan sizishi | `q.html` da `<meta name="referrer" content="no-referrer">` va `robots noindex`; nginx `location /q/` da `Referrer-Policy: no-referrer`. Sahifa tashqi resurs yuklamaydi (shrift `/fonts/` dan, havola yo'q) → token Referer orqali chiqmaydi. `vercel.json` dagi sarlavhalar `source: "/q.html"` ga bog'langan; Vercel `headers` so'rov yo'liga (`/q/abc`) qaraydi deb hisoblanadi → u yerda sarlavha qo'llanmasligi mumkin (tasdiqlanmagan), lekin meta teg baribir himoya qiladi. Diler ilovasi `main.tsx:17` ham `/q/` ni tanib, alohida chunk ochadi. | Muammo yo'q (P3 izoh W-11) |
| `vercel.json`/nginx xavfsizlik sarlavhalari | **Yo'q**: CSP, HSTS, `X-Frame-Options`/`frame-ancestors`, `X-Content-Type-Options`, `Permissions-Policy` — hech birida. `nginx.conf` faqat `listen 80` (TLS boshqa joyda deb faraz). | → W-5, W-11 |
| 1-bosqich §12.7: mock prod bundle'ga kiradimi? | **Yo'q** — `VITE_MOCK` qurilish vaqtida doimiyga aylanadi va tarmoq tree-shaking bilan olib tashlanadi (build natijasida `avtohisob.mock` qatori yo'q). | Yopildi |

---

## 3. Stek va arxitektura

**Stek:** React 18.3 + React Router 6.26 (`BrowserRouter`), TypeScript 5.5 strict, Vite 5.4 (2 entry: `index.html`, `q.html`; dev proksi `/api`, `/uploads`, `/health`), CSS oddiy fayllar (`styles.css`, `admin.css`, `public.css`), state — React Context (`store/app.tsx`, `notifications.tsx`, `ui.tsx`), HTTP — o'z `fetch` o'rami, forma validatsiya — qo'lda (`lib/sellValidation.ts`, `useDateErrors`), UI kutubxona yo'q (o'z `components/ui.tsx`, `formFields.tsx`), PWA — `public/sw.js` + IndexedDB nusxa. Test — Vitest.

**Tuzilish:** `pages/` (19 sahifa, eng kattasi 350 qator) → `components/` (35) → `store/` → `api/` (`Repository` interfeysi: `remote.ts` haqiqiy, `mock.ts` sinov) → `lib/` (sof funksiyalar: hisob, sana, format). Admin — lazy chunk (`/admin`), o'z API/state'i. Ochiq sahifa — `src/public/` (diler kodini import qilmaydi).

**Baho:** qatlamlar aniq, `Repository` abstraksiyasi o'z o'rnida (mock rejim uchun), ortiqcha abstraksiya yo'q, fayllar o'rtacha hajmda. Kamchiliklar: bitta katta `AppProvider` (363 qator) hamma narsani ushlaydi (W-8); route darajasida bo'lish yo'q (W-9); eskirgan moslik tarmoqlari (W-12).

## 4. Biznes mantiq va backend bilan moslik

| Hisob | Qayerda | Backend bilan |
|---|---|---|
| Nasiya rejasi (oylik pastga yaxlitlash, qoldiq oxirgi oyga) | `installment.ts:16-25` (faqat sotish oynasi ko'rinishi) | `sale-summary.service.ts:44-95` bilan bir xil; saqlangan sotuvda veb server qaytargan `financed/monthly_payment/last_payment` ni ishlatadi ✔ |
| Qarz, to'langan, qoldiq, kechikish (kun, summa), "bugun to'lov", shartnoma yopilgani | `installment.ts:89-153` (`summarizeSale`) — **klientda** | Backendda xuddi shu algoritm (`sale-summary.service.ts:127-...`, `downPaymentShortfall`) — dublikat; veb server `status`/qoldiqni o'qimaydi, o'zi hisoblaydi (W-2) |
| Tannarx, foyda, marja | `costs.ts:40-67` — faqat klientda (backendda yo'q, 2-bosqich L-2) | Mobil bilan solishtirish — 6-bosqich |
| Kassa (bugungi tushum) | `/reports/cash` bor bo'lsa — server; aks holda `kassa.ts` klientda; `getCashReport` **har qanday** xatoni yutadi (`remote.ts:97-103`) | W-2 |
| Nasiya/naqd/foyda/umumiy hisobotlar, mijozlar ro'yxati | Klientda, `loadAll` ma'lumotidan (`/reports/*`, `/clients` ishlatilmaydi) | W-1, W-2 |
| "Bugun" | `dates.ts:8-14` — `Asia/Tashkent` ✔ (backend `getTashkentToday` bilan mos) |
| Pul | Butun dollar: `MoneyField` faqat raqam (`formFields.tsx:65`), `Number` | Backend `Decimal`; tiyinli qiymat mobil/APIdan kelsa veb `Number` bilan hisoblaydi — 6-bosqich matritsasida |

## 5. API integratsiya
- **Kontrakt:** snake_case ↔ camelCase `mappers.ts` da; javob `unwrap`/`listOf` ko'p shaklga chidamli (`data`, `items`, massiv) — moslik uchun yaxshi, lekin eski shakllarni ham qo'llab-quvvatlaydi (W-12).
- **Auth:** Bearer; 401→refresh→qayta yuborish (POST ham — 401 server ishlov berishidan oldin, xavfsiz); `DEALERSHIP_BLOCKED/SUBSCRIPTION_EXPIRED/STAFF_BLOCKED` → sessiya yopiladi va sabab kirish sahifasida; `FORBIDDEN_FOR_STAFF` → tushunarli matn.
- **Xato/yuklanish:** 30 s (fayl 120 s) timeout, 5xx'da umumiy xabar, validatsiya tafsilotlari ko'rsatiladi; `Button loading` ikki marta bosishni to'sadi; sahifalarda skeleton/empty holatlar bor.
- **Poyga/eskirish:** `reload` ketma-ketlik raqami bilan — faqat oxirgi javob qo'llanadi ✔; fokusda (30 s dan keyin), `online` va kun almashganda avtomatik yangilanadi ✔; xarajatlar `inflight` to'plami bilan takrorlanmaydi, 100 tadan bulk ✔; bildirishnomalar 60 s polling + `visibilitychange`.
- **Pagination/filtr/qidiruv:** serverdan sahifalab **hammasi** olinadi, filtr va qidiruv klientda (W-1). Admin panel — server sahifalash ✔.
- **Takroriy tranzaksiya:** to'lovda `Idempotency-Key` yo'q (W-3); `createSale` → pasport rasmlari ketma-ket, xatoda jim (sotuv saqlanadi) — qabul qilinadigan.

---

## 6. Topilmalar

**W-1. Har yangilanishda butun portfel qayta yuklanadi; throttle va 200 sahifa chegarasi — P1 (hisob koddan, jonli sinalmagan)**
- Joy: `api/http.ts:310-324` (`getAll`: `limit=100`, sahifalar **ketma-ket**, `page <= 200`), `api/remote.ts:84-95` (`loadAll`: `/cars`, `/sales`, `/payments?from=2000-01-01&to=2100-12-31` — hammasi), `store/app.tsx:117-166` (`reload`) va uni chaqiruvchilar: har amaldan keyin (`ReceivePayment.tsx:40`, `CarFormPage.tsx:132` va b.), oynaga qaytish (`app.tsx:225-233`, 30 s), `online`, kun almashishi. Backend: `THROTTLE_LIMIT=100`/60 s foydalanuvchi bo'yicha (`app-config.service.ts:155-158`), `MAX_PAGE_LIMIT=500`.
- Mexanizm: bitta `reload` = ⌈mashina/100⌉ + ⌈sotuv/100⌉ + ⌈to'lov/100⌉ so'rov (+ me, cash, settings, bildirishnoma polling). To'lovlar eng tez o'sadi: 100 ta faol nasiya × 12 oy ≈ 1 200 to'lov/yil.
- Ta'sir:
  1. **~95 sahifadan ortiq** (≈9 500 yozuv) bo'lsa birinchi yuklashning o'zi 429 oladi; GET bir marta ≤5 s kutib qayta urinadi (`http.ts:225-230`), oyna hali tugamagan → yana 429 → `loadAll` butunlay rad etiladi → ma'lumot ko'rinmaydi (429 "server yo'q" deb hisoblanmaydi, offline nusxa ham qo'yilmaydi — `app.tsx:15,157`).
  2. Undan ancha oldin (masalan 3–4 ming yozuv ≈ 40–50 so'rov/reload): ikki amal yoki amal + oynaga qaytish bir daqiqada → limit tugaydi, keyingi POST'lar (to'lov qabul qilish) 429 bilan rad etiladi.
  3. **20 000 yozuvdan keyin** sikl jim to'xtaydi → to'lovlar kesiladi → qarz oshirib, "kechikkan" noto'g'ri ko'rsatiladi (moliyaviy xato, foydalanuvchiga ogohlantirish yo'q).
  4. Har reload'da barcha to'lovlar qayta yuklanadi va har sotuv uchun `summarizeSale` qayta hisoblanadi (tarmoq, CPU, xotira).
- Ildiz sabab: veb server hisobotlari va sahifalashdan foydalanmaydi; barcha ko'rinishlar to'liq lokal nusxa ustida qurilgan (offline'ni oson qilish uchun).
- Tavsiya (bosqichma-bosqich, mavjud funksiyani buzmasdan):
  1. Tez yechim: `getAll` da `limit=500` (so'rovlar 5 baravar kam), 200 sahifa chegarasiga yetganda xato ko'rsatish (jim kesmaslik); 429'da `loadAll` ni xato deb emas, keyinroq qayta urinish deb qarash.
  2. Inkremental yangilash: `GET /payments?updated_since=` / `/sales?updated_since=` (backendga `updatedAt` indeks) — har reload'da faqat o'zgarganlar; amaldan keyin butun reload o'rniga javobdagi yozuvni lokal holatga qo'shish.
  3. Uzoq muddat: ro'yxatlar/hisobotlar uchun server sahifalash va `/reports/*` (2-bosqich P-1 bilan birga backend tezlashtirilgach), lokal nusxa faqat faol shartnomalar uchun.
  4. Throttle'ni yo'l bo'yicha differensiallash (o'qish GET'lari uchun yuqoriroq) — backend tomoni.
- Tekshirish: 6-bosqichda seed (300 mashina, 300 sotuv, 10 000 to'lov) bilan vebni ochish → 429 va bo'sh ekran kutiladi; tuzatishdan keyin — muvaffaqiyatli yuklanish va so'rovlar soni ≤ 20.

**W-2. Moliyaviy hisobning asosiy manbai — klient (backend algoritmi dublikati), testsiz — P2**
- Joy: `lib/installment.ts:89-153` ↔ `backend/src/common/services/sale-summary.service.ts:127-...`; `lib/costs.ts` (backendda ekvivalenti yo'q); `lib/kassa.ts` (server hisobotiga fallback); `remote.ts:97-103` (`getCashReport` `catch { return null }`).
- Holat: ko'rilgan qismlar bir xil (pastga yaxlitlash, boshlang'ich to'lov kamomadi, FIFO, `Asia/Tashkent`, `contractTotal = down + financed` serverning `financed` maydoni bilan). Nomuvofiqlik topilmadi, lekin har o'zgarish ikki (mobil bilan uch) joyda qilinishi kerak; veb uchun bu funksiyalarga **birorta test yo'q** (`__tests__`: dateField, expensesBulk, kassa, notifications, sellValidation).
- Ta'sir: drift bo'lsa egasi vebda, mobilda va mijozning ochiq havolasida (u server hisobini ko'rsatadi) turli qarz ko'radi; `/reports/cash` 500/403 qaytarsa, veb jim klient hisobiga o'tadi — farq sezilmaydi.
- Tavsiya: (1) sotuv ro'yxati javobiga serverning `summary` (paid, remaining, overdue_amount, overdue_days, next_due) qo'shib, vebda shuni ko'rsatish, `summarizeSale` ni faqat offline va oldindan ko'rish uchun qoldirish; (2) o'tishgacha — bir xil fixture'lar bilan backend va veb uchun "oltin" testlar (bir JSON → ikkala tomonda bir xil natija); (3) `getCashReport` faqat tarmoq/404'da fallback qilsin, boshqa xatoni ko'rsatsin.
- Tekshirish: 6-bosqich moslik matritsasi; umumiy fixture testi.

**W-3. To'lov qabul qilishda `Idempotency-Key` yuborilmaydi — P2**
- Joy: `api/remote.ts:345-357` (`addPayment`), `api/http.ts:202-223` (maxsus sarlavha qo'shish imkoni yo'q; 30 s timeout `AbortController`). Backend kalitni qo'llab-quvvatlaydi (`payments-create.ts:117-128`, 24 soat, qator qulfi ostida).
- Ssenariy: sekin internet → server to'lovni yozdi, javob 30 s ichida kelmadi → "Server javob bermadi" → kassir yana bosadi → **ikkinchi to'lov** (backend faqat qarzdan oshishni to'xtatadi; qisman to'lovlarda ikkalasi ham o'tadi). Ikki marta tez bosish `loading` bilan to'silgan.
- Tavsiya: `ReceivePayment` oynasi ochilganda `crypto.randomUUID()` yaratib, shu oynadagi barcha urinishlarda bir xil `Idempotency-Key` yuborish; `httpRequest` ga `headers` parametri. Xuddi shu naqsh `createSale`/`createLegacySale` uchun (backendda ham qo'shish kerak).
- Tekshirish: DevTools'da javobni kechiktirib ikki marta yuborish → bitta to'lov, ikkinchi javob `duplicate`.

**W-4. "Olingan narx"ni almashtirish atomik emas; S-2 tuzatishi bilan to'qnashadi — P2**
- Joy: `components/CarCosts.tsx:14-17` (`setPurchasePrice`: eski yozuvlarni bittalab `DELETE`, keyin `POST`), `pages/CarFormPage.tsx:121-131`.
- Muammolar: (a) o'rtada xato bo'lsa mashina olingan narxsiz qoladi (foyda "hisoblanmaydi") yoki eski+yangi ikkalasi qoladi; (b) tahrirda xarajatlar yuklanmagan va `getExpenses` xato bersa `current=[]` → eski yozuv o'chirilmaydi, yangisi qo'shiladi → **tannarx ikki baravar**; (c) mashina yaratish + olingan narx ikki alohida so'rov — ikkinchisi yiqilsa faqat toast.
- S-2 bilan bog'liqlik: xodim yangi mashinada olingan narxni kiritishi — veb dizayni (`CarFormPage.tsx:58-59`). Backend xodimga bu sarlavhani butunlay taqiqlasa, xodim mashina qo'shganda doim "olingan narxi saqlanmadi" toast'i chiqadi.
- Tavsiya: backendda `PUT /cars/:id/purchase-price {amount, date}` (bitta tranzaksiyada almashtirish; uzoq muddatda `Car.purchasePrice` ustuni — L-2) va `POST /cars` ga ixtiyoriy `purchase_price`. Xodim siyosati (mahsulot qarori): xodim faqat **yaratishda** (yoki olingan narx hali yo'q bo'lsa) o'rnata oladi, keyin faqat egasi; erkin matnli xarajatda shu sarlavha xodim uchun 403. Veb bu endpointga o'tadi.
- Tekshirish: DELETE'dan keyin tarmoqni uzib tahrirlash → tannarx o'zgarmasligi; xodim bilan yangi mashina + narx → 201, tahrirda narx → 403.

**W-5. Brauzer xavfsizlik sarlavhalari yo'q; tokenlar `localStorage` da; admin bilan bir origin — P2**
- Joy: `deploy/nginx.conf`, `deploy/nginx.docker.conf`, `vercel.json` (faqat Cache-Control, `/q` uchun noindex/referrer); `api/http.ts:76-101`, `admin/api.ts:11-47`; `main.tsx:13-14` (`/admin` diler ilovasi bilan bir domenda).
- Holat: XSS sink topilmadi (React escaping, `dangerouslySetInnerHTML`/`innerHTML` yo'q; Word eksport `renderToStaticMarkup` — escaping bilan, `saveWord.ts:25-26` sarlavhani tozalaydi; tashqi havolalar `rel="noreferrer"`). Runtime bog'liqlik atigi 4 ta. Ya'ni hozir ochiq zaiflik yo'q — bu **himoya chuqurligi** kamchiligi.
- Ta'sir (agar kelajakda XSS paydo bo'lsa yoki bog'liqlik buzilsa): refresh token (uzoq muddatli) o'g'irlanadi → salonga to'liq kirish; super-admin brauzeri shu domenni ochgan bo'lsa admin token ham (barcha salonlar). Freym taqiqi yo'q → clickjacking (o'chirish/bekor qilish tugmalari).
- Tavsiya: nginx/Vercel'ga: `Content-Security-Policy: default-src 'self'; img-src 'self' blob: data:; connect-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'self'; form-action 'self'`, `Strict-Transport-Security: max-age=31536000`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: strict-origin-when-cross-origin`, `Permissions-Policy: camera=(self)` (pasport surati uchun kerak bo'lsa). Admin panelni alohida subdomen/hostga (alohida `localStorage`) chiqarish. Uzoq muddat: refresh tokenni `HttpOnly; Secure; SameSite=Strict` cookie'ga (backend o'zgarishi bilan).
- Tekshirish: `curl -I https://<domen>/` sarlavhalar; `securityheaders.com`-ga o'xshash tekshiruv.

**W-6. Himoyalangan rasmlar xom `fetch` bilan: refresh yo'q, kesh yo'q, kichik nusxa yo'q — P3 (S-6 amalga oshirilsa P2)**
- Joy: `lib/carPhotos.ts:95-120` (`useProtectedImage`, `useFirstPhoto`), `components/PassportPhoto.tsx:41-70`.
- Ta'sir: access token tugagan paytda rasm 401 → bo'sh joy (keyingi API so'rovi refresh qilguncha); har karta montajida to'liq o'lchamli asl rasm (8 MB gacha, backend kichraytirmaydi — S-13) qayta yuklanadi; ro'yxatda N mashina = N parallel yuklash.
- Tavsiya: rasm yuklashni `createHttp` orqali (401→refresh) yoki umumiy `fetchBlob` yordamchisi; xotirada `Map<path, objectURL>` kesh; backendda thumbnail (masalan 400 px) va `Cache-Control: private, max-age`.

**W-7. Katta ro'yxatlar to'liq render qilinadi — P3**
- `CarsPage.tsx:81` barcha mashinalar (+har biriga rasm so'rovi), `ClientsPage.tsx:134-142` barcha shartnomalar; ba'zi hisobot sahifalarida `shown` bilan "ko'proq" bor (`IncomePage.tsx:209`, `NasiyaReportPage.tsx:212`). Tavsiya: bir xil `shown`/"Yana ko'rsatish" yoki `IntersectionObserver` bilan bosqichli render; rasmlar `loading="lazy"`ga o'xshash ko'rinishda yuklansin.

**W-8. Yagona katta Context, `value` memo qilinmagan — P3**
- `store/app.tsx:335-356`: har renderda yangi obyekt → `useApp()` ishlatadigan barcha komponentlar `AppProvider` har yangilanganda (masalan `loading` true/false) qayta render bo'ladi; `derived` (`:298-333`) har o'zgarishda barcha sotuvlar uchun `summarizeSale` ni qayta hisoblaydi. Kichik hajmda sezilmaydi, W-1 bilan birga katta salonda sekinlashadi.
- Tavsiya: `useMemo` bilan `value`; ma'lumot va amallarni ikki contextga ajratish yoki selektorli store (masalan `useSyncExternalStore`); yangi kutubxona shart emas.

**W-9. Route darajasida code-splitting yo'q — P3**
- `App.tsx:7-24` barcha 18 sahifani statik import qiladi; `BackupPage` orqali `react-dom/server` (`renderToStaticMarkup`) asosiy bundle'da. Boshlang'ich yuklama ≈ 164 KB gzip JS (main + types) — MVP uchun qabul qilinadi, lekin `React.lazy` bilan hisobot/saqlash/eski shartnoma sahifalarini ajratish oson yutuq.

**W-10. Service worker har qanday HTML navigatsiyani `'/'` kalitiga yozadi — P3 (tasdiqlanmagan: jonli sinalmagan)**
- `public/sw.js:56-73`: `navigate` javobi (`text/html`) har doim `c.put('/', copy)`. Diler o'z brauzerida mijoz havolasini (`/q/<token>`, `q.html`) ochsa, keshdagi diler qobig'i `q.html` bilan almashadi → internetsiz ochilganda diler ilovasi o'rniga bo'sh qarz sahifasi. Tavsiya: faqat `index.html` (yoki `/q/` dan tashqari yo'llar) javobini keshlash.

**W-11. Deploy konfiguratsiyalari to'liq emas va o'zaro nomuvofiq — P3**
- `vercel.json` backend domeni `BACKEND_DOMAIN_NI_YOZING` (1-bosqichda ham qayd etilgan); Vercel'da `/q.html` sarlavhalari `/q/:token` so'roviga qo'llanmasligi mumkin (tasdiqlanmagan; meta teg qoplaydi).
- `nginx.conf`/`nginx.docker.conf`: faqat `:80`, `/health` va `/uploads` proksi yo'q (Vite va Vercel'da bor). Hozirgi media URL'lari API orqali (`/api/v1/cars/...`, `/sales/.../passport-photo`) — amaliy ta'sir faqat eski `/uploads/...` yozuvlarida (tasdiqlanmagan).
- CI (`.github/workflows/deploy.yml`): typecheck + build, **Vitest ishlamaydi**.
- Tavsiya: bitta "rasmiy" deploy yo'li tanlash (hozir backend bilan bir serverda nginx — `DEPLOY.md`), ikkinchisini o'chirish yoki sinxron saqlash; CI'ga `npm test`.

**W-12. Eskirgan moslik kodi va parallel mock qatlami — P3**
- `VITE_API_V2=0`/`VITE_API_PASSPORT=0` tarmoqlari (`lib/legacy.ts`, `lib/passport.ts`, `remote.ts:115-127,227-238`: izohga kodlash, sotuvchini `localStorage` da saqlash va fonda serverga ko'chirish `app.tsx:136-147`), `manager` roli (`mappers.ts:150`), `token`/`items` javob shakllari. Backend endi bitta reliz bilan keladi (3 repo bir vaqtda), eski server qo'llab-quvvatlanishi kerakmi — tasdiqlang; kerak bo'lmasa olib tashlash ~150 qator va bir nechta xato manbaini yo'qotadi.
- Mock qatlami (`api/mock.ts` 417, `mockSeed.ts` 193, `admin/mock.ts`, `mockPublic.ts`) backend qoidalarini qayta yozadi — har backend o'zgarishida eskiradi. Prod bundle'ga kirmaydi (tasdiqlandi). Tavsiya: saqlash, lekin "faqat UI demo" deb belgilash yoki MSW + backend fixture'lariga o'tkazish.

**W-13. UI rol tekshiruvi "fail-open" — P3**
- `mappers.ts:150` noma'lum rol → `owner`; `app.tsx:339` `user` yo'q → `isOwner=true`; offline va nusxa yo'q holatda soxta `owner` foydalanuvchi (`app.tsx:188`). Backend himoya qiladi (faqat UI ko'rinishi), lekin xodimga egasi menyulari ko'rinib, har amalda 403 chiqadi. Tavsiya: noma'lum rol → `staff` (yopiq tomon), offline soxta foydalanuvchi uchun cheklangan rejim.

**W-14. Testlar: moliyaviy yadro qamrab olinmagan — P3 (6-bosqichda batafsil)**
- 5 fayl / 15 test, faqat `lib/`; `installment.ts`, `costs.ts`, `http.ts` (refresh/429 oqimi), `mappers.ts` testsiz; komponent va E2E test yo'q; CI'da ishlamaydi.

**W-15. Ko'p tab'da refresh muvofiqlashtirilmagan — P3 (S-7 bilan bog'liq)**
- `refreshing` faqat bitta tab ichida umumiy (`http.ts:260-291`). Ikki tab bir vaqtda 401 olsa, ikkalasi bir xil refresh token bilan `POST /auth/refresh` yuboradi. Hozir backend ikkalasini ham qabul qiladi (S-7 poygasi); S-7 tavsiyasi ("qayta ishlatilgan token → barcha sessiyalarni bekor qilish") joriy etilsa, bu oddiy holat foydalanuvchini tizimdan chiqarib yuboradi. Tavsiya: `navigator.locks.request('avtohisob-refresh', …)` va qulf ichida `localStorage` dagi token allaqachon yangilanganini tekshirish; backendda qisqa (masalan 10–30 s) "grace" oynasi.

**W-16. Offline nusxada shaxsiy ma'lumot — P3 (izoh)**
- IndexedDB `avtohisob-offline` (`lib/offline.ts`) pasport raqami, JSHSHIR, telefonlar, to'lovlarni shifrlanmagan holda saqlaydi; chiqishda va sessiya tugaganda o'chiriladi (`app.tsx:86-98`). Umumiy kompyuterda "chiqish"siz yopilsa qoladi. Tavsiya: nusxadan pasport/JSHSHIR maydonlarini chiqarib tashlash (offline ko'rish uchun shart emas) va sozlamada "bu qurilmada saqlamaslik" tanlovi.

### 6.1 Tekshirilgan va muammo topilmagan
- XSS: sink yo'q; foydalanuvchi matni faqat JSX orqali; Word eksport escaping bilan; `tel:`/`sms:`/Telegram havolalari kodlangan matn bilan.
- Ochiq sahifa: diler kodi/tokeni yuklanmaydi, faqat `GET /public/sales/:token`, 404/429/tarmoq holatlari alohida; tashqi resurs yo'q.
- Xodim rejimi: `owner(...)` route qo'riqchisi (`App.tsx:48`), menyu filtri (`Layout.tsx:47-48`), xodimga yopiq so'rovlar yuborilmaydi; tannarx/foyda UI'da yashirin.
- Sana mintaqasi `Asia/Tashkent`; to'lov sanasi sotuvdan oldin/kelajakda bo'lmasligi klientda ham tekshiriladi (`ReceivePayment.tsx:30`).
- Sir/maxfiy ma'lumot: repoda faqat `.env.example`; `.env*` gitignore'da; sourcemap o'chiq; `VITE_*` da sir yo'q.
- Sessiya chiqishi: logout serverga refresh tokenni yuboradi, tarmoq xatosida ham lokal tozalanadi; bloklangan salon/xodim kodlari to'g'ri ishlanadi.

---

## 7. Kuchli tomonlar (saqlash kerak)
- Minimal bog'liqliklar va qat'iy TS — kichik hujum yuzasi, oson yangilash.
- `http.ts`: timeout, yagona refresh va'dasi, tarmoq xatosida sessiyani saqlash, 429 qayta urinish, mashina o'qiy oladigan xato kodlari.
- `reload` poyga himoyasi (ketma-ketlik raqami), xarajatlarni bulk yuklash (avvalgi audit A6 tuzatilgan).
- Offline o'qish rejimi (IndexedDB + SW) va chiqishda tozalash.
- Ochiq sahifa alohida entry, `no-referrer`, `noindex`.
- `Repository` abstraksiyasi: mock va remote bir interfeysda.

## 8. Topilmalar jadvali

| ID | Jiddiylik | Qisqacha | Joy |
|---|---|---|---|
| W-1 | P1 | Har reload'da butun portfel (sahifama-sahifa, ketma-ket) → ~9 500 yozuvda 429 bilan ochilmaydi; 20 000 dan keyin jim kesiladi → qarz noto'g'ri | `http.ts:310-324`, `remote.ts:84-95`, `app.tsx:117-233` |
| W-2 | P2 | Qarz/kechikish/foyda/hisobotlar klientda, backend algoritmi dublikati, testsiz; `getCashReport` xatoni yutadi | `installment.ts:89`, `costs.ts`, `remote.ts:97` |
| W-3 | P2 | To'lovda `Idempotency-Key` yo'q → timeout'dan keyin takroriy to'lov | `remote.ts:345`, `http.ts:202` |
| W-4 | P2 | Olingan narx: DELETE+POST atomik emas, tannarx ikki baravar bo'lishi mumkin; S-2 tuzatishi xodim oqimini buzadi | `CarCosts.tsx:14`, `CarFormPage.tsx:121` |
| W-5 | P2 | CSP/HSTS/frame-ancestors yo'q; access+refresh `localStorage` da; admin token bir origin'da | `deploy/nginx*.conf`, `vercel.json`, `http.ts:76`, `admin/api.ts:11` |
| W-6 | P3 | Rasmlar: refresh yo'q, kesh yo'q, asl o'lcham | `carPhotos.ts:95`, `PassportPhoto.tsx:41` |
| W-7 | P3 | Mashina/mijoz ro'yxatlari to'liq render | `CarsPage.tsx:81`, `ClientsPage.tsx:134` |
| W-8 | P3 | Context `value` memo yo'q, yagona katta store | `app.tsx:335` |
| W-9 | P3 | Route code-splitting yo'q, `react-dom/server` asosiy bundle'da | `App.tsx:7-24` |
| W-10 | P3 | SW `/q/` sahifasini diler qobig'i o'rniga keshlaydi (tasdiqlanmagan) | `public/sw.js:56` |
| W-11 | P3 | Vercel domeni to'ldirilmagan; nginx'da TLS, `/health`, `/uploads` yo'q; CI'da test yo'q | `vercel.json`, `deploy/nginx.conf`, `deploy.yml` |
| W-12 | P3 | `VITE_API_V2/PASSPORT=0` eski tarmoqlari, parallel mock mantiq | `lib/legacy.ts`, `api/mock.ts` |
| W-13 | P3 | Noma'lum rol / user yo'q → owner (UI) | `mappers.ts:150`, `app.tsx:339` |
| W-14 | P3 | 15 test, moliyaviy yadro testsiz | `src/__tests__/` |
| W-15 | P3 | Ko'p tab'da parallel refresh (S-7 tuzatilsa logout'ga olib keladi) | `http.ts:260` |
| W-16 | P3 | Offline nusxada pasport/JSHSHIR shifrlanmagan | `lib/offline.ts` |

## 9. Keyingi bosqichlarga uzatiladigan savollar
- **5-bosqich (mobil):** mobil ham butun portfelni yuklaydimi (W-1 ning mobil ekvivalenti, throttle); mobil to'lovda `Idempotency-Key` yuboradimi (W-3); mobil olingan narxni qanday saqlaydi (DELETE+POST yoki boshqa; xodimga ruxsat — W-4/S-2); mobil qarzni o'zi hisoblaydimi yoki server qiymatini oladimi (W-2); 3-bosqich §7 dagi mobil savollari (S-5, S-7, S-1, `sync/import`) o'z kuchida.
- **6-bosqich (moslik/test/infra):** `installment.ts` ↔ `sale-summary.service.ts` ↔ mobil `installment.dart` uchun umumiy fixture testi (W-2); W-1 ni seed bilan jonli takrorlash (so'rovlar soni, 429); vebda Vitest'ni ishga tushirish va CI'ga qo'shish (W-14); prod domenda `curl -I` bilan sarlavhalar (W-5); qaysi deploy yo'li haqiqiy — Vercel yoki nginx (W-11); tiyinli summalar (backend `Decimal` ↔ veb butun dollar) moslik matritsasida.
