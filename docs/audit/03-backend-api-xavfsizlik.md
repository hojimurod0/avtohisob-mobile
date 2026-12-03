# 3-bosqich — Backend B: API va xavfsizlik

Sana: 2026-12-02. Repo: `backend/` (branch `avtohisob`). Usul: faqat o'qish — `main.ts`, guard/strategy/interceptor/filter, barcha 17 controller dekoratorlari, auth/lockout/token, admin, public-links, devices, upload, DTO'lar nuqtali o'qildi (`grep`, `sed -n`).
**Ishga tushirilgan buyruqlar:** faqat o'qish uchun `grep`/`sed`/`git log -S` (git tarixida sir qidirish). Testlar, jonli server, `curl` **ishga tushirilmagan** (yangi migratsiya lokal bazaga qo'llanmagan — 00-PLAN; jonli sinov 6-bosqichda). Shuning uchun topilmalar kod mantiqidan chiqarilgan; tarmoq/server holatiga bog'liqlari **"tasdiqlanmagan"** deb belgilangan.

Jiddiylik: **P0** — kritik; **P1** — production'dan oldin; **P2** — relizdan keyin tez orada; **P3** — yaxshilash.

---

## 1. Qisqa xulosa

API qatlami **yaxshi himoyalangan**: ijara (tenant) izolatsiyasi izchil — har bir `:id` avval `{ id, dealershipId }` bilan topiladi, keyin o'zgartiriladi (IDOR topilmadi); barcha xom SQL parametrlangan (`$queryRawUnsafe` yo'q); refresh token bazada faqat SHA-256 xeshi bilan; parol almashganda eski tokenlar `pv` orqali darhol yopiladi; xodim va salon holati **har so'rovda** bazadan tekshiriladi; admin — alohida kalit + `audience` + `typ`, timing-safe solishtirish; production'da zaif JWT kalit bilan server ishga tushmaydi; loglarda PIN/token/pasport yashiriladi; 500 xatoda stack va Prisma argumentlari chiqmaydi; ochiq havola oq ro'yxatli formatter va 256-bit token bilan.

**P0 topilmadi.** Asosiy xavflar:
1. **Egasi va xodim akkaunti 4 xonali PIN bilan** — telefon bo'yicha bazadagi blok sutkasiga ~1 440 urinishga ruxsat beradi → butun PIN maydoni ~7 kunda, o'rtacha ~3,5 kunda topiladi; ogohlantirish va o'sib boruvchi blok yo'q. **P1** (S-1).
2. **Xodim "Mashina olingan narxi" xarajatini qo'sha oladi** — egasining tannarxi/foydasi o'zgaradi, xodim buni ko'rmaydi va o'chira olmaydi. **P2** (S-2).
3. **`JwtAuthGuard` global emas** — himoya har controller'dagi `@UseGuards` ga bog'liq; yangi controller unutilsa — ochiq (fail-open). Hozir hammasi to'g'ri. **P2** (S-3).
4. **Node `0.0.0.0:4000` da tinglaydi + `trust proxy=1`** — 4000 port tashqaridan ochiq bo'lsa `X-Forwarded-For` soxtalashtiriladi: IP bloklar, `ADMIN_ALLOWED_IPS`, health ichki ma'lumoti chetlab o'tiladi (tasdiqlanmagan — server firewall'i ko'rilmagan). **P2** (S-4).
5. **Bloklangan xodim telefoni push olishda davom etadi** (mijoz ismi, summa) — `DeviceToken` xodimga bog'lanmagan. **P2** (S-5, mobil xulqi 5-bosqichda tasdiqlansin).

---

## 2. 2-bosqich §7 savollariga javoblar

| Savol | Javob | Holat |
|---|---|---|
| Xodim `POST cars/:id/expenses` bilan "Mashina olingan narxi" qo'sha oladimi, tannarx o'zgaradimi? | **Ha.** `cars.controller.ts:131-144` da `@OwnerOnly` yo'q, `cars-expenses.ts:89-108` sarlavhani tekshirmaydi. Veb `frontend/src/lib/costs.ts:43-45` olingan narxni shu sarlavhali yozuvlar **yig'indisi** sifatida oladi → qo'shilgan yozuv tannarxni oshiradi. Javobda xodimga bu yozuv ko'rinmaydi (`stripForStaff`), o'chirish `@OwnerOnly`. | Tasdiqlandi (kod) → S-2 |
| `Role.ADMIN` tokenda `RolesGuard` da qanday baholanadi? | `jwt.strategy.ts:65-70` rolni bazadan oladi: `ADMIN` → `user.role='ADMIN'`. `RolesGuard` (`roles.guard.ts:35-46`) `@Roles('owner')` uchun **403 ACCESS_DENIED** beradi; `@OwnerOnly` esa o'tkazadi (faqat `STAFF` ni to'sadi). `staff-access.helper.ts:15` izohi "ADMIN — egasi hisoblanadi" deydi — mos emas. Kodda `ADMIN` hech qayerda yozilmaydi (faqat qo'lda bazada). Xavf yo'q (yopiq tomonga xato). | Tasdiqlandi → S-11 |
| `GetSalesDto.status` noto'g'ri qiymatda 500 bo'ladimi? | **Ha.** `get-sales.dto.ts:14-16` faqat `@IsString`; `sales-format.ts:113` `toUpperCase() as SaleStatus` → `PrismaClientValidationError`, `prisma-error.mapper.ts` uni tanimaydi → 500. Xuddi shunday `GET /cars?status=` (`cars-format.ts:91`, `get-cars.dto.ts:14-16`). | Tasdiqlandi (kod) → S-9 |
| `auth-lockout.ts:108-118` dagi `$queryRaw` jadval nomini qanday qo'yadi? | `Prisma.raw(table === 'staff' ? '"staff"' : '"dealerships"')` — faqat ikki qattiq qiymatdan, foydalanuvchi kiritmaydi; qolgan qiymatlar tagged template orqali parametr. **SQL injection yo'q.** Butun loyihada xom SQL 4 joyda, hammasi parametrlangan; `$queryRawUnsafe/$executeRawUnsafe`, `eval`, `child_process` yo'q. | Yopildi |
| `staff.controller` da `@Roles` yo'qligi (1-bosqich §12.1) | Class darajasida `@OwnerOnly()` bor (`staff.controller.ts:28`); `JwtAuthGuard` uni `getAllAndOverride([handler, class])` bilan o'qiydi → xodim tokeniga **403 FORBIDDEN_FOR_STAFF**. Muammo emas. | Yopildi |

---

## 3. API qatlami

### 3.1 So'rov oqimi (kuzatilgan, `main.ts`, `app.module.ts`)
`requestLogger` (id, `X-Request-Id` faqat `[A-Za-z0-9._-]{8,64}`) → `helmet` (CSP o'chiq, CORP cross-origin) → `compression` → `express.json/urlencoded 10mb` → CORS → statik `/uploads` → prefiks `api/v1` → `ValidationPipe` (`whitelist`, `transform`, `enableImplicitConversion`, `forbidNonWhitelisted:false`) → **global `CustomThrottlerGuard`** (100/daqiqa; imzosi to'g'ri token bo'lsa — foydalanuvchi bo'yicha, aks holda IP) → controller'dagi `JwtAuthGuard` (+`@OwnerOnly`) / `RolesGuard` / `AdminGuard` → `TransformInterceptor` + global `StaffResponseInterceptor` → `HttpExceptionFilter` (+`prisma-error.mapper`: P2002→409, P2025→404, qolgani 500 umumiy xabar).

### 3.2 Endpoint matritsasi (17 controller tekshirildi)

| Guruh | Auth | Xodimga | Maxsus limit | Izoh |
|---|---|---|---|---|
| `auth` register/login/refresh | `@Public` (guard yo'q) | — | login 10/min IP | register prod'da `ALLOW_REGISTRATION=true` bo'lmasa yopiq |
| `auth` me/logout/change-password | JWT | ha | change-password: 5 xato → 15 daq | |
| `admin/*` | `AdminGuard` (alohida JWT, ixtiyoriy IP ro'yxati, sozlanmagan bo'lsa 404) | — | login 10/min + IP 5 xato | amallar `AuditLog` ga (login, IP) |
| `cars`, `car-photos` | JWT+Roles | ha; `DELETE cars/:id`, `DELETE expenses/:id` — faqat egasi | rasm 8 MB, 8 ta/mashina | **`POST cars/:id/expenses` xodimga ochiq** (S-2) |
| `sales` | JWT+Roles | ha; `legacy`, `cancel`, `migrate-*` — egasi | pasport 8 MB | `POST /sales {is_legacy}` xodimga ochiq (S-12) |
| `payments` | JWT+Roles | ha; `void` — egasi | `Idempotency-Key` 24 soat | |
| `public-links` create/revoke | JWT | ha | — | muddatsiz havola |
| `public/sales/:token` | yo'q | — | 20/min IP | 43 belgili token, faqat ism + qarz |
| `clients`, `notifications` | JWT | ha | — | `clients` sahifalashsiz (2-bosqich P-1) |
| `reports` | JWT | faqat `overdue`; qolgani egasi | — | |
| `overheads`, `settings`, `staff`, `sync` | JWT + class `@OwnerOnly` | **yo'q** | — | `GET /settings` ham xodimga 403 (4/5-bosqichda klient tekshirsin) |
| `devices` | POST — JWT; DELETE — `OptionalJwt` (amalda ochiq) | ha | — | S-10 |
| `health` | `@Public` | — | global | tashqariga faqat `{status}`, ichkariga disk/baza hajmi |

Validatsiya: barcha body DTO'lar `class-validator` bilan; pul — `@IsMoney` (`Max(MAX_MONEY)`), sahifa `limit ≤ 500`, telefon `^\+998\d{9}$`, PIN `^\d{4}$`, sana — haqiqiy kalendar sanasi. `whitelist:true` ortiqcha maydonlarni tashlaydi (mass-assignment yo'q: `UpdateCarDto` da `status`, `dealershipId` yo'q). Kamchilik: so'rov filtrlaridagi enum'lar (S-9) va `sync/import` massivlarida o'lcham chegarasi yo'q (2-bosqich B-1).

Javob/xato formati yagona (muvaffaqiyat: `{ success: true, message, data }`; xato: `{ success: false, message, data: null, error: { code, details, request_id }, errors }`), xato kodlari mashina o'qiy oladigan (`FORBIDDEN_FOR_STAFF`, `SESSION_REVOKED`, `TOO_MANY_ATTEMPTS`…).

---

## 4. Xavfsizlik topilmalari

**S-1. Egasi va xodim 4 xonali PIN bilan kiradi; brute-force chegarasi yetarli emas — P1**
- Joy: `auth/dto/login.dto.ts:38-42` (`^\d{4}$`), `auth-lockout.ts:17-37`, `auth.service.ts:148-218`, `staff-auth.ts:93-120`.
- Mexanizm: 3 qavat — telefon+IP 5 xato, IP 20 xato (xotirada), telefon 15 xato barcha IP'lardan (bazada, atomik). Blok 15 daqiqa, tugagach hisob **noldan** boshlanadi.
- Ildiz sabab: tarqatilgan (ko'p IP'li) hujumni faqat telefon qavati to'xtatadi va u har 15 daqiqada 15 urinish beradi → ~60/soat ≈ **1 440/sutka**. 10 000 variantli PIN: eng yomon holatda ~7 kun, o'rtacha ~3,5 kun (hisob koddan, testda takrorlanmagan). Blok hech qachon uzaymaydi, egasiga xabar yuborilmaydi.
- Ta'sir: egasi akkaunti = salonning butun moliyasi, mijozlar pasport ma'lumotlari va rasmlari, xodimlarni boshqarish. Teskari tomoni: begona odam 15 so'rov/15 daqiqa bilan egasini **doimiy bloklab** qo'ya oladi (DoS).
- Tavsiya (mahsulot qaroriga ta'sir qilmasdan): (1) o'sib boruvchi blok — ketma-ket bloklar soni saqlanadi: 15 daq → 1 soat → 24 soat; (2) blokda egasiga push + admin panelda "shubhali kirishlar"; (3) yangi qurilmadan birinchi kirishda egasi tasdig'i yoki ixtiyoriy 6 xonali PIN egasi uchun; (4) DoS'ni yumshatish uchun ishonchli qurilma (refresh token bor qurilma) blokdan ozod.
- Tekshirish: lockout unit testi (vaqtni soxtalashtirib 1 sutkalik urinishlar sonini hisoblash); 6-bosqichda jonli: 16 ta ketma-ket xato → 429.

**S-2. Xodim tannarx asosini ("Mashina olingan narxi") o'zgartira oladi — P2 (tasdiqlandi, kod)**
- Joy: `cars.controller.ts:131-144`, `cars-expenses.ts:89-108`; tannarx hisobi `frontend/src/lib/costs.ts:43-45` (va mobil — 5-bosqichda).
- Ildiz sabab: olingan narx alohida ustun emas, sarlavhasi bo'yicha topiladigan xarajat (2-bosqich L-2); xodim filtri faqat **javobni** tozalaydi, yozishni emas.
- Ta'sir: xodim (atayin yoki adashib) shu sarlavhali xarajat qo'shsa, egasining foyda hisobotlari jimgina buziladi; xodim natijani ko'rmaydi, o'chira olmaydi; audit'da kim qo'shgani yo'q (2-bosqich D-3).
- Tavsiya: `addExpense` da `isStaffUser(user) && isPurchaseExpenseTitle(dto.title)` → 403 `FORBIDDEN_FOR_STAFF`; uzoq muddatda — `Car.purchasePrice` ustuni (L-2 bilan birga) va xarajatga `createdBy`.
- Tekshirish: xodim tokeni bilan `POST /cars/:id/expenses {title:"Mashina olingan narxi"}` → 403 kutiladi (hozir 201).

**S-3. Autentifikatsiya "fail-open": `JwtAuthGuard` global emas — P2**
- Joy: `app.module.ts:70-75` (global faqat throttler), har controller'da `@UseGuards(JwtAuthGuard…)`; `@Public()` dekoratori mavjud, lekin global guard yo'qligi uchun amalda bezak.
- Ta'sir: hozir barcha 17 controller to'g'ri (§3.2), lekin yangi controller/metodda `@UseGuards` unutilsa — u **ochiq** bo'ladi va `CurrentDealershipId` `undefined` qaytaradi (`where: { dealershipId: undefined }` Prisma'da filtrsiz — boshqa salonlar ma'lumoti).
- Tavsiya: `APP_GUARD` sifatida `JwtAuthGuard` + `RolesGuard`; ochiq yo'llarga `@Public()`; admin controller'ga `@Public()` + `AdminGuard`. `CurrentDealershipId` id bo'lmasa 401 tashlasin (ikkinchi to'siq).
- Tekshirish: e2e — guard'siz test controller 401 qaytarishi; mavjud yo'llar regressiyasi.

**S-4. Node barcha interfeyslarda tinglaydi, `trust proxy` standart 1 — P2 (tasdiqlanmagan: server firewall'i ko'rilmagan)**
- Joy: `main.ts:250` (`app.listen(port)` → `0.0.0.0`), `trust-proxy.helper.ts` (bo'sh → 1), `DEPLOY.md` da firewall/ufw yo'q, nginx `proxy_pass 127.0.0.1:4000`.
- Ta'sir: agar 4000 port tashqaridan ochiq bo'lsa, mijoz `X-Forwarded-For: <istalgan IP>` yuborib `req.ip` ni o'zi tanlaydi → login IP bloklari, admin login IP bloki, **`ADMIN_ALLOWED_IPS`**, ochiq havola 20/min, health "ichki" tekshiruvi (`internal-request.ts:30`) chetlab o'tiladi; TLS'siz trafik.
- Tavsiya: `app.listen(port, process.env.HOST ?? '127.0.0.1')`; DEPLOY.md'ga `ufw default deny incoming; ufw allow 22,80,443`.
- Tekshirish: serverda `ss -tlnp | grep 4000` (127.0.0.1 bo'lishi kerak); tashqaridan `curl http://<server-ip>:4000/health` → ulanmasligi kerak.

**S-5. Bloklangan/o'chirilgan xodim qurilmasi push olishda davom etadi — P2 (tasdiqlanmagan: mobil 401'da tokenni o'chiradimi — 5-bosqich)**
- Joy: `schema.prisma` `DeviceToken` (faqat `dealershipId`), `staff.service.ts:81-86,176` (blokda faqat refresh tokenlar bekor), `payments-push.ts:84-95` (push matni: mijoz ismi, summa, qoldiq).
- Ta'sir: ishdan bo'shatilgan xodim telefoni salonning to'lov xabarlarini (shaxsiy ma'lumot) olishda davom etishi mumkin.
- Tavsiya: `DeviceToken.staffId` (nullable) — xodim blok/PIN tiklashda uning tokenlari o'chiriladi; push yuborishda faol bo'lmagan xodim tokenlari chiqarib tashlanadi.
- Tekshirish: xodim qurilmasini ro'yxatdan o'tkazish → xodimni bloklash → to'lov → `device_tokens` da token qolmasligi.

**S-6. Access token 1 kun yashaydi; logout uni bekor qilmaydi — P3**
- Joy: `app-config.service.ts:128` (`'1d'`), `auth.service.ts:349-375` (logout faqat refresh va qurilma tokenini o'chiradi).
- Ta'sir: o'g'irlangan/eski qurilmadagi egasi tokeni 24 soatgacha ishlaydi (parol almashmasa). Refresh mexanizmi bor — uzun access token shart emas.
- Tavsiya: `JWT_ACCESS_TOKEN_EXPIRES_IN=15m…1h` (klientlar 401'da refresh qilishini 4/5-bosqichda tasdiqlab).

**S-7. Refresh token rotatsiyasida poyga va qayta ishlatishni aniqlash yo'q — P3**
- Joy: `auth.service.ts:263-301`, `staff-auth.ts:146-178`: `findUnique` → shartsiz `update({ revokedAt })`.
- Ta'sir: bir xil refresh token bilan ikki parallel so'rov ikkalasi ham yangi sessiya oladi; bekor qilingan tokenni qayta ishlatish o'g'irlik belgisi sifatida qaralmaydi.
- Tavsiya: `updateMany({ where: { id, revokedAt: null } })` va `count===1` tekshiruvi; bekor qilingan token kelsa — shu egasining barcha refresh tokenlarini bekor qilish.

**S-8. Telefon raqami mavjudligini javob vaqtidan bilish — P3**
- Joy: `auth.service.ts:179-197` — noma'lum raqamda bcrypt ishlamaydi (tez javob), ma'lum raqamda `bcrypt.compare` (~50–100 ms). Admin login'da bu hal qilingan (`admin-auth.service.ts` — har doim bcrypt).
- Tavsiya: noma'lum raqamda soxta xesh bilan `bcrypt.compare`.

**S-9. Noto'g'ri enum filtri 500 qaytaradi — P3 (tasdiqlandi, kod)**
- Joy: `GET /sales?status=x` (`sales-format.ts:113`), `GET /cars?status=x` (`cars-format.ts:91`).
- Ta'sir: 400 o'rniga 500, xato logi va monitoring signali shovqini. Ma'lumot chiqmaydi (filtr umumiy xabar beradi).
- Tavsiya: DTO'da `@IsIn(['all','active','closed','cancelled'])` (va mashina holatlari); `mapPrismaError` ga `PrismaClientValidationError → 400`.

**S-10. `devices` yo'llari — P3**
- `DELETE /devices/:token` amalda autentifikatsiyasiz (`OptionalJwtAuthGuard`, servisda egalik tekshirilmaydi); `POST /devices` `upsert({ where: { token } })` tokenni boshqa salonga ko'chiradi. Ikkalasi ham FCM tokenini bilishni talab qiladi (ochiq emas) — xavf past.
- Tavsiya: DELETE'da token bo'yicha o'chirish qolishi mumkin, lekin JWT bo'lsa `dealershipId` bilan cheklash; boshqa salonga ko'chirishni logga yozish.

**S-11. `Role.ADMIN` va ikki xil rol tekshiruvi — P3**
- `@Roles('owner')` va `@OwnerOnly()` turlicha ishlaydi (ADMIN uchun biri 403, biri ruxsat); ko'p metodda ikkalasi birga (`cars.controller.ts:97-98`, `payments.controller.ts:96-97`, `sales.controller.ts:120-121`). Hozir zararsiz.
- Tavsiya: bitta mexanizm (`@OwnerOnly`), `Role` enumidan `ADMIN` ni olib tashlash yoki `RolesGuard` da `ADMIN→OWNER` (2-bosqich A-4 bilan birga).

**S-12. Xodim `POST /sales {is_legacy:true}` bilan avvalgi (o'tgan sanali) sotuv yarata oladi — P3 (mahsulot niyati tasdiqlanmagan)**
- `POST /sales/legacy` — `@OwnerOnly` (`sales.controller.ts:80`), lekin xuddi shu turdagi yozuv `POST /sales` da `is_legacy` bilan xodimga ochiq (`sales-create.ts:115-119`). Siyosat nomuvofiq.
- Tavsiya: xodim uchun `is_legacy` ni 403 qilish yoki ikkala yo'lni bir xil siyosatga keltirish (2-bosqich A-3).

**S-13. Fayl yuklash: kvota yo'q, xotira va sinxron yozish — P3**
- Joy: multer xotira bufer (8 MB), `passport-storage.service.ts:97` (`fs.writeFileSync`), mashinalar soni cheklanmagan, salon bo'yicha disk kvotasi yo'q; global limit 100/min/foydalanuvchi.
- Ijobiy: MIME baytlar bo'yicha aniqlanadi (`detectImageMime`), fayl nomi DB'da tekshirilgan id'dan (path traversal yo'q — `findSaleOrThrow`/`findCarOrThrow` avval), maxfiy papka ochiq `/uploads` bilan ustma-ust tushsa tarqatilmaydi.
- Ta'sir: buzilgan akkaunt nazariy jihatdan ~800 MB/daqiqa disk to'ldirishi mumkin (health disk tekshiruvi ogohlantiradi, to'xtatmaydi).
- Tavsiya: yuklash yo'llariga alohida throttle (masalan 20/min), salon bo'yicha kvota, rasmni qayta kodlash/kichraytirish (EXIF ham tozalanadi), `fs.promises`.

**S-14. Kichik konfiguratsiya masalalari — P3**
- CORS: `ALLOWED_ORIGINS` berilmasa production'da ham `'*'` → har qanday origin `credentials:true` bilan aks ettiriladi (`app-config.service.ts:42-45`, `main.ts:79-82`). Auth Bearer sarlavhada (cookie yo'q) — CSRF xavfi yo'q, lekin prod'da bo'sh qiymatda server ishga tushmasligi kerak (JWT kalitlari kabi).
- `express.json({ limit: '10mb' })` hamma yo'lga (`main.ts:61`) — faqat `sync/import` ga katta tana kerak; standart 1 MB, `sync` ga alohida.
- `helmet` CSP butunlay o'chiq — faqat Swagger uchun kerak; API JSON bo'lgani uchun xavf past.
- Admin tokeni 12 soat, bekor qilish/logout yo'q; admin login bloki faqat IP bo'yicha (S-4 bilan birga zaiflashadi). Prod'da `ADMIN_ALLOWED_IPS` ni majburiy qilish tavsiya.
- Ochiq havola muddatsiz va shartnoma yopilgandan keyin ham ishlaydi; xodim ham yarata/bekor qila oladi — mahsulot qarori bo'lishi mumkin, izoh sifatida.
- `prisma.config.ts` default `postgres:postgres@localhost` — faqat CLI uchun, ilova `DATABASE_URL` siz prod'da ishlamaydi; xavf past.

### 4.1 Tekshirilgan va muammo topilmagan
- **IDOR / ijara izolatsiyasi:** `where: { id }` bilan `update/delete` qilingan barcha joylar (cars, sales-passport, notifications, staff, overheads, car-photos, payments) oldidan `{ id, dealershipId }` bilan topish bor. Idempotency qidiruvi ham `dealershipId` bilan. Pasport/mashina rasmlari faqat DB tekshiruvidan keyin, salon papkasidan beriladi.
- **SQL injection:** yo'q (§2). **XSS:** API JSON qaytaradi; HTML generatsiya yo'q (veb tomoni 4-bosqichda).
- **Parol hash:** bcrypt 10 raund; admin parol — faqat bcrypt xesh env'da.
- **JWT:** access/refresh/admin — uchta alohida kalit (prod'da bir xil bo'lsa ishga tushmaydi), refresh `jwtid` bilan, `ignoreExpiration:false`; xodim tokeni `dealership_id` mosligi bilan tekshiriladi.
- **Maxfiy ma'lumot chiqishi:** `log-redact.helper.ts` (PIN, token, pasport, JSHSHIR), so'rov tanasi va query loglanmaydi; 500 javobda umumiy xabar; ochiq havolada faqat ism, mashina, jadval.
- **Sirlar:** repoda faqat `.env.example`; git tarixida haqiqiy kalit topilmadi (`git log -S "BEGIN PRIVATE KEY"` → faqat namuna `YOUR_KEY`).
- **Swagger:** prod'da `SWAGGER_PASSWORD ≥ 12` bo'lmasa 404, Basic-auth timing-safe.
- **Maintenance yo'llari:** prod'da `ENABLE_MAINTENANCE_ENDPOINTS` siz 404, faqat egasi.

---

## 5. Kuchli tomonlar (saqlash kerak)
- Tenant izolatsiyasi izchil naqsh: avval scoped `findFirst`, keyin amal.
- Holat har so'rovda bazadan: bloklangan salon/xodim, parol versiyasi (`pv`) — tokenni kutmasdan darhol kuchga kiradi.
- Brute-force himoyasi urinishni tekshiruvdan **oldin** band qiladi (parallel so'rovlar bilan chegaradan oshib bo'lmaydi), xotira xaritalari hajmi cheklangan.
- Admin qatlami to'liq ajratilgan: alohida kalit, `aud`, `typ`, `sub===ADMIN_LOGIN`, sozlanmagan bo'lsa 404, har amal audit'da.
- Xodim javob filtri global va chuqur (12 daraja), snake/camel ikkala shaklda.
- Production fail-fast: zaif/dev JWT kalit, bir xil kalitlar, admin kalit = diler kaliti → ishga tushmaydi.

## 6. Topilmalar jadvali

| ID | Jiddiylik | Qisqacha | Joy |
|---|---|---|---|
| S-1 | P1 | 4 xonali PIN, telefon bo'yicha ~1 440 urinish/sutka, blok o'smaydi, ogohlantirish yo'q; doimiy bloklash DoS | `auth-lockout.ts`, `login.dto.ts:38-42` |
| S-2 | P2 | Xodim "Mashina olingan narxi" xarajatini qo'sha oladi → egasining tannarxi buziladi | `cars.controller.ts:131`, `cars-expenses.ts:89` |
| S-3 | P2 | `JwtAuthGuard` global emas (fail-open dizayn) | `app.module.ts:70-75` |
| S-4 | P2 | `0.0.0.0:4000` + `trust proxy=1` → XFF soxtalash, `ADMIN_ALLOWED_IPS` chetlab o'tish (tasdiqlanmagan) | `main.ts:250`, `trust-proxy.helper.ts` |
| S-5 | P2 | Bloklangan xodim qurilmasiga push davom etadi (tasdiqlanmagan) | `schema.prisma` `DeviceToken`, `staff.service.ts:81` |
| S-6 | P3 | Access token 1 kun, logout bekor qilmaydi | `app-config.service.ts:128` |
| S-7 | P3 | Refresh rotatsiya poygasi, qayta ishlatish aniqlanmaydi | `auth.service.ts:263-301` |
| S-8 | P3 | Telefon mavjudligi javob vaqtidan bilinadi | `auth.service.ts:179-197` |
| S-9 | P3 | Noto'g'ri `status` filtri → 500 | `sales-format.ts:113`, `cars-format.ts:91` |
| S-10 | P3 | `DELETE /devices/:token` ochiq, `POST` tokenni boshqa salonga ko'chiradi | `devices.service.ts` |
| S-11 | P3 | `@Roles('owner')` va `@OwnerOnly` turlicha; `Role.ADMIN` | `roles.guard.ts`, `jwt.strategy.ts:65` |
| S-12 | P3 | Xodim `is_legacy` bilan avvalgi sotuv yaratadi (`/sales/legacy` esa faqat egasi) | `sales-create.ts:115` |
| S-13 | P3 | Yuklashda kvota/alohida throttle yo'q, sinxron yozish | `passport-storage.service.ts:97` |
| S-14 | P3 | CORS prod default `*`, 10 MB tana hamma yo'lga, CSP o'chiq, admin token bekor qilinmaydi, havola muddatsiz | `app-config.service.ts:42`, `main.ts:61` |

## 7. Keyingi bosqichlarga uzatiladigan savollar
- **4-bosqich (veb):** veb 401'da refresh qiladimi (S-6 TTL qisqartirish xavfsizligi); xodim rejimida `GET /settings` (403) chaqiriladimi; veb xodimga "Mashina olingan narxi" maydonini ko'rsatadimi/yuboradimi (S-2); token qayerda saqlanadi (localStorage → XSS ta'siri); `/q/<token>` sahifasida `Referrer-Policy` va token URL'dan sizib chiqmasligi; `vercel.json`/nginx xavfsizlik sarlavhalari.
- **5-bosqich (mobil):** 401/logout'da `DELETE /devices/:token` chaqiriladimi (S-5); xodim qurilmasi push ro'yxatdan o'tkazadimi; refresh oqimi va parallel refresh (S-7); PIN ekranida qo'shimcha cheklov bormi (S-1); eski APK `sync/import` (2-bosqichdan).
- **6-bosqich (infra/test):** serverda `ss -tlnp` va firewall (S-4); `TRUST_PROXY` qiymati; prod `.env` da `ALLOWED_ORIGINS`, `ADMIN_ALLOWED_IPS`, `JWT_ACCESS_TOKEN_EXPIRES_IN`; S-1/S-2/S-9 uchun e2e testlar; xavfsizlik e2e to'plami (guard'siz yo'l yo'qligi, IDOR — boshqa salon id'si bilan har endpoint 404).
