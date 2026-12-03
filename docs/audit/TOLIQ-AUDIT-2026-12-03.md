# AvtoHisob — to'liq texnik audit (2026-12-03)

> **Holat:** bosqichma-bosqich yozilmoqda. Har faza o'z faylini `docs/audit/toliq-audit/` ga yozadi; bu asosiy fayl ularga havola qiladi. Kuzatuv: [`toliq-audit/HOLAT.md`](toliq-audit/HOLAT.md).
> **Qamrov:** `backend/` (NestJS), `frontend/` (React veb + admin panel), ildiz Flutter ilovasi, `docs/`, `backend/DEPLOY.md`, `release/`.
> **Usul:** README emas, manba kod o'qiladi; muhim oqimlar UI → API → servis → baza → javobgacha kuzatiladi; testlar haqiqatan yurgiziladi (5-faza). Bu audit hech bir loyiha faylini o'zgartirmaydi.
> **Belgilar:** **[F]** tasdiqlangan fakt (fayl:qator bilan); **[T]** taxmin/xulosa; **[?]** tekshirib bo'lmagan.
> **Sirlar:** `backend/.env`, `release/lokal-*.txt`, `android/key.properties`, `*.jks`, `google-services.json` qiymatlari hisobotga yozilmaydi — faqat joyi va xavfi.
> **Foydalanuvchi qarorlari (xato hisoblanmaydi):** faqat dollar; xodim soni cheklanmagan va egasi xodimni o'chira oladi; mashina rasmini qo'shish hech qayerda yo'q; mobilda "Avvalgi mashina qo'shish" yo'q; har salonga bitta egasi, `/admin` da yaratiladi.

## Muammo ID tizimi

| Prefiks | Soha | Faza |
|---|---|---|
| `INV-` | Inventar, repo holati, bog'liqliklar | 1 |
| `ARX-` | Arxitektura | 1 |
| `BL-` | Biznes mantiq va hisob-kitob | 2 |
| `DB-` | Baza va ma'lumot yaxlitligi | 2 |
| `API-` | Backend API | 2 |
| `WEB-` | Veb frontend | 3 |
| `MOB-` | Flutter | 4 |
| `SEC-` | Xavfsizlik | 5 |
| `PERF-` | Performance va kengayuvchanlik | 5 |
| `QA-` | Testlar | 5 |
| `OPS-` | DevOps va deploy | 5 |
| `CQ-` | Kod sifati | 5 |

Severity: Critical / High / Medium / Low / Info. Prioritet: P0 (deploydan oldin shart) … P3 (keyinroq).

---

## 1. Executive Summary
_6-fazada yoziladi._

## 2. Project Overview
→ [`toliq-audit/01-inventar-arxitektura.md#2-project-overview`](toliq-audit/01-inventar-arxitektura.md#2-project-overview)

Qisqacha: avtosalonlar uchun ombor, naqd/nasiya savdo, to'lov, xarajat va foyda hisobi. Uchta alohida git repo (backend, veb, Flutter), **hech birida remote yo'q va 12-noyabrdan beri commit yo'q** (INV-01). Tenant = salon (`dealerships`), egasi akkaunti salon yozuvining o'zida; xodimlar alohida jadvalda; platforma admini env orqali.

## 3. Technology Stack
→ [`toliq-audit/01-inventar-arxitektura.md#3-technology-stack`](toliq-audit/01-inventar-arxitektura.md#3-technology-stack)

Backend: Node 22, TypeScript 6.0, NestJS 12.1, Express 5, Prisma 7.10 + pg, PostgreSQL, JWT + bcrypt, FCM. Veb: React 18.3, Vite 5.4, react-router 6.26, TypeScript 5.5 (runtime'da atigi 4 paket). Mobil: Flutter 3.41.6, flutter_bloc 9.1, get_it 9.3, dio 5.11, flutter_secure_storage 11.2, Firebase Messaging 17 (konfiguratsiya fayllari hali yo'q).

## 4. Folder/File Structure
→ [`toliq-audit/01-inventar-arxitektura.md#4-folderfile-structure`](toliq-audit/01-inventar-arxitektura.md#4-folderfile-structure)

## 5. Architecture
→ [`toliq-audit/01-inventar-arxitektura.md#5-architecture`](toliq-audit/01-inventar-arxitektura.md#5-architecture)

Qisqacha: backend — NestJS modulli monolit (Controller → Service → Prisma, modul darajasida aylanma bog'liqlik yo'q); veb — Context store + Repository pattern; mobil — Feature-first Clean Architecture (domain qatlami toza). **Eng katta arxitektura zaifligi:** ikkala klient salonning barcha ma'lumotini yuklab, moliyaviy hisobni o'zi qiladi — bir xil formula uch tilda uch marta yozilgan (ARX-01) va klientlar ma'lumot hajmiga chiziqli bog'liq (ARX-02).

## 6. Feature Inventory
_2–4-fazalarda to'planadi, 6-fazada yakuniy jadval._

Backend qismi (44 funksiya, holat belgilari bilan) → [`toliq-audit/02-backend-baza-api-biznes.md#6-feature-inventory--backend-qismi`](toliq-audit/02-backend-baza-api-biznes.md#6-feature-inventory--backend-qismi). Davr bo'yicha foyda backendda yo'q (faqat klientlarda); `/cars`, `/sales` filtrlari noto'g'ri qiymatda 500 beradi.

Veb qismi (39 funksiya, holat belgilari bilan) → [`toliq-audit/03-veb.md#6-feature-inventory--veb-qismi`](toliq-audit/03-veb.md#6-feature-inventory--veb-qismi). 🔴: tannarx saqlash (WEB-03), internetsiz qobiq (WEB-07); 🟠: void/bekor qilingan sotuv ko'rinmaydi (WEB-02), sozlamalar qisman; vebda yo'q: yangi sotuvda qo'lda jadval.

Mobil qismi (38 funksiya, holat belgilari bilan) → [`toliq-audit/04-flutter.md#6-feature-inventory--mobil-qismi`](toliq-audit/04-flutter.md#6-feature-inventory--mobil-qismi). 🔴: Hisobot plitkalari (legacy nomuvofiqligi — MOB-01); 🟠: chiqish (MOB-03), shartnoma/void/bekor qilish (MOB-02), push (Firebase konfiguratsiyasi yo'q), sozlamalar; mobilda yo'q: avvalgi sotuv (qaror), yangi sotuvda qo'lda jadval.

## 7. Business Logic
→ [`toliq-audit/02-backend-baza-api-biznes.md#7-business-logic`](toliq-audit/02-backend-baza-api-biznes.md#7-business-logic)

Qisqacha: pul butun dollar (`BigInt`), nasiya foizsiz — `floor(qoldiq/oy)`, qoldiq oxirgi oyga; qarz/kamomad/FIFO/kechikish formulasi backend, veb va Flutter'da **ekvivalent** (raqamli misollar bilan tekshirildi). **ARX-01 qisman tasdiqlandi:** farqlar agregat qatlamida — kassa "shu oy qolgan" (BL-02), faqat ACTIVE sotuvlar (BL-03), Flutter'da qurilma vaqt zonasi (BL-08) va legacy tushumi (BL-09); oylik/yillik/sof foyda esa umuman backendda yo'q, faqat ikki klientda (BL-01, High). Tannarx — "Mashina olingan narxi" sarlavhali xarajat, klientlarda atomik bo'lmagan o'chir+qo'sh (BL-06, ARX-04 tasdiqlandi). Xodim `POST /sales` + `is_legacy` orqali OwnerOnly avvalgi sotuv cheklovini chetlab o'tadi (BL-04).

## 8. Database
→ [`toliq-audit/02-backend-baza-api-biznes.md#8-database`](toliq-audit/02-backend-baza-api-biznes.md#8-database)

Qisqacha: 13 jadval, barcha yozish oqimlari tranzaksiyada, shartli yozuv + `FOR UPDATE` + advisory lock — ikki marta sotish, parallel to'lov, ikki marta void yopilgan. Har servisda `dealershipId` filtri bor (raw SQL'da ikki tomonlama), salonlararo o'qish yo'li topilmadi; RLS yo'q. Zaif joylar: idempotency/kvitansiya bazada unique emas (DB-01), salon o'chsa butun tarix va audit CASCADE (DB-02), CHECK cheklovlari yo'q (DB-03), cron N+1 (DB-08).

## 9. API Documentation
→ [`toliq-audit/02-backend-baza-api-biznes.md#9-api-documentation`](toliq-audit/02-backend-baza-api-biznes.md#9-api-documentation)

Qisqacha: ~70 endpoint (`api/v1`), har biri auth/DTO/xato/baza/tenant bilan jadvalda; admin API (alohida JWT, IP ro'yxati, 404 bilan yashirish) va ochiq havola (oq ro'yxat javob, 256-bit token) yaxshi himoyalangan. Jonli tasdiqlangan: `GET /cars?status=foo`, `/sales?status=foo`, `/cars?q=40000` → **500** (API-01, API-02). Past xavflar: qurilma tokenini autentifikatsiyasiz o'chirish (API-05), ochiq havola tokeni loglarda (API-06), cheksiz `note`/summa (API-04).

## 10. Flutter Audit
→ [`toliq-audit/04-flutter.md#10-flutter-audit`](toliq-audit/04-flutter.md#10-flutter-audit)

Qisqacha: mobil ilova izchil Clean Architecture va puxta tarmoq qatlamiga ega (single-flight refresh, tarmoqda sessiyani yopmaslik, 429 bilan qayta urinish, to'lovda `Idempotency-Key` + serverdan tekshirish, release yig'ma himoyalari, HTTPS majburiy); moliyaviy domen unit testlangan. Lekin u ham "qalin klient": `summary`, `/reports/*`, `/clients` ishlatilmaydi, barcha hisob telefonda (BL-01). Hisobot ekranida "Ko'chadagi pul" legacy'siz, "Kechikkan" legacy bilan — backend va Mijozlar bo'limidan farqli (MOB-01); bekor qilingan sotuv ko'rinmaydi, void to'lov faqat vaqtincha ko'rinadi, bekor qilish sababi so'ralmaydi (MOB-02); chiqishda xotira holati va lokal eslatmalar tozalanmaydi (MOB-03); offline nusxa/pasport rasmlari shifrlanmagan, `allowBackup` default (MOB-04). Xodim cheklovlari backend bilan mos, BL-04 ga mobil yo'li yo'q. Ilova qurilmada ishga tushirilmadi.

## 11. Web Frontend Audit
→ [`toliq-audit/03-veb.md#11-web-frontend-audit`](toliq-audit/03-veb.md#11-web-frontend-audit)

Qisqacha: React SPA puxta yozilgan HTTP qatlamiga ega (timeout, 429 bilan qayta urinish, umumiy refresh, to'lovda `Idempotency-Key`, IndexedDB'da internetsiz nusxa); mock kodi prod bundle'ga tushmaydi, admin va mijoz sahifasi alohida chunk, XSS uchun xavfli API ishlatilmaydi. Lekin veb **hamma moliyaviy hisobni o'zi qiladi**: `/reports/cash` har yangilanishda so'raladi-yu ishlatilmaydi, `summary` e'tiborsiz (WEB-01 — BL-01/02/03 vebda tasdiqlandi). Bekor qilingan to'lov va sotuvlar vebda umuman ko'rinmaydi (WEB-02), tannarx saqlash atomik emas va chekka holatda 2× yozadi (WEB-03), tokenlar `localStorage` da va hostingda CSP/xavfsizlik sarlavhalari yo'q (WEB-04), vebning moliyaviy yadrosiga unit test yo'q (WEB-05). Xodim UI cheklovlari backend bilan mos; xodim uchun UI'da `is_legacy` yo'li yo'q (BL-04 faqat API orqali). Admin panel va `/q/<token>` kontrakti backend bilan to'liq mos. Veb `:5190` audit vaqtida ishlamagani uchun UI jonli sinalmadi.

## 12. Security
→ [`toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#12-security`](toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#12-security)

Qisqacha: Critical yo'q. Kuchli: har so'rovda sessiya bazadan tekshiriladi (blok/PIN almashishi darhol), atomik 3 qavatli lockout, production'da sirlar va Swagger majburiy tekshiriladi, SQL faqat parametrlangan, fayl yuklash sehrli bayt + `nosniff` + `CSP sandbox` + tenant papkasi (path traversal yo'q), loglarda tana/sarlavha/query yo'q, tenant izolyatsiyasi e2e bilan isbotlangan, CSRF qo'llanilmaydi (Bearer). **Asosiy zaiflik — yagona omil 4 xonali PIN, egasi uchun ham (SEC-01, High).** Medium: veb CSP yo'q va nginx sarlavha merosi (SEC-03, WEB-04 bilan), PII va zaxira shifrlanmagan (SEC-06); ochiq qolganlar BL-04, API-05/06/11.

## 13. Performance/Scalability
→ [`toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#13-performancescalability`](toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#13-performancescalability)

Qisqacha: bitta Node jarayon + PostgreSQL bitta 2 GB serverda, klientlar barcha ma'lumotni yuklaydi. **100 va 1 000 foydalanuvchi — yetadi** (1 000 dan oldin: cron qulfi, PITR, monitoring, hisobot keshi). **10 000 — yetmaydi:** server agregatlari + klientda sahifalab/delta yuklash (ARX-02, BL-01), Redis (lockout/throttler), obyekt saqlash, navbat, 2+ instansiya, alohida baza. **100 000** — partitsiyalash, replikalar, worker xizmatlari, kuzatuv. O'lchov (5 000 mashinali salon): `/clients` 487 ms / 680 KB, hisobotlar 290–414 ms. Topilmalar: PERF-01…PERF-03 (Medium), PERF-05 (Low), PERF-04 (Info).

## 14. Testing Results
→ [`toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#14-testing-results`](toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#14-testing-results)

Haqiqiy natija (2026-12-03): backend `tsc` ✅, `oxlint` ✅ 0, `vitest` **249/250** (1 perf testi yuklamada timeout — QA-01; ⟨PERF_RERUN_SHORT⟩), coverage ⟨COV_SHORT⟩; veb `tsc` ✅, `vitest` **58/58** ✅, build ✅ (540 KB / gzip 168 KB); mobil `flutter analyze` ✅ 0, `flutter test` ⟨FL_SHORT⟩. E2e (35) baza to'xtagani uchun yurgizilmadi (bugun foydalanuvchi tomonidan 33/33 ×2). CI: backend faqat build + unit, veb typecheck + build (testsiz), Flutter CI yo'q; triggerlar remote'siz repo'da hech qachon ishlamagan (QA-02). Ma'lum buglar (API-01/02, BL-04, BL-05) testlanmagan (QA-03); uch implementatsiya uchun golden test yo'q (QA-05).

## 15. DevOps
→ [`toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#15-devops`](toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#15-devops)

Qisqacha: **uchta zid deploy yo'li** — PM2 + git (DEPLOY.md, backend CI), systemd + paket (`release/server`), Vercel (veb CI); ikki xil zaxira tizimi (OPS-01, High). `release/server` yo'li o'zi sifatli (idempotent o'rnatish, systemd qattiqlashtirish, zaxira → migratsiya → `/health` → avtomatik kod rollback, kunlik tekshirilgan dump + rasm snapshotlari), lekin git'da emas (OPS-02). Zaxira RPO 24 soat, PITR yo'q, tashqi nusxa ixtiyoriy, tiklash sinalmagan (OPS-03); monitoring/alert yo'q (OPS-04); migratsiya rollback'i va CI `cancel-in-progress` (OPS-05); mobil reliz kaliti/`env/prod.json` (OPS-08).

## 16. Code Quality
→ [`toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#16-code-quality`](toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#16-code-quality)

Qisqacha: yaxshi — strict TypeScript, backendda `any` 13 ta (vebda 0), statik tahlil uchala repo'da toza, TODO/FIXME yo'q, eng katta fayl ~500 qator, izohlar "nega"ni tushuntiradi. Qarz: moliyaviy formula uch tilda (CQ-01 = ARX-01), AvtoDiler/shablon qoldiqlari (CQ-02), "sehrli satr" tannarx (CQ-03), o'lik kod (CQ-04), ikki rol mexanizmi (CQ-05).

## 17. Bugs and Technical Debt
_Har faza topilmalari o'z faylida; 6-fazada yagona ro'yxat._

1-faza: [INV-01, ARX-01…ARX-09, INV-02…INV-04](toliq-audit/01-inventar-arxitektura.md#1-faza-topilmalari)

2-faza: [BL-01…BL-15, DB-01…DB-09, API-01…API-12](toliq-audit/02-backend-baza-api-biznes.md#2-faza-topilmalari) — High: BL-01; Medium: BL-02…BL-06, DB-02, API-01, API-02.

3-faza: [WEB-01…WEB-16](toliq-audit/03-veb.md#3-faza-topilmalari) — Critical/High yo'q; Medium: WEB-01…WEB-05; Low: WEB-06…WEB-13; Info: WEB-14…WEB-16.

4-faza: [MOB-01…MOB-15](toliq-audit/04-flutter.md#4-faza-topilmalari) — Critical/High yo'q; Medium: MOB-01…MOB-03; Low: MOB-04…MOB-10, MOB-14; Info: MOB-11…MOB-13, MOB-15.

5-faza: [SEC-01…SEC-10, PERF-01…PERF-05, QA-01…QA-05, OPS-01…OPS-09, CQ-01…CQ-05](toliq-audit/05-xavfsizlik-perf-test-devops-sifat.md#5-faza-topilmalari) — High: SEC-01, OPS-01; Medium: SEC-03, SEC-06, PERF-01…PERF-03, QA-01…QA-03, QA-05, OPS-02…OPS-05, CQ-01; Low 13; Info 5.

## 18. Readiness Scores
_6-faza._

## 19. Critical Risks
_6-faza._ Hozircha aniqlangan: INV-01 (commit/remote yo'q), ARX-01 (formula takrori), ARX-02 (to'liq yuklash).

2-fazadan (yangi Critical yo'q):
- **BL-01 (High):** davr bo'yicha foyda/sof foyda va kassa ko'rsatkichlari backendda yo'q yoki klientda qayta hisoblanadi; veb va telefon turli raqam ko'rsatishi mumkin (BL-02, BL-03, BL-09 allaqachon farq).
- Medium (kuzatishda): BL-04 (xodim `is_legacy` orqali OwnerOnly'ni chetlab o'tadi), BL-05 (`type` validatsiyasiz → nasiya naqd bo'lib yoziladi), BL-06 (tannarx yozuvi atomik emas), DB-02 (salon o'chsa tarix CASCADE), API-01/02 (filtrlarda 500).

3-fazadan (yangi Critical/High yo'q):
- BL-01 vebda tasdiqlandi: kassa va foyda to'liq klientda, `/reports/cash` ishlatilmaydi (WEB-01).
- Medium (kuzatishda): WEB-02 (bekor qilingan to'lov/sotuv vebda ko'rinmaydi — javobgarlik), WEB-03 (tannarx 2× yozilishi mumkin), WEB-04 (tokenlar `localStorage` da, CSP yo'q — deploydan oldin), WEB-05 (veb moliyaviy yadrosida test yo'q). BL-04 ga vebda UI yo'li yo'q.

4-fazadan (yangi Critical/High yo'q):
- BL-01 mobilda ham tasdiqlandi: kassa/foyda telefonda, `summary` va `/reports/*` ishlatilmaydi; legacy tufayli mobil ichida ham nomuvofiqlik (MOB-01).
- Medium (kuzatishda): MOB-01 (qarz plitkalari legacy bo'yicha nomuvofiq), MOB-02 (bekor qilingan sotuv/to'lov ko'rinmaydi, sabab so'ralmaydi — WEB-02 bilan birga), MOB-03 (chiqishda xotira holati/eslatmalar qoladi — bitta telefonda boshqa salon ma'lumoti ko'rinishi mumkin). Relizdan oldin: MOB-04 (`allowBackup`), MOB-09 (`WEB_URL` tekshiruvi).

5-fazadan (Critical yo'q, 2 ta yangi High):
- **SEC-01 (High):** egasi va xodim uchun yagona omil — 4 xonali PIN; lockout bilan ham oddiy PIN'lar birinchi soatda, tasodifiy PIN bir yilda ≈55 % ehtimol bilan topiladi. Butun moliyaviy daftar va mijozlar pasportiga kirish shu omilga bog'liq.
- **OPS-01 (High):** uchta zid deploy yo'li va ikki zaxira tizimi — noto'g'ri yo'l zaxirasiz migratsiya yoki ikki jarayonga olib keladi.
- Deploydan oldin (Medium): OPS-02 (deploy skriptlari git'da emas), OPS-03 (RPO 24 soat, tashqi nusxa ixtiyoriy, tiklash sinalmagan), OPS-04 (monitoring yo'q), SEC-03 (CSP), SEC-06 (PII/zaxira shifrsiz), QA-02/QA-03 (CI va testlanmagan ma'lum buglar).

## 20. Prioritized Roadmap
_6-faza._
