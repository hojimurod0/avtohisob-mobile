# Mobil ↔ Veb ↔ Backend: biznes qoidalari bir xilmi (2026-12-10)

Faqat o'qib tekshirildi: kod o'zgartirilmadi, commit qilinmadi. Ishchi papkalar qanday bo'lsa, shunday ko'rildi
(vebdagi yangi foyda hisoboti va backenddagi `GET /reports/profit` hali commit qilinmagan, mobil mashinalar ro'yxati ham).
Qoida: biznes qoidasida veb namuna, mobil unga mos bo'lishi kerak; ikkalasi backendga mos bo'lishi kerak.

## 1. Qisqa xulosa

Hisob-kitobning asosi (nasiya jadvali, qarz, kechikish, to'lov taqsimoti, tannarx va foyda formulasi, ruxsatlar)
uchala joyda **bir xil**. Farqlar asosan mobil hisobot ekranida, telefon maydonida va bir nechta forma qoidasida.

**Farqlar soni: 10 ta — muhim 2, o'rta 2, mayda 6.** Bundan tashqari 6 ta nazariy farq bor: ular hozirgi ekranlar
orqali yuz bermaydi, shuning uchun sanalmadi (5-bo'lim).

| ID | Daraja | Qisqacha | Backend bo'yicha kim to'g'ri |
|---|---|---|---|
| MV-01 | **muhim** | Mobil telefon maydoni "99 8.." bilan boshlanadigan raqamni buzadi | Veb |
| MV-02 | **muhim** | Mobil "Hisobot": avvalgi (legacy) sotuvlar tushum va "Ko'chadagi pul"dan chiqib qoladi, "Kechikkan"da esa bor | Veb |
| MV-03 | o'rta | "Oyma-oy foyda" diagrammasi: vebda sof foyda, mobilda umumiy xarajatsiz foyda | Veb (server `net_profit`) |
| MV-04 | o'rta | Mobil xaridor va sotuvchi telefonini majburiy qiladi, veb va backend — ixtiyoriy | Veb |
| MV-05 | mayda | Mashina yili: veb 1980 dan, mobil va backend 1950 dan | Mobil |
| MV-06 | mayda | Mobil "bugun" telefon soati bo'yicha, Toshkent vaqti emas | Veb |
| MV-07 | mayda | Veb "shu oy qoldi" kechikkan bo'lakni ham qo'shadi, backend qo'shmaydi | Backend |
| MV-08 | mayda | Mobil SMS matnlarida davlat raqami yo'q, kvitansiyada to'liq ism | Veb |
| MV-09 | mayda | Sotuvni bekor qilish sababi mobilda so'ralmaydi | Veb |
| MV-10 | mayda | Bekor qilingan to'lov: mobilda biroz ko'rinadi, keyin yo'qoladi; vebda umuman ko'rinmaydi | Backend saqlaydi, ikkalasi ham to'liq emas |

## 2. Farqlar batafsil

### MV-01 — muhim. Mobil telefon maydoni "+998 99 8.." raqamlarini buzadi

- **Nima farq qiladi.** Mobilning telefon maydoni (`UzPhoneInputFormatter`) raqamlardan "998" ni ikki marta olib tashlaydi:
  avval `while` ichida, keyin yana bir `if` bilan. Natijada mahalliy qismi "998" bilan boshlanadigan raqam
  (operator kodi 99, keyingi raqam 8) 7-raqam yozilganda kesilib qoladi. Vebda bunday muammo yo'q (`phoneDigits`
  "998" ni faqat 9 tadan uzun bo'lsa olib tashlaydi). Backend bu raqamni qabul qiladi (`^(\+998\d{9})?$`).
- **Misol (yozishni Node'da aynan shu qoida bilan takrorladim).** Mijoz raqami `+998 99 812 34 56`:
  - mobilda harf-ba-harf: `+998 99 812 3` → 7-raqamda `+998 12 34` → oxiri `+998 12 345 6`; to'liq raqam kiritib bo'lmaydi,
    nusxa qo'yilsa ham `+998 12 345 6` bo'ladi;
  - vebda: `+998998123456` sifatida saqlanadi.
  Mobilda xaridor telefoni majburiy (MV-04), shuning uchun bunday mijozga mobilda sotish uchun boshqa raqam yozishga
  majbur bo'linadi. Xuddi shu maydon sotuvchi telefoni, xodim telefoni (xodim shu raqam bilan kiradi) va profil
  sozlamalarida ham ishlatiladi.
- **To'g'ri:** veb (backend raqamni qabul qiladi).
- **Tavsiya.** `input_formatters.dart` dagi ikkinchi `if (digits.startsWith('998'))` ni olib tashlash yoki "998" ni
  faqat raqamlar 9 tadan ko'p bo'lsa olib tashlash (vebdagi `phoneDigits` va mobildagi `UzLocalPhoneInputFormatter` kabi).
  `cleanPhoneDigits` va `apiPhone` ham "998" ni shartsiz olib tashlaydi — bir xil qoidaga keltirish va
  `+998 99 812 34 56` uchun test qo'shish.
- **Joylar:** `lib/core/widgets/input_formatters.dart:48-53`, `lib/core/widgets/kit_inputs.dart:90`,
  `lib/core/utils/format.dart:76-84`, `lib/core/network/json_parsers.dart:123-127`;
  veb `frontend/src/lib/format.ts:33-37`; backend `backend/src/modules/sales/dto/create-sale.dto.ts:70`.

### MV-02 — muhim. Mobil "Hisobot" ekranida avvalgi (legacy) sotuvlar hisobga olinmaydi

Oldingi auditlarda MOB-01 / BL-09 sifatida yozilgan, hozirgi kodda **tuzatilmagan**.

- **Nima farq qiladi.** Mobil `buildReportsSummary` naqd va nasiya ro'yxatidan `isLegacy` sotuvlarni olib tashlaydi.
  Shu sababli "Bugun tushdi", "Shu oy tushdi", "Jami tushgan" va "Ko'chadagi pul" avvalgi mashinalarsiz chiqadi.
  "Kechikkan" esa boshqa manbadan (barcha sotuvlar, avvalgilar bilan) olinadi. Veb (`ReportAllPage`, `NasiyaReportPage`,
  `IncomePage`) va backend (`/reports/cash` → `street_money`, `today.collected`; `/reports/profit` → `cash`)
  avvalgi sotuvlarni qo'shadi. Avvalgilar faqat **foydadan** chiqariladi — bu uchala joyda bir xil.
- **Misol.** Avvalgi nasiya: narx 10 000, boshlang'ich 2 000, 8 oy × 1 000 (2026-03-10 dan), 5 oy "to'landi" deb kiritilgan.
  Bugun (2026-12-10) qarz 3 000, hammasi kechikkan. Mijoz bugun 1 000 to'ladi.

  | Ko'rsatkich | Veb | Backend | Mobil |
  |---|---|---|---|
  | Bugun tushdi | 1 000 | 1 000 (`today.collected`) | **0** |
  | Shu oy tushdi | 1 000 | 1 000 | **0** |
  | Ko'chadagi pul | 2 000 | 2 000 (`street_money`) | **0** |
  | Kechikkan | 2 000 | 2 000 | 2 000 |

  Mobilning o'zida ham ziddiyat: "Kechikkan" (2 000) "Ko'chadagi pul"dan (0) katta. Mobil "Mijozlar" ekranidagi jami
  qarz esa avvalgilarni qo'shadi (`clients_screen.dart:76`) — bir ilovada ikki xil "qarz". Ishni boshlagan diler odatda
  avvalgi mashinalarni ko'p kiritadi, shuning uchun farq katta bo'lishi mumkin.
- **To'g'ri:** veb va backend.
- **Tavsiya.** `reports_summary.dart` da `!x.isLegacy` shartlarini tushum va qoldiqdan olib tashlash; naqd/nasiyani
  `isCashLike` bilan ajratish; naqd tushumni sotuv narxi emas, to'lovlardan olish (vebdagi `ReportAllPage` kabi).
  Yoki egasi uchun tushum raqamlarini vebdagidek `GET /reports/profit` dan olish. Avvalgi sotuvli test qo'shish.
- **Joylar:** `lib/features/reports/domain/logic/reports_summary.dart:50-57,62-66`,
  `lib/features/reports/presentation/screens/avtohisob_screen.dart:29-36`,
  `lib/features/sales/presentation/bloc/sales_bloc.dart:60,88`; veb `frontend/src/pages/ReportAllPage.tsx:34-71`,
  `frontend/src/pages/NasiyaReportPage.tsx:56-66`; backend `backend/src/modules/reports/reports.service.ts:53-58,93`,
  `backend/src/modules/reports/profit-report.ts:7,184-198`.

### MV-03 — o'rta. "Oyma-oy foyda" diagrammasi: veb — sof foyda, mobil — umumiy xarajatsiz

Yangi topilma.

- **Nima farq qiladi.** Veb diagrammasi har oy uchun serverning `net_profit` qiymatini chizadi (sotuv foydasi minus
  shu oydagi umumiy xarajatlar). Mobil diagrammasi `monthlyProfit` → `summarizeProfit(...).profit` ni chizadi — bu umumiy
  xarajatlar ayrilmagan foyda. Mobildagi davr kartasi esa sof foydani ko'rsatadi (`profit - overhead`), ya'ni mobilning
  o'zida karta va ustun bir oy uchun boshqa raqam beradi.
- **Misol.** Noyabr: A mashina 12 000 ga sotildi, tannarx 10 000 (olingan 9 500 + ta'mir 500) → 2 000; B mashina 8 000,
  tannarx 7 500 → 500. Noyabr ijarasi (umumiy xarajat) 800.
  - Veb: karta "Foyda 1 700", noyabr ustuni **+1 700**.
  - Mobil: karta "Foyda 1 700", noyabr ustuni **+2 500**.
- **To'g'ri:** veb (backend `profit-report.ts` `net_profit = gross_profit − overheads`).
- **Tavsiya.** Mobilda har oy ustuniga `overheadFor(oy, overheads)` ni ayirish (veb bilan bir xil sof foyda).
- **Joylar:** `lib/features/costs/domain/logic/costs.dart:242-254`, `lib/features/costs/presentation/screens/profit_screen.dart:89-91,148-153`,
  `lib/features/costs/presentation/screens/profit_widgets.dart:74`; veb `frontend/src/pages/ProfitPage.tsx:118-137`;
  backend `backend/src/modules/reports/profit-report.ts:247-254`.

### MV-04 — o'rta. Mobil telefonni majburiy qiladi, veb va backend — yo'q

Yangi topilma.

- **Nima farq qiladi.**
  - Sotuv: mobil xaridor telefonisiz keyingi qadamga o'tkazmaydi ("Mijozning telefon raqamini kiriting").
    Veb telefonni faqat kiritilgan bo'lsa tekshiradi. Backend `buyer_phone` ixtiyoriy.
  - Mashina formasi: mobil sotuvchi ("kimdan olindi") telefonisiz saqlamaydi ("Kimdan olinganining telefon raqamini
    kiriting"). Veb va backend `seller_phone` ixtiyoriy.
- **Misol.** Vebda "Cobalt 2021" sotuvchi telefonisiz qo'shilgan. Mobilda egasi shu mashinaning narxini 9 500 dan 9 300 ga
  o'zgartirmoqchi — saqlash tugmasi telefon so'raydi, telefon bo'lmasa narxni o'zgartirib bo'lmaydi. Xuddi shunday,
  vebda telefonsiz sotish mumkin, mobilda — yo'q.
- **To'g'ri:** veb (backendda ixtiyoriy). Agar egasi telefonni majburiy qilmoqchi bo'lsa, vebni ham, backendni ham
  o'zgartirish kerak — bu mahsulot qarori.
- **Tavsiya.** Mobilda telefonni ixtiyoriy qilish va faqat kiritilgan bo'lsa 9 raqamni tekshirish (veb kabi).
- **Joylar:** `lib/features/sales/presentation/bloc/sell_cubit.dart:260-264,280-285`,
  `lib/features/sales/presentation/screens/sell_screen.dart:219-226`, `lib/features/sales/presentation/screens/sell_form_cards.dart:183-191`,
  `lib/features/cars/presentation/screens/car_form_screen.dart:190-204`; veb `frontend/src/lib/sellValidation.ts:55`,
  `frontend/src/pages/CarFormPage.tsx:79`; backend `create-sale.dto.ts:68-74`, `backend/src/modules/cars/dto/create-car.dto.ts:65-69`.

### MV-05 — mayda. Mashina yili chegarasi farq qiladi

- **Nima farq qiladi.** Veb yilni 1980 dan qabul qiladi; mobil va backend 1950 dan.
- **Misol.** Mobilda "GAZ-24, 1975" qo'shildi (backend qabul qildi). Vebda shu mashinani tahrirlab narxini o'zgartirish
  mumkin emas: "Yil 1980 dan 2027 gacha bo'lishi kerak".
- **To'g'ri:** mobil (backend 1950).
- **Tavsiya.** Vebda chegarani 1950 qilish (`CarFormPage.tsx`, `LegacyFormPage.tsx` ham tekshirilsin).
- **Joylar:** `frontend/src/pages/CarFormPage.tsx:84`; mobil `lib/features/cars/domain/logic/car_validation.dart:33-36`;
  backend `create-car.dto.ts:23-31`.

### MV-06 — mayda. Mobil "bugun" telefon soatidan olinadi

Oldingi C-1 / BL-08 / MOB-05, **tuzatilmagan**.

- **Nima farq qiladi.** Veb va backend "bugun"ni Toshkent vaqti bilan oladi. Mobil `DateTime.now()` dan, ya'ni telefon
  qaysi vaqt zonasida bo'lsa, o'sha bo'yicha. Kechikish, "bugun to'lov kuni", "bugun tushdi", sana tekshiruvlari shunga bog'liq.
- **Misol.** Telefon Moskva vaqtida (UTC+3). Toshkentda 2026-12-10 soat 00:30, telefonda hali 9-dekabr 22:30.
  9-dekabrdagi to'lanmagan oy: vebda "1 kun kechikdi", mobilda "Bugun to'lov kuni". Shu soatlarda mobilda
  10-dekabr sanasi bilan to'lov kiritilsa "To'lov sanasi kelajakda" xatosi chiqadi.
- **To'g'ri:** veb va backend.
- **Tavsiya.** `today()` ni `Asia/Tashkent` bo'yicha hisoblash (`timezone` paketi ilovada allaqachon bor,
  `local_reminder_scheduler.dart:37`). `summarizeSale` va `insights.dart` dagi `DateTime.now()` ham.
- **Joylar:** `lib/core/utils/dates.dart:5`, `lib/features/sales/domain/logic/installment.dart:110`,
  `lib/features/sales/domain/logic/insights.dart:11,17`, `lib/features/sales/domain/usecases/sales_usecases.dart:76,198`;
  veb `frontend/src/lib/dates.ts:8-16`; backend `backend/src/common/helpers/tashkent-date.helper.ts:5-17`.

### MV-07 — mayda. Veb "shu oy qoldi" kechikkan bo'lakni ikki joyda sanaydi

Oldingi BL-02, vebda **tuzatilmagan**.

- **Nima farq qiladi.** Backend `this_month.left` ga shu oyning kechikkan bo'lagini qo'shmaydi (u faqat "Kechikkan"da).
  Veb `computeCash` uni ham "qoldi"ga, ham "Kechikkan"ga qo'shadi. Mobilda bu ko'rsatkich yo'q.
- **Misol.** Dekabr: A oyi 05-dekabr 1 000 (to'lanmagan, kechikkan), B oyi 20-dekabr 1 000 (to'lanmagan).
  Veb nasiya hisobotida dekabr "qoldi" 2 000, "Kechikkan" 1 000. Backend: `this_month.left` 1 000, `overdue` 1 000.
- **To'g'ri:** backend (izohda shu qoida yozilgan). Hozir hech bir ekran `/reports/cash` ni ishlatmaydi, shuning uchun ta'siri kichik.
- **Tavsiya.** `kassa.ts:136` da `item.state !== 'overdue'` sharti (backenddagi kabi) yoki qoidani hujjatlab, backendni vebga moslash.
- **Joylar:** `frontend/src/lib/kassa.ts:132-137`; backend `backend/src/modules/reports/reports.service.ts:104-109`.

### MV-08 — mayda. SMS matnlari farq qiladi

Eslatma matnidagi davlat raqami 2026-12-02 yakuniy testda qayd etilgan, **tuzatilmagan**.

- **Nima farq qiladi.** Veb eslatma va kvitansiyada mashinani `Model (01 A 123 BC)` deb yozadi; mobil faqat modelni yozadi.
  Kvitansiyada veb mijozning faqat ismini yozadi ("Hurmatli Ali!"), mobil to'liq ismini ("Hurmatli Ali Valiyev!").
- **Misol.** Bir mijozda ikkita Cobalt bo'lsa, mobil SMSda qaysi mashina ekani ko'rinmaydi.
- **To'g'ri:** veb (namuna).
- **Tavsiya.** Mobilda `carModel` o'rniga model + raqam berish, kvitansiyada `_firstName`.
- **Joylar:** `lib/features/sales/domain/logic/sms_templates.dart:139-163,173-181`, `lib/features/sales/presentation/screens/contract_screen.dart:121`,
  `lib/features/clients/presentation/screens/debtors_list.dart:241`; veb `frontend/src/lib/texts.ts:9-13,35-51,61-63`.

### MV-09 — mayda. Sotuvni bekor qilish sababi mobilda so'ralmaydi

Oldingi MOB-02 ning bir qismi, **tuzatilmagan**.

- **Nima farq qiladi.** Veb sababni so'raydi (kamida 3 belgi) va backendga yuboradi. Mobil har doim "Sotuv bekor qilindi" yuboradi.
- **Misol.** Egasi mobilda sotuvni "mijoz qaytardi" sababli bekor qildi — jurnalda faqat "Sotuv bekor qilindi" qoladi.
- **To'g'ri:** veb.
- **Tavsiya.** Mobil tasdiq oynasiga sabab maydonini qo'shish (to'lovni bekor qilishdagi kabi).
- **Joylar:** `lib/features/sales/data/repositories/remote_sales_repository.dart:324-325`,
  `lib/features/sales/presentation/screens/contract_screen.dart:78-85`; veb `frontend/src/components/ContractDialogs.tsx:66-99`.

### MV-10 — mayda. Bekor qilingan to'lovlar har xil ko'rinadi

Oldingi WEB-02 / MOB-02, **tuzatilmagan**.

- **Nima farq qiladi.** Backend bekor qilingan to'lovni saqlaydi, lekin `GET /payments` ularni bermaydi.
  Veb shartnomada bekor qilingan to'lov uchun ko'rinish tayyor, lekin ma'lumot `GET /payments` dan kelgani uchun
  ular hech qachon chiqmaydi. Mobil bekor qilgandan keyin shartnomani `GET /sales/:id/payments` bilan qayta o'qiydi —
  bekor qilingan to'lov chizilgan holda ko'rinadi, keyingi to'liq yuklashda (ilova qayta ochilganda) yo'qoladi.
- **Misol.** 1 000 lik to'lov bekor qilindi: mobilda bir muddat "+1 000 — Bekor qilingan" ko'rinadi, keyin yo'qoladi;
  vebda hech qachon ko'rinmaydi. Qarz raqamlari ikkalasida bir xil.
- **To'g'ri:** qarz bo'yicha ikkalasi to'g'ri; tarixni ko'rsatishda ikkalasi ham to'liq emas.
- **Tavsiya.** Bitta qoida tanlash: shartnoma sahifasida `GET /sales/:id/payments` (bekor qilinganlari bilan) ishlatish
  va ikkalasida ham ko'rsatish.
- **Joylar:** `frontend/src/api/remote.ts:85-93`, `frontend/src/pages/ContractPage.tsx:146-158`;
  `lib/features/sales/data/repositories/remote_sales_repository.dart:122-140`; backend `backend/src/modules/payments/payments-format.ts:48-55`.

## 3. Bir xil deb topilgan joylar

**1. Nasiya rejasi.** Oylik = `floor(qoldiq / oylar)`, oxirgi oy = qoldiq − oylik × (oylar − 1), uchala joyda bir xil
(`sale-summary.service.ts:45-95`, `installment.ts:16-25`, `installment.dart:27-56` — dollarda). Masalan: narx 10 000,
boshlang'ich 2 000, 7 oy → 6 × 1 142 va oxirgisi 1 148; veb, mobil va backend bir xil. Birinchi to'lov sanasi berilmasa —
sotuvdan 1 oy keyin; har oy `birinchi sana + (n−1) oy`, oy oxiriga qisish bilan (31-yanvar → 28/29-fevral)
(`tashkent-date.helper.ts:77-111`, `dates.ts:39-44`, `dates.dart:7-11`). Bunda BL-10 xususiyati (31-sanadagi sotuvda
keyingi oylar 28-sanada) uchala joyda bir xil. Qo'lda kiritilgan jadval ishlatilishi va shartnoma jami (`boshlang'ich +
oylar yig'indisi`) server ma'lumotida bir xil (avvalgi sotuvda ham `months = jadval uzunligi`, `sales-legacy.ts`).
Sotish formasidagi standart birinchi sana — sotuvdan 1 oy keyin (`SellPage.tsx:60`, `sell_cubit.dart:75`).

**2. Shartnoma hisobi.** To'langan/qoldiq (bekor qilinmaganlar, `contract_amount ?? amount`, turi bo'yicha), boshlang'ich
to'lov kamomadi (avval keyingi boshlang'ich, keyin oylik to'lovlar yopadi), oy holatlari (to'landi / kechikdi / qisman /
kutilmoqda), kechikkan summa, kechikish kunlari (birinchi kechikkan sanadan), "yopilgan = qoldiq 0" — uchala joyda bir xil
(`sale-summary.service.ts:123-277`, `sale-summary.calc.ts:55-75`, `installment.ts:89-153`, `installment.dart:109-195`).
Server sanalari mobilda mahalliy kun sifatida o'qiladi (`json_parsers.dart:86-107`), shuning uchun sana solishtirish to'g'ri.
"Bugun to'lov kuni" ro'yxati amalda bir xil (farq faqat nazariy, N-2). Faqat "bugun" manbai farq qiladi (MV-06).

**3. To'lov.** Taqsimot tartibi (avval boshlang'ich to'lov kamomadi, keyin oylar ketma-ket), "Kechikkan N-oy to'lovi"
yozuvlari, "qisman" belgisi — bir xil (`sale-summary.service.ts:282-341`, `installment.ts:163-182`, `installment.dart:211-254`).
Tekshiruvlar: summa > 0 va ≤ qoldiq, sana sotuvdan oldin emas va kelajakda emas — veb `ReceivePayment.tsx:31-32`,
mobil `sales_usecases.dart:188-198`, backend `payments-create.ts:42-47,102-107`, `payments-format.ts:15-45`.
Avvalgi sotuvda "2023-01-01 dan oldin emas" sharti klientlarda alohida yo'q, lekin sotuv sanasi o'zi ≥ 2023-01-01
bo'lgani uchun natija bir xil. Yangi to'lov hamma joyda "oylik to'lov" (INSTALLMENT) bo'ladi. Ikkalasi `Idempotency-Key` yuboradi.

**4. Naqd / nasiya ajratish.** Veb `isCashLike` = `type cash` yoki `months ≤ 0` (`legacy.ts:12`), mobil `!isPlan || months < 1`
(`sale.dart:97`), backend `type = 'CASH' OR months <= 0` (`profit-report.ts:187`) — bir xil. Mobil hisobot ekrani `isPlan`
bilan ajratadi, lekin nasiya sotuvida `months ≥ 1` majburiy bo'lgani uchun natija bir xil. Avvalgi sotuvlar foydaga
kirmasligi — uchala joyda bir xil.

**5. Tannarx va foyda.** "Mashina olingan narxi" sarlavhasi `trim` + kichik harf bilan solishtiriladi (`staff-access.helper.ts:53-60`,
`costs.ts:9`, `costs.dart:19`). Tannarx = olingan narx + mashina xarajatlari; foyda = sotuv narxi − tannarx; olingan narxi
yo'q (≤ 0) bo'lsa foyda hisoblanmaydi va "noma'lum" bo'ladi; sof foyda = sotuv foydasi − davrdagi umumiy xarajatlar;
davr sotuv sanasi bo'yicha, umumiy xarajat o'z sanasi bo'yicha; bekor qilingan va avvalgi sotuvlar foydada yo'q —
backend `profit-report.ts`, veb `costs.ts` + `profitReport.ts` (zaxira hisob), mobil `costs.dart` bir xil.
Xarajatlar yuklanmaganda ikkala klient serverning `cost_total` ini ishlatadi, shuning uchun oldingi C-2 farqi **tuzatilgan**.
Foyda kartasi (sotildi = tannarxi ma'lum sotuvlar narxi, sanoq = ma'lum sotuvlar, xarajatlar = mashina + umumiy) ikkalasida bir xil.
Farq: veb raqamlarni serverdan (`GET /reports/profit`) oladi, mobil o'zi hisoblaydi; qoidalar bir xil, faqat diagramma farq qiladi (MV-03).

**6. Kassa va nasiya hisobotlari.** Veb sahifalari backend qoidasiga mos: tushum to'lov sanasi bo'yicha, avvalgilar bilan,
bekor qilinganlarsiz (`ReportAllPage.tsx`, `IncomePage.tsx`, `NasiyaReportPage.tsx`). "Kechikkan" summa va mijozlar soni
uchala joyda bir xil. Farqlar — MV-02 (mobil) va MV-07 (veb).

**7. Egasi / xodim ruxsatlari.** Backend `@OwnerOnly()`: mashina va xarajatni o'chirish, to'lovni va sotuvni bekor qilish,
avvalgi sotuv, hisobotlar (`cash`, `today-payments`, `month`, `profit`), umumiy xarajatlar, sozlamalar, xodimlar.
Ikkala UI ham shularni xodimdan yashiradi: menyu (veb `Layout.tsx:32-33` va `App.tsx:48`, mobil `home_shell.dart:74-158`),
mashina o'chirish (veb `CarsPage.tsx:97`, `CarDetailPage.tsx:155`; mobil `cars_screen.dart:178,191`, `car_detail_screen.dart:146`),
xarajat o'chirish (`CarCosts.tsx:89`, `car_costs_card.dart:57`), sotuv va to'lovni bekor qilish (`ContractPage.tsx:160,228`;
`contract_screen.dart:145`, `contract_money.dart:385`), sozlamalar va xodimlar (`SettingsPage.tsx:100,113`; `profile_screen.dart:126-127`).
To'lovni bekor qilish faqat oylik to'lovda — backend (`payments.service.ts:141-145`), veb, mobil (`payment.dart:64`) bir xil.
v3 qarori (xodim mashinaning olingan narxi, tannarxi va foydasini ko'radi; olingan narxni faqat hali kiritilmagan bo'lsa qo'yadi)
ikkalasida bir xil (`CarCosts.tsx:39-41`, `CarFormPage.tsx:63`, `SellPage.tsx:46`; `car_costs_card.dart:59`,
`car_form_screen.dart:360-370`, `sell_form_cards.dart:56`). Sotilgan mashinani o'chirishni backend rad etadi, ikkala UI tugmani faqat
ombordagi mashinada ko'rsatadi.

**8. Validatsiya.** Davlat raqami qoidasi (hudud kodlari, `01 A 123 BC` / `01 123 ABC`, "Raqamsiz" va "Tranzit", noyob
"RAQAMSIZxxxxxx", ombordagi takroriy raqam) veb `plate.ts` va mobil `car_validation.dart` da aynan bir xil; backend faqat
≤ 16 belgi va omborda takrorlanmaslikni tekshiradi. Pasport/ID raqami (`AA1234567`) va JShShIR (14 raqam, 1–6 bilan boshlanadi)
uchala joyda bir xil (`format.helper.ts:266-294`, `passport.ts:40-53`, `passport_validation.dart:9-23`). Sotuv: xaridor ismi
kamida 3 harf (ikkala klient; backend 2–80), narx > 0, sana kelajakda emas, boshlang'ich < narx, muddat 1–120 oy,
birinchi to'lov sotuvdan keyin va 3 oy ichida — veb `sellValidation.ts:51-72` va mobil `sales_usecases.dart:74-89` bir xil.
Pul summasi butun dollar, yuqori chegara (1 000 000 000) faqat backendda — ikkala klient ham serverning xabarini ko'rsatadi.
Farqlar — MV-01, MV-04, MV-05.

**9. Holatlar va matnlar.** Bekor qilingan sotuvlar ikkala klientda ham yashiriladi; "Yopilgan", "N kun kechikdi",
"Naqd to'langan", oy holatlari ("To'landi", "Kechikdi", "Kutilmoqda") mazmunan bir xil. Eslatma matnining tuzilishi
(salon, kechikish, keyingi to'lov, qoldiq, havola) bir xil (`texts.ts:35-51`, `sms_templates.dart:139-163`).
Farqlar — MV-08, MV-09, MV-10.

## 4. Oldingi topilmalar holati (hozirgi kod bo'yicha)

| Oldingi ID | Holat |
|---|---|
| C-2 (foyda "ma'lum" sharti, yuklanmagan xarajatlar) | Tuzatilgan — ikkala klient `cost_total` ishlatadi |
| S-4 / S-10 / S-11 (xodim tannarxni ko'radi, v3) | Veb va mobilda bir xil amalga oshirilgan |
| MOB-01 / BL-09 (mobil hisobotda avvalgilar) | Ochiq → MV-02 |
| C-1 / BL-08 / MOB-05 (mobil "bugun") | Ochiq → MV-06 |
| BL-02 (shu oy qoldi) | Vebda ochiq → MV-07 |
| WEB-02 / MOB-02 (bekor qilinganlar ko'rinishi, sabab) | Ochiq → MV-09, MV-10 |
| Mobil eslatmada davlat raqami yo'q (2026-12-02) | Ochiq → MV-08 |
| BL-12 (kamomad `is_overdue` uch xil) | Vebda qolgan, lekin hozir yuz bermaydi → N-1 |
| BL-11 / Q-1 (mobil `UZS` yaxlitlash kodi) | Qolgan, amalda ta'sirsiz → N-3 |

## 5. Nazariy farqlar (hozirgi ekranlar orqali yuz bermaydi, sanalmadi)

- **N-1.** To'lov taqsimotida boshlang'ich to'lov kamomadi vebda doim "kechikkan" (qizil) belgilanadi; backend va mobil —
  faqat sotuv kunidan keyin (`installment.ts:170`; `sale-summary.service.ts:315`; `installment.dart:151,225`).
  Kamomad faqat `actual_down_payment < down_payment` bo'lsa paydo bo'ladi, ikkala klient esa doim `actual = down` yuboradi
  (`remote.ts:260`, `sale_dto.dart:241`), avvalgi sotuvda ham shunday.
- **N-2.** Mobil "bugun to'lov kuni" ro'yxati kechikkan kamomadi bor sotuvni ham qo'shadi, veb qo'shmaydi
  (`insights.dart:10-13`; `store/app.tsx:332-335`). Sabab N-1 dagi bilan bir xil — hozir yuz bermaydi.
- **N-3.** Mobil `calculatePlan` standart valyutasi `'UZS'`: oyiga ≥ 1 000 000 bo'lsa oldindan ko'rinishda oylikni 1 000 ga
  yaxlitlaydi; saqlashda server o'z hisobini yozadi (`installment.dart:41-46`, `sell_cubit.dart:35,78`). Dollarda amalda uchramaydi.
- **N-4.** Mobil qo'lda kiritilgan jadvalni faqat uzunligi `months` ga teng bo'lsa ishlatadi; veb va backend — har doim
  (`sale.dart:91`). Server ma'lumotida ular doim teng; farq faqat eski `[[JADVAL]]` izohli yozuvlarda bo'lishi mumkin.
- **N-5.** Mobil mashina narxi chegarasi 100 000 000 000 (eski "so'm" izohi), backend 1 000 000 000, vebda chegara yo'q
  (`car_validation.dart:15`; `money.decorator.ts:5`). Ikkala klientda ham server bir xil xato beradi.
- **N-6.** Naqd sotuv: veb qarz qolsa "Qarz bor" deydi, mobil doim "Naqd to'langan ✓" (`installment.ts:186`; `clients_list.dart:134-136`).
  Naqd sotuv to'lovini bekor qilib bo'lmaydi (`CANNOT_VOID_INITIAL_PAYMENT`), shuning uchun qarz qolmaydi.

## 6. Backend sessiyasi uchun eslatma (klientlar bir xil, backend boshqacha)

- Oddiy sotuvda birinchi to'lov sanasi: ikkala klient "sotuvdan keyin va 3 oy ichida" talab qiladi; backend sotuv kunining
  o'zini ham qabul qiladi va yuqori chegara qo'ymaydi (`sales-create.ts:93-100`; avvalgi sotuvda esa klientlar bilan bir xil,
  `sales-create.ts:41-64`). Faqat API orqali farq qiladi.
- BL-04 hali ochiq: `POST /sales` `is_legacy` ni qabul qiladi (`create-sale.dto.ts:168`, `sales-create.ts:115`), xodim ham yuborishi mumkin.
- `/reports/cash` `today.collected` `amount` ni yig'adi, `/reports/profit` esa `COALESCE(contract_amount, amount)` ni
  (`reports.service.ts:54-58`; `profit-report.ts:188`). Hozir `contract_amount` bo'sh, klientlar `/reports/cash` ni ishlatmaydi.

## 7. Qanday tekshirildi va nima tekshirilmadi

- O'qildi: backend `sale-summary.service.ts`, `sale-summary.calc.ts`, `tashkent-date.helper.ts`, `staff-access.helper.ts`,
  `sales-schedule.ts`, `sales-create.ts`, `sales-legacy.ts` (qisman), `sales-format.ts`, `payments-create.ts`, `payments-format.ts`,
  `payments.service.ts` (void), `reports.service.ts`, `profit-report.ts`, `cars-format.ts`, DTO'lar, `@OwnerOnly` ro'yxati;
  veb `lib/{installment,dates,costs,legacy,kassa,profitReport,plate,format,passport,sellValidation,texts}.ts`, `api/mappers.ts`,
  `api/remote.ts` (yuklash, sotuv), `store/app.tsx`, sahifalar (`ProfitPage`, `NasiyaReportPage`, `IncomePage`, `ReportAllPage`,
  `CarFormPage`, `SellPage`, `ReceivePayment`, `ContractDialogs`, ruxsat joylari); mobil `dates.dart`, `installment.dart`,
  `sale.dart`, `sale_dto.dart`, `insights.dart`, `sales_bloc.dart`, `sales_usecases.dart`, `sell_cubit.dart`, `costs.dart`,
  `profit_cubit.dart`, profit ekranlari, `reports_summary.dart`, `avtohisob_screen.dart`, `car_validation.dart`,
  `car_form_screen.dart`, `passport_validation.dart`, `input_formatters.dart`, `sms_templates.dart`, ruxsat joylari.
- Ishga tushirildi: faqat MV-01 uchun telefon maydoni qoidasini Node'da takrorlash (natija 2-bo'limda).
- Ishga tushirilmadi: `flutter test`, veb testlari, brauzer, backend so'rovlari. Raqamli misollar kod qoidalari bo'yicha qo'lda hisoblandi.
