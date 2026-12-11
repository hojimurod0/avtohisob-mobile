# AvtoHisob — biznes mantiq tekshiruvi (2026-12-10)

> **Savol:** sotuvga chiqarishdan oldin qanday mantiq muammolari qoldi — noto'g'ri pul, noto'g'ri holat,
> buzilishi mumkin bo'lgan ma'lumot, diler qoqilib ketadigan qoidalar.
> **Qamrov:** `backend/src` (NestJS + Prisma), `backend/prisma/schema.prisma`, super-admin `admin/src` (obuna/blok).
> Mobil ↔ veb mosligi bu yerda tekshirilmadi (boshqa sessiya qilmoqda).
> **Usul:** kod o'qildi (hayot sikli bo'yicha: mashina → sotuv → to'lov → bekor qilish → hisobot → eslatma → obuna → xodim).
> Shubhali hisoblar kompilyatsiya qilingan `backend/dist` dagi `SaleSummaryService` bilan raqamda tekshirildi
> (vaqtinchalik skript repodan tashqarida). Bazaga yozilmadi, kod va testlar o'zgartirilmadi.
> Avvalgi auditlardagi tuzatilganlar takrorlanmadi; hali ochiq qolganlari kod bilan qayta tasdiqlanib, ID si bilan ko'rsatildi.

## Qisqa natija

| Daraja | Soni | Topilmalar |
|---|---|---|
| **Muhim** | 3 | M-1 bekor qilishda pul tarixi o'chadi · M-2 boshlang'ich to'lov kamomadi mijozni "kechikkan" qiladi · M-3 xodim sotuvni "avvalgi" deb yashiradi |
| **O'rta** | 7 | O-1 … O-7 |
| **Mayda** | 10 | Y-1 … Y-10 |

Qo'shimcha: 3 ta egasi hal qiladigan savol (Q-1…Q-3) va 5 ta eski texnik kamchilik (hali ochiq, mayda) — oxirida.

---

## Muhim

### M-1. Sotuvni bekor qilish butun to'lov tarixini o'chiradi; qaytarilgan va ushlab qolingan pulni yozib bo'lmaydi
**Qayerda:** `backend/src/modules/sales/sales.service.ts:234-303` (274-282 — barcha to'lovlar void, 284-287 — mashina omborga);
`backend/src/modules/reports/profit-report.ts:184-198` (kassa: `is_voided = false AND status <> 'CANCELLED'`);
`backend/src/modules/reports/reports.service.ts:54-58`; umumiy xarajat faqat musbat (`overheads/dto/create-overhead.dto.ts:36`), "daromad" yozuvi yo'q.

**Nima bo'ladi.** Bekor qilish — yagona "qaytarish" yo'li. U sotuvning HAMMA to'lovlarini (boshlang'ich ham) o'chirilgan deb belgilaydi va
mashinani omborga qaytaradi. Natijada o'tgan oylarning kassa raqamlari orqaga qarab kamayadi, mijozga qaytarilgan pul va salon ushlab
qolgan pul hech qayerda yo'q. O'zbekistondagi nasiya amaliyotida mashinani qaytarish va bir qismini ushlab qolish odatiy holat.

**Misol.** Mashina $9 000 ga olingan. 05.07.2026 da $12 000 ga nasiya: boshlang'ich $4 000, 8 oy × $1 000. Mijoz avgust–noyabr
4 oy to'ladi (jami tushgan $8 000). 10.12 da mashinani qaytaradi; salon $1 500 ni ushlab, $6 500 ni qaytaradi.
Egasi "Sotuvni bekor qilish"ni bosadi:
- iyul kassasi −$4 000, avgust…noyabr har biri −$1 000 (yopilgan oylar o'zgaradi, avval chop etilgan hisobot bilan mos kelmaydi);
- foyda hisobotidan iyuldagi $12 000 sotuv va $3 000 foyda yo'qoladi;
- ushlab qolingan $1 500 daromad hech qayerda yo'q, $6 500 qaytarilgani yozilmaydi;
- mashina "Omborda", olingan narxi va xarajatlari joyida (bu to'g'ri).

**Tavsiya.** Bekor qilish oynasida "Mijozga qaytarilgan summa" maydoni. To'lovlarni o'chirmasdan, bekor qilish sanasi bilan
manfiy "qaytarish" (REFUND) yozuvi qo'shish; farq (ushlab qolingan) — shu oy daromadi. Shunda o'tgan oylar o'zgarmaydi.
Eng kamida: bekor qilishdan oldin ogohlantirish ("o'tgan oylar kassasi $8 000 ga kamayadi") va qaytarilgan summani auditga yozish.

### M-2. Boshlang'ich to'lov kamomadining muddati yo'q: mijoz vaqtida to'lasa ham "31 kun kechikkan" chiqadi
**Qayerda:** `backend/src/common/services/sale-summary.calc.ts:55-75`; `backend/src/common/services/sale-summary.service.ts:179-192`
(kamomad sotuvdan keyingi kundan kechikkan, oylik to'lov avval kamomadga ketadi); `backend/src/modules/sales/sales-create.ts:79-91`
(kamomad uchun sana so'ralmaydi); ochiq havola `backend/src/modules/public-links/public-sale.format.ts:48-57`
(kelishilgan boshlang'ich ko'rsatiladi, kamomad alohida qator emas).

**Nima bo'ladi.** "Amalda olingan boshlang'ich" kelishilganidan kam bo'lsa, farq sotuvning ertasidan boshlab kechikkan qarz bo'ladi.
Mijoz keyin to'lagan oylik pul avval shu kamomadni yopadi, jadvaldagi oy esa to'lanmagan bo'lib qoladi.

**Misol (raqamda tekshirildi).** Narx $20 000, kelishilgan boshlang'ich $5 000, amalda $3 000, 10 oy × $1 500.
Sotuv 01.11.2026, 1-to'lov 01.12.2026. Mijoz 01.12 da aynan $1 500 to'ladi. 02.12 dagi holat:
- 1-oy: to'langan $0, qoldiq $1 500, holati "kechikkan";
- kechikkan qarz $2 000, **31 kun** (sotuv kunidan hisoblanadi);
- har kungi "Kechikkan to'lov" eslatmasi va qarzdorlar ro'yxatida; mijozga yuborilgan havolada ham 1-oy to'lanmagan, boshlang'ich $5 000 deb ko'rinadi.

Diler mijozga qo'ng'iroq qiladi, mijoz "to'laganman" deydi — ikkalasi ham haq, ilova esa ikkalasini ham chalg'itadi.

**Tavsiya.** Sotuvda kamomad uchun "qachon olib keladi" sanasi (standart — 1-oy to'lov sanasi). Kamomadni jadvalda alohida qator
("Boshlang'ich to'lov qoldig'i", o'z sanasi bilan) qilib ko'rsatish — summary, ochiq havola va eslatmada bir xil; kechikish kunini shu sanadan hisoblash.
(O'zgarish uch joyda — backend, veb, mobil formulasi bir xil bo'lishi kerak.)

### M-3. Xodim sotuvni "avvalgi" deb belgilab, egasining foyda hisobotidan va xabaridan yashira oladi (BL-04, hali ochiq, endi og'irroq)
**Qayerda:** `backend/src/modules/sales/sales.controller.ts:96-107` (`POST /sales` — `@OwnerOnly` yo'q);
`backend/src/modules/sales/dto/create-sale.dto.ts:161-168` (`is_legacy`); `backend/src/modules/sales/sales-create.ts:115-119, 288-290`
(legacy bo'lsa push yo'q); `backend/src/modules/reports/profit-report.ts:159-165` (legacy foydaga kirmaydi);
`backend/src/modules/reports/reports.service.ts:65` ("shu oy sotildi" dan chiqadi).

**Nima bo'ladi.** `POST /sales/legacy` faqat egasiga ochiq, lekin oddiy `POST /sales` ham `is_legacy: true` ni qabul qiladi va
xodimni tekshirmaydi. Yangi `GET /reports/profit` legacy sotuvlarni foydadan chiqargani uchun bu yo'l endi egasining asosiy raqamiga ta'sir qiladi.

**Misol.** Xodim bugun omborda turgan mashinani (olingan narxi $9 000) $10 000 ga naqd sotadi va so'rovga `is_legacy: true` qo'shadi
(sana 2023-01-01…bugun oralig'ida bo'lsa o'tadi). Natija: sotuv yopiq, $10 000 naqd to'lov yozilgan, mashina "Sotilgan"; egasiga
"Yangi sotuv" push yo'q; foyda hisobotida sotuvlar soni, tushum va $1 000 foyda ko'rinmaydi (faqat `legacy_count` +1);
kassa plitkasida "shu oy sotildi" ga kirmaydi. Pul kassaga tushgan bo'lib ko'rinadi, lekin qaysi mashinadan ekani "avvalgi" orasida yo'qoladi.
Veb va mobil UI'da bu tugma xodimda yo'q, lekin API orqali (yoki keyingi klient xatosi bilan) mumkin.

**Tavsiya.** Xodim tokeni bilan `is_legacy: true` → 403 `FORBIDDEN_FOR_STAFF`; yaxshisi `is_legacy` ni `POST /sales` dan butunlay
olib tashlab, faqat `POST /sales/legacy` (egasi) qoldirish. Test: xodim + `is_legacy` → 403.

---

## O'rta

### O-1. Avvalgi (legacy) sotuvni bekor qilsa, yillar oldin sotilgan mashina bugungi omborga "tirilib" qaytadi
**Qayerda:** `backend/src/modules/sales/sales.service.ts:284-287` (har qanday sotuvda mashina → `STOCK`);
`backend/src/modules/sales/sales-legacy.ts:157-174` (legacy mashina shu sotuv uchun yaratiladi, olingan narxsiz).

**Misol.** Egasi 2024-yildagi Cobalt sotuvini (01A123BC) noto'g'ri summa bilan kiritdi va tuzatish uchun bekor qildi.
Cobalt endi bugungi omborda: "Omborda" soni +1, olingan narxi yo'q, sotish tugmasi ochiq. Agar shu raqamli boshqa mashina hozir omborda
bo'lsa — ikkita bir xil raqam (bekor qilishda raqam tekshirilmaydi, Y-6).

**Tavsiya.** Legacy sotuv bekor qilinganda mashinani ham `deletedAt` bilan yashirish (yoki legacy uchun "bekor qilish" o'rniga
"o'chirish" amali). UI'da "qayta kiritish uchun o'chirish" deb tushuntirish.

### O-2. Shartnomani tuzatish yo'li yo'q: kichik xato uchun butun sotuvni bekor qilib, hammasini qayta kiritish kerak
**Qayerda:** `backend/src/modules/sales/sales.controller.ts` (sotuvni tahrirlash yo'li yo'q, faqat pasport);
`backend/src/modules/payments/payments.service.ts:141-146` (faqat oylik to'lovni void qilish mumkin, boshlang'ich/naqd — yo'q).

**Misol.** Narx $15 000 o'rniga $13 500 yozilgan, 6 oylik to'lov allaqachon kiritilgan. Narxni, boshlang'ichni, muddatni yoki birinchi
sanani o'zgartirib bo'lmaydi; boshlang'ich yoki naqd to'lovni ham void qilib bo'lmaydi. Yagona yo'l — bekor qilish (M-1 dagi
barcha oqibatlar bilan) va qayta kiritish: 6 to'lovni eski sanalar bilan qaytadan yozish, yangi kvitansiya raqamlari, "kim kiritgan" o'zgaradi,
egasiga yana push'lar ketadi.

**Tavsiya.** Egasi uchun `PATCH /sales/:id` (narx, boshlang'ich, amalda olingan, muddat, birinchi sana, jadval) — to'lovlar saqlanadi,
qoldiq qayta hisoblanadi, eski/yangi qiymatlar auditga yoziladi. Boshlang'ich to'lovni ham (egasi) void qilish imkoni.

### O-3. Yopilgan oy raqamlari keyin o'zgaradi: orqa sana bilan sotuv/to'lov (xodim ham), keyin qo'shilgan xarajat sotuv oyiga tushadi
**Qayerda:** `backend/src/modules/sales/sales-create.ts:67-78` (oddiy sotuvda faqat "kelajakda emas", pastki chegara yo'q — BL-15);
`backend/src/modules/payments/payments-format.ts:15-45` (to'lov sanasi sotuvdan bugungacha istalgan kun);
`backend/src/modules/reports/profit-report.ts:137-148` (mashina xarajati sanasidan qat'i nazar sotuv oyiga);
`sales-create.ts:93-100` (birinchi to'lov sanasining yuqori chegarasi yo'q).

**Misol.**
- Xodim 10.12 da olgan $1 000 ni 15.11 sanasi bilan yozadi: egasining "Bugun tushgan"ida yo'q, noyabr kassasi (allaqachon ko'rilgan) +$1 000.
- Dekabrda sotilgan mashinaga 20.01 da $500 ta'mir xarajati qo'shiladi: dekabr foydasi 05.01 da $3 000, 21.01 da $2 500.
- Birinchi to'lov sanasi `2062-12-01` (xato bilan) qabul qilinadi — 36 yil hech narsa kechikmaydi.

**Tavsiya.** Xodim uchun orqa sana chegarasi (masalan, ≤ 3 kun), egasi uchun ogohlantirish; oddiy sotuvda sana ≥ bugun − 31 kun (eskisi — faqat legacy);
birinchi to'lov ≤ sotuv + 3 oy (legacy'dagi qoida). Hisobotda "keyin o'zgargan" belgisi yoki oyni yopish (keyinroq).

### O-4. Mashina xarajatlari: kim qo'shgani yozilmaydi, audit yo'q, "Mashina olingan narxi" ikki marta yozilishi mumkin (BL-06 bilan)
**Qayerda:** `backend/prisma/schema.prisma:338-352` (`CarExpense` da `created_by` yo'q); `backend/src/modules/cars/cars-expenses.ts:99-118`
(qo'shish — auditsiz, olingan narx yozuvi takrorini tekshirmaydi), `:120-139` (o'chirish — auditsiz);
`backend/src/modules/cars/cars.controller.ts:137-160` (xodim qo'sha oladi, o'chira olmaydi).

**Misol.** Mashina $9 000 ga olingan. Xodim tahrirda olingan narxni "yangilamoqchi" bo'lib yana "Mashina olingan narxi — $9 000" qo'shadi
(eskisini o'chirishga ruxsati yo'q). Tannarx $18 000, $11 000 ga sotilgan mashina foydasi +$2 000 o'rniga −$7 000. Egasi bu yozuvni
kim va qachon qo'shganini bilmaydi; o'chirsa ham iz qolmaydi. Sotuv va to'lovlarda "kim kiritgan" bor — xarajatda yo'q.

**Tavsiya.** `car_expenses.created_by_*` + qo'shish/o'chirishni auditga yozish. Olingan narx uchun bitta yozuv qoidasi:
`PUT /cars/:id/purchase-price` (bitta tranzaksiyada almashtiradi) yoki qisman unique indeks; xodimga olingan narxni faqat bo'sh bo'lsa kiritish.

### O-5. Kunlik eslatma: bitta salondagi xato qolgan salonlarni to'xtatadi; push yozuvdan oldin ketadi
**Qayerda:** `backend/src/modules/notifications/notifications.service.ts:162-203` (bitta `try/catch` butun sikl atrofida),
`:244-293` (avval push, keyin bildirishnoma `dedupeKey` bilan yoziladi); `notifications-reminders.ts:81-91` (N+1, DB-08).

**Nima bo'ladi.** Bitta salonni ishlashda xato chiqsa (baza vaqtinchalik xatosi, `dedupeKey` to'qnashuvi), sikl to'xtaydi. Keyingi
5-daqiqalik ishga tushishda oldingi salonlar o'tkazib yuboriladi, xatoli salon yana xato beradi — undan keyingi salonlar O'SHA KUNI
eslatma olmaydi. Ish 5 daqiqadan uzoq cho'zilsa (salonlar ko'payganda), keyingi ishga tushish ustma-ust boshlanadi: ikkalasi ham
push yuboradi, ikkinchisi yozishda P2002 bilan yiqiladi va yana siklni to'xtatadi.

**Misol.** 40 ta salon, 7-salonda xato → 8…40-salonlar (33 ta) bugun "Kunlik eslatma" olmaydi; 7-salon egasiga har 5 daqiqada push takrorlanishi mumkin.

**Tavsiya.** Har salonni alohida `try/catch` (xatoni logga, keyingisiga o'tish); avval bildirishnomani `dedupeKey` bilan yozish
(`createMany skipDuplicates`), faqat yozilgan bo'lsa push; "ishlayapti" bayrog'i bilan ustma-ust ishga tushishni to'sish.

### O-6. Sotuv turi tekshirilmaydi: `'PLAN'` yoki `'nasiya'` naqd yopiq sotuv bo'lib saqlanadi (BL-05, hali ochiq)
**Qayerda:** `backend/src/modules/sales/dto/create-sale.dto.ts:82-83` (faqat `@IsString()`), `sales/sales-schedule.ts:29`
(`dto.type === 'plan'` bo'lmasa — naqd).

**Misol.** Klient (yoki keyingi integratsiya) `type: "PLAN"` yuboradi: $20 000 lik nasiya `CLOSED`, $20 000 `CASH` to'lov bilan saqlanadi —
$15 000 qarz yo'qoladi, kassa uni "tushgan" deb ko'rsatadi.

**Tavsiya.** `@IsIn(['cash', 'plan'])` (to'lov usulidagi kabi `trim().toLowerCase()` transform bilan).

### O-7. 29/30/31-sanadagi sotuvlarda to'lov kuni butun muddatga 28-ga suriladi va har oy 1–3 kun "kechikkan" ko'rinadi (BL-10, hali ochiq)
**Qayerda:** `backend/src/common/services/sale-summary.service.ts:100-118` (sanalar birinchi to'lov sanasidan hisoblanadi).

**Misol (raqamda tekshirildi).** Sotuv 31.01.2026: birinchi sana berilmasa ham, `28.02.2026` berilsa ham jadval
`28.02, 28.03, 28.04, 28.05…`. Mijoz kelishuvga ko'ra 31-sanada to'laydi → 29–31-mart "kechikkan", kunlik eslatma ketadi.
Taxminan har 10 sotuvdan biri (oyning 29–31-kunlari).

**Tavsiya.** Jadvalga "to'lov kuni" (sotuv kuni yoki diler tanlagan kun) saqlab, har oyni shu kun bilan clamp qilish
(fevral — 28/29, keyin yana 31). Formula uch joyda — birga o'zgartirish.

---

## Mayda

### Y-1. Avvalgi sotuvdagi "to'langan" belgilari tartibsiz bo'lsa, kechikish boshqa oyga o'tadi
`backend/src/modules/sales/sales-legacy.ts:265-289`, `sale-summary.service.ts:210-239`. To'lovlar oyga emas, yig'indiga (FIFO) bog'lanadi.
Misol (tekshirildi): 6 × $500, 1-, 2-, 4-oy to'langan deb belgilangan → tizimda 1–3-oy to'langan, 4–6 kechikkan; kechikish summasi to'g'ri ($1 500),
lekin kunlar 3-oydan (122 kun) emas, 4-oydan (91 kun). Tavsiya: belgilangan oylar ketma-ket bo'lmasa ogohlantirish.

### Y-2. "Sotilgan" soni hisobotlarda turlicha
`reports.service.ts:62-72` — `sold_this_month` legacy'siz, `sold_total` legacy bilan; `profit-report.ts:201-211` — `cash.*.sold_count` legacy bilan.
Shu oy sanasi bilan kiritilgan avvalgi sotuv bo'lsa: kassa "3 ta", foyda hisobotining kassa qismi "4 ta". Tavsiya: bitta ta'rif, javobda nomi aniq.

### Y-3. Oy rejasi faqat faol sotuvlardan; o'tgan sana bilan kassa "hozirgi" to'lovlarni oladi (BL-03, BL-07, hali ochiq)
`reports.service.ts:53, 215-219` — oktyabr rejasi mijozlar shartnomani yopgan sari kichrayadi; `reports.service.ts:37-58` — `?date=` o'tmishda
sanadan keyingi to'lovlar ham hisobga olinadi. Tavsiya: `ACTIVE + CLOSED`, `date` ni faqat bugun uchun yoki to'lovlarni `≤ date` bilan cheklash.

### Y-4. Eslatma vaqti 23:56–23:59 bo'lsa, eslatma hech qachon ketmaydi
`settings/dto/update-settings.dto.ts:43-46` (istalgan HH:MM), `notifications.service.ts:162, 189-190` (cron har 5 daqiqada, oxirgisi 23:55).
Tavsiya: vaqtni 5 daqiqaga yaxlitlash yoki ≤ 23:55 qilib cheklash.

### Y-5. Har bir kechikkan mijoz uchun har kuni yangi bildirishnoma
`notifications-reminders.ts:159-193`. 30 ta qarzdor → kuniga 30 ta, yiliga ~11 000 yozuv; qo'ng'iroqcha ro'yxati shovqin bo'ladi.
Tavsiya: mijoz bo'yicha bitta yozuvni yangilash yoki faqat holat o'zgarganda (yangi kechikish, summa o'zgarishi) yozish.

### Y-6. Bekor qilingan sotuv mashinasi omborga qaytganda davlat raqami takrori tekshirilmaydi (DB-07 bilan)
`sales.service.ts:284-287` va `cars.service.ts:181-197`. Shu raqamli mashina orada omborga qo'shilgan bo'lsa — ikkita bir xil raqam.
Tavsiya: bekor qilishda tekshirish (409 yoki ogohlantirish) va qisman unique indeks.

### Y-7. Ombordagi mashinani o'chirish unga ketgan pulni hisobotlardan butunlay olib tashlaydi
`cars.service.ts:384-397` (tarixsiz mashina — xarajatlari bilan birga butunlay o'chadi), `profit-report.ts:223-225`.
Misol: $8 000 ga olingan, $500 ta'mir, keyin ilovadan tashqari sotilgan/hisobdan chiqarilgan mashina o'chirilsa — $8 500 hech qayerda yo'q.
Tavsiya: "hisobdan chiqarish/tashqarida sotildi" amali yoki o'chirishdan oldin ogohlantirish.

### Y-8. PIN tiklanganda bloklar soni (`lockCount`) nolga tushmaydi
`admin/admin.service.ts:428-436`, `staff/staff.service.ts:183-190`. Tiklangandan keyin yangi PIN bilan muvaffaqiyatli kirishdan oldin yana xato
qilinsa, blok 15 daqiqa emas, darhol 1 soat/24 soat bo'ladi. (Qo'shni sessiya ham shuni qayd etgan.) Tavsiya: tiklashda `lockCount: 0`.

### Y-9. Kvitansiyada "qabul qildi" — salon nomi; to'lov kaliti faqat 24 soat himoya qiladi (BL-14, DB-01, hali ochiq)
`payments/payments-format.ts:113`; `payments/payments-create.ts:65-88`. Xodim qabul qilgan pulda ham salon nomi chiqadi; bir kalit bilan boshqa summa
yuborilsa birinchi to'lov jimgina qaytadi. Tavsiya: `created_by_name`; bazada `(dealership_id, idempotency_key)` unique.

### Y-10. Obuna: "1 hafta bepul sinov" tushunchasi yo'q; muddati tugagan salon o'z ma'lumotini ko'chira olmaydi
`admin/dto/admin.dto.ts:84-86` (eng kami 1 oy), `admin/src/admin/lib.ts:36-50`; `auth/dealership-access.ts:42-59`, `jwt.strategy.ts:94`,
`auth/auth.controller.ts:100-102`. Sinov uchun admin "1 oy, $0" bilan ochib, sanani qo'lda 7 kunga o'zgartirishi kerak (unutilsa — 1 oy bepul);
oxirgi obuna (oy/narx) har safar ustiga yoziladi, to'lovlar tarixi faqat auditda. Obuna tugasa barcha so'rovlar 403 — Excel eksport ham,
`logout` ham. Tavsiya: admin'da "Sinov (7 kun)" tugmasi; eksportni muddati tugaganda ham ochiq qoldirishni hal qilish (Q-3 ga qarang).

---

## Egasi hal qiladigan savollar (xato emas)

> **Qaror (2026-12-10):** Q-1 — xodim olingan narx va sotuv foydasini ko'radi (kod to'g'ri, `docs/LOYIHA-HOLATI.md` moslandi).
> Q-3 — obuna tugashidan oldin egaga ogohlantirish, keyin salon yopiladi; diler bog'langach super-admin uzaytirib ochadi.

- **Q-1. Xodim mashinaning olingan narxi va foydasini ko'radimi?** Kod (v3 qarori, `common/helpers/staff-access.helper.ts:62-68`) — ko'radi.
  `docs/LOYIHA-HOLATI.md:78` esa "qila olmaydi: ... mashinaning olingan narxi" deydi. Qaysi biri to'g'ri — hujjat yoki kod moslashtirilsin.
- **Q-2. Xodim kassani ko'radimi?** Hisobot sahifalari yopiq, lekin `GET /payments?from=&to=` (`payments.controller.ts:109`) barcha to'lovlarni
  sana bo'yicha beradi va `GET /reports/overdue` (`reports.controller.ts:116`) ochiq — xodim oylik tushumni o'zi yig'ib chiqa oladi.
- **Q-3. Obuna tugaganda nima ishlaydi?** Hozir: diler va xodimlar — hamma narsa 403; mijozlarning qarz havolalari 404 (bir kunga kechiksa ham);
  eslatmalar to'xtaydi. Variant: obuna tugagach 7–14 kun "faqat o'qish va eksport" rejimi; mijoz havolasi ishlashda davom etsin.

## Eski texnik kamchiliklar (hali ochiq, mayda)

| ID | Holat | Joy |
|---|---|---|
| API-01 | `GET /cars?status=foo`, `/sales?status=foo` → 500 (validatsiya yo'q) | `cars/dto/get-cars.dto.ts:14-16`, `sales/dto/get-sales.dto.ts:14-16` |
| API-02 | `GET /cars?q=40000` → yil SmallInt'dan oshadi → 500 | `cars/cars-format.ts:147-150` |
| API-04 | Mashina xarajati va umumiy xarajatda yuqori chegara yo'q (`IsMoney` ishlatilmagan) | `cars/dto/create-expense.dto.ts:19-21`, `overheads/dto/create-overhead.dto.ts:36` |
| DB-06 | Mashinani o'chirishda holat tekshiruvi tranzaksiyadan tashqarida (parallel sotuvda 500) | `cars/cars.service.ts:365-397` |
| API-10 | "Yangi sotuv" va void push'lari xodim qurilmalariga ham boradi | `sales/sales-create.ts:301-305`, `payments/payments-push.ts` |

---

## Nima yaxshi ishlaydi

- **Ikki marta sotish yo'q:** mashina holati shartli yozuv bilan `STOCK → SOLD` (`sales/sales-create.ts:148-173`); parallel ikkinchi sotuv 409.
- **To'lov xavfsiz:** shartnoma qatori `FOR UPDATE` bilan qulflanadi, `Idempotency-Key` va qoldiq qulf ostida qayta tekshiriladi, to'liq to'langanda
  avtomatik `CLOSED` (`payments/payments-create.ts:114-188`). Qarzdan ko'p summa, yopiq yoki bekor qilingan shartnomaga to'lov rad etiladi.
- **Void to'g'ri:** qulf + shartli yozuv, ikki marta void yo'q, `CLOSED` shartnoma qoldiq paydo bo'lsa `ACTIVE` ga qaytadi (`payments.service.ts:148-186`).
- **Bekor qilish izchil:** shartli yozuv, qarz havolasi va pasport rasmlari o'chiriladi, to'lovlar va mashina bitta tranzaksiyada.
- **Avvalgi sotuv:** advisory lock bilan takroriy yuborish to'siladi, kvitansiya raqamlari bitta atomik oshirish bilan band qilinadi.
- **Yangi foyda hisoboti** (`reports/profit-report.ts`): bitta manba, SQL agregat, har so'rovda `dealership_id`, bekor qilinganlar chiqariladi,
  tannarxi noma'lum sotuvlar alohida (`unknown_count`), `from ≤ to` tekshiriladi; qoidalar fayl boshida aniq yozilgan.
- **Pul butun dollarda:** `BigInt` bazada, `IsMoney` ≤ $1 000 000 000, nasiya `floor` + qoldiq oxirgi oyga — yaxlitlash xatosi yo'q.
- **Toshkent sanasi:** sana satrlar bilan solishtiriladi, oy oxiri clamp (31.01 + 1 oy → 28.02), `DATE` ustunlari — yarim tun siljishi yo'q.
- **Obuna/blok:** har so'rovda egasi va xodim uchun tekshiriladi, cron va ochiq havola ham hisobga oladi; admin uzaytirishi qulf bilan, muddat Toshkent kuni oxirigacha.
- **Xodim:** bekor qilish, void, o'chirish, hisobotlar, sozlamalar, xodimlar, umumiy xarajat, `/sales/legacy` — `@OwnerOnly`; xodim bloklanganda
  sessiyalar bekor va qurilmalari o'chiriladi; xodim qarz havolasi va eslatma yubora oladi (reja bo'yicha).
- **Eslatmalar:** kun bo'yicha `dedupeKey`, push — kuniga bitta umumiy xabar; bloklangan/obunasi tugagan salonlarga yuborilmaydi.
