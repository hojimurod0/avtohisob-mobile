# AvtoHisob — holat hisoboti (2026-12-03)

Kechagi v3 yakuniy hisobotining davomi: `docs/audit/YAKUNIY-HISOBOT-v3.md`. Bu hujjatda v3 dan keyin qilingan o'zgarishlar va ularning holati bor.
**Hech narsa commit qilinmagan** — uchala repo'da (`backend/`, `frontend/`, ildiz Flutter) o'zgarishlar ishchi papkada turibdi.

## Qisqacha

| # | Ish | Backend | Veb | Mobil | Holat |
|---|---|---|---|---|---|
| 1 | v3 (8 sessiya): performance, xavfsizlik, multi-tenancy, xodim huquqlari, olgan/sotgan, individual foyda | ✅ | ✅ | ✅ | Tayyor (kechagi hisobot) |
| 2 | Xodim qo'shish cheklanmagan (10 limit olib tashlandi) | ✅ | ✅ | ✅ | Tayyor, jonli tekshirilgan |
| 3 | Egasi xodimni tahrirlaydi va o'chiradi | ✅ | ✅ | ✅ | Tayyor, jonli tekshirilgan |
| 4 | Yon menyudan takroriy "Avvalgi mashinalar" olib tashlandi | — | ✅ | menyuda yo'q edi | Tayyor, jonli tekshirilgan |
| 5 | Mashina rasmini qo'shish yo'q (vebda endi hech qayerda, omborda ham; mavjud rasmlar ko'rinadi) | — | ✅ | ✅ (sotilgan mashinada) | Tayyor |
| 6 | Mashinaga rang va probeg | ✅ | ✅ | ✅ (avvalgi mashina formasi mobilda yo'q) | Tayyor, jonli tekshirilgan |
| 7 | Ro'yxat kartasida rang/probeg ko'rsatilmaydi (faqat ichida) | — | ✅ | — | Tayyor |
| 8 | "Kim olgan va kim sotgan" kartasi ixchamroq | — | ✅ | — | Tayyor |
| 9 | Bildirishnomalar sahifasi optimallashtirildi | — | ✅ | — | Tayyor |
| 10 | "Ma'lumotlarni saqlash": Word o'rniga oq A4 PDF (namuna `release/namuna-hisobot.pdf`) | — | ✅ | — | Tayyor |

## 1. Xodimlar: cheklovsiz qo'shish, tahrirlash, o'chirish

- **Backend:** 10 ta faol xodim limiti va unga bog'liq qulf olib tashlandi. Yangi `DELETE /staff/:id` (faqat egasi): xodim sessiyalari va qurilmalari bilan birga o'chadi, telefon raqami bo'shaydi, AuditLog'ga `STAFF_DELETE` yoziladi. Mashina, sotuv va to'lovlardagi "kim kiritgan" ismi saqlanadi (ism nusxa sifatida yozilgan, FK yo'q). Boshqa salon xodimini o'chirishga urinish — 404, xodimning o'zi urinsa — 403.
- **Veb:** "Faol: N / 10" va limit banneri olib tashlandi; har xodim qatorida "O'chirish" tugmasi (tasdiq oynasi bilan).
- **Mobil:** limit xabari olib tashlandi; xodim menyusida "O'chirish" (tasdiq bilan).
- **Jonli tekshiruv (4000 + 5190):** 12 ta xodim bir vaqtda qo'shildi — hammasi 201; xodim o'chirishga urinsa 403, egasi o'chirsa 200; brauzerda o'chirish ishladi, konsol xatosiz.

## 2. Menyu va mashina rasmi

- **Veb:** yon menyuda "Avvalgi mashinalar" yo'q; "Mashinalar" sahifasi tepasida "Mashina olish" va "Avvalgi mashinalar" tugmalari qoldi. `/legacy` sahifasi ishlaydi.
- **Rasm qo'shish:** sotilgan mashina kartasida va mijoz sahifasida rasm qo'shish/yuklash yo'q (veb jonli tekshirildi: Malibu, Shahzod Ergashev). Omborda turgan mashinada rasm qo'shish avvalgidek qoldi.
- **Mobil:** sotilgan mashinada rasm qo'shish olib tashlandi. Mobilda alohida "Avvalgi mashinalar" funksiyasi yo'q.

## 3. Rang va probeg

- **Backend:** `cars.color` (matn, ≤ 30, bo'sh default) va `cars.mileage` (km, butun, ixtiyoriy). Migratsiya `20261203100000_car_color_mileage` — faqat ustun qo'shadi, lokal bazaga qo'llangan. `POST/PUT /cars` va `POST /sales/legacy` qabul qiladi; manfiy probeg — 400. Eski mashinalarda `color: ""`, `mileage: null`.
- **Veb:** "Mashina olish" va "Avvalgi mashina qo'shish" formalarida "Rangi" va "Probegi (km)"; mashina tafsilotida ko'rinadi.
- **Mobil:** mashina formasi va tafsilotida "Rangi" va "Probegi".
- **Jonli tekshiruv:** Lacetti yaratildi (Oq, 85 000 km) va tahrirlandi (Kumush, 86 000 km); kartada to'g'ri ko'rinadi.

## 4. Veb: karta, bildirishnomalar, PDF (tugadi)

- **Veb UI:** ro'yxat kartasidan rang/probeg qatorini olib tashlash (kartalar tartibi buzilmasligi uchun), "Kim olgan va kim sotgan" kartasini ixchamlash, bildirishnomalar sahifasini optimallashtirish.
- **PDF eksport:** "Ma'lumotlarni saqlash" — Word o'rniga oq A4 varaqli PDF: tartibli jadvallar, o'zbek harflari to'g'ri, summalar o'ngda. Namuna: `release/namuna-hisobot.pdf`.

Ikkala sessiya tugadi. PDF: 16 betlik oq A4, o'zbek harflari to'g'ri, matnni qidirsa bo'ladi; qorong'i rejimda ham oq.

## 5. Testlar (oxirgi yurgizish)

| Qism | Natija |
|---|---|
| Backend unit (vitest) | 250/250, `tsc` va `oxlint` toza |
| Backend e2e (`test/security.e2e-spec.ts`) | Yangi xodim qoidasiga moslab yozilgan, lekin bu safar yurgizilmagan; o'rniga jonli 4000 da tekshirildi |
| Veb (vitest) | 58/58, `tsc` toza, `npm run build` muvaffaqiyatli |
| Mobil | 298/298 (`--concurrency=1`), `flutter analyze` toza |

## 6. Lokal muhit

- Backend: http://localhost:4000 (yangi kod, yangi migratsiyalar qo'llangan). Baza: PostgreSQL 5433.
- Veb: http://localhost:5190.
- Sinov salonlari: "Test Avtosalon" — egasi, 3 xodim (bittasi bloklangan), 12 mashina (omborda va sotilgan, naqd/nasiya, bittasi zarar bilan). Telefon raqamlari va PIN'lar `release/lokal-sinov.txt` da (gitga tushmaydi).

## 7. Qolganlar

1. **Commit/push** — foydalanuvchi aytganda.
2. **Backend e2e** — xodim o'chirish/cheklovsiz qo'shish testlarini vaqtinchalik bazada yurgizish.
3. **Mobilda "Avvalgi mashina qo'shish"** — mobilda bu funksiya yo'q; kerak bo'lsa alohida ish.
4. **Deploy:** server, domen, APK hozir qilinmaydi. Deploy oldidan: migratsiyalarni (`prisma migrate deploy`) backenddan OLDIN qo'llash, so'ng backend → veb → mobil.
