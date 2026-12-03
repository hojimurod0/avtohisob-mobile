# AvtoHisob mobil ilovasi — to'liq hisobot (2026-10-28)

Holat: hamma o'zgarishlar ishchi papkada, **commit qilinmagan**. `flutter analyze` — yangi ogohlantirish yo'q
(faqat `promo/` dagi eski 2 ta), `flutter test` — **139 / 139 o'tdi**. Web yig'ma prod serverga ulab tekshirildi.

---

## 1. Bajarilgan ishlar

### Sotish
- **Naqd / Nasiya** tanlovi qaytarildi (1.5.0 da olib tashlangan edi). Nasiya muddati **1–120 oy**,
  tez tanlash: 2 / 3 / 6 / 12 oy. "Saytda rasmiylashtiring" cheklovi olib tashlandi.
- Muddat ostida izoh: **3 oygacha — mijoz "Naqd" bo'limida, undan uzoq — "Nasiya" bo'limida** ko'rinadi.
- Oylik to'lov kartasi: har oy, qoldiq, 1-to'lov sanasi, oxirgi oy.
- Oylik to'lov **teng bo'linadi**: 5 000 / 3 → 1 666, 1 666, 1 668 (avval 1 000, 1 000, 3 000).
  So'm miqyosida (oyiga ≥ 1 mln) avvalgidek 1 000 ga yaxlitlanadi.
- Pasport raqami va JShShIR bir qatorda; sana — ixcham kun/oy/yil g'ildiragi.
- Xato maydon ostida tuzatilguncha turadi + 3 soniyalik xabar.
- **Tasdiqlash sahifasi** qisqartirildi: mashina, mijoz, narx, (nasiyada) boshlang'ich / qoldiq / har oy,
  qaysi bo'limda ko'rinishi; to'lov jadvali yig'ilgan holda.

### Mashinalar
- Ro'yxat bo'lib-bo'lib yuklanadi (`LazySliverList`: 30 tadan, skrollda yana 30), tez skrollda bo'sh joy yo'q.
- Mashina sahifasi qayta tuzildi: yirik narx, ixcham plitkalar, sotuvchi (qo'ng'iroq tugmasi bilan).
  O'chirish — kichik kulrang havola + uch nuqta menyusida. "Shu mashinani sotish" — asosiy, kattaroq.
- Uch nuqta menyusi: faqat "Tahrirlash" va "O'chirish".

### Mijozlar va bildirishnomalar
- 3 oygacha nasiya — **Naqd** tabida, undan uzog'i — **Nasiya** tabida (`Sale.isCashLike`).
- Eng ko'p kun kechikkanlar tepada (Mijozlar va bildirishnomalar).
- Tanlangan tab yashil rang bilan ajralib turadi.
- Bildirishnomalar bo'limlarga bo'lindi: Kechikkan → To'lov kuni → To'lovlar → Sotuvlar.
  Har kuni qaytadigan eslatmadan har mijozga bittasi; kartada vaqt ("Kecha 09:00", "26-okt").
- Qisman to'lov: oy yopilmaguncha keyingi oyga o'tmaydi; bildirishnomada "Qisman to'landi · X qoldi".
- "To'lashga va'da" ilovadan olib tashlandi.

### SMS
- Eskiz butunlay olib tashlandi; SMS faqat tugma bosilganda telefon SMS ilovasida ochiladi.
- Sotuv SMS: narx, to'langan, qolgan qarz, necha oy, har oy, 1- va oxirgi to'lov, avtosalon nomi.
- Qarzdor SMS: necha kun, kechikkan summa (necha oylik), umumiy qarz.

### Boshqa
- Sahifalar endi pastki menyu tagiga kirmaydi.
- Profil: tepada faqat nom.
- `Idempotency-Key` — UUID v4; to'lovga `X-Device-Token`; sahifalash `limit=500`.

---

## 2. Mantiq tahlili (xatolar va holati)

| # | Joy | Muammo | Holat |
|---|-----|--------|-------|
| 1 | `calculatePlan` | Kichik summalarda oylik 1 000 ga yaxlitlanib, qolgani oxirgi oyga tushardi | **Tuzatildi** (ilovada) |
| 2 | Server `POST /sales` | Server ham 1 000 ga yaxlitlaydi: "TEST Naqd" sotuvi 1 000 / 1 000 / 3 000 saqlangan. Shartnoma va qarz server qiymatidan olinadi | **Backend** (v1.5.1, 1-band) |
| 3 | Sotish formasi | Muddat xabari "1–120" va maydon "1–3" bir-biriga zid edi; 6 oy taqiqlangan edi | **Tuzatildi** |
| 4 | Bildirishnomalar | Server hali "to'lov va'dasi" xabari yuboradi | Ilova yashiradi; **backend** (v1.5.1, 2-band) |
| 5 | Bildirishnomalar | Har kuni har bir qarzdor uchun alohida xabar (bugun 5 ta) | Ilovada bittaga yig'ildi; serverda kunlik bitta xabar — **backend** (v1.5, 11-band) |
| 6 | Qisman to'lov | FIFO: to'lov avval eng eski ochiq oyga, oy yopilmaguncha navbat o'tmaydi | To'g'ri, test bilan |
| 7 | Takroriy to'lov | Internet uzilsa — o'sha kalit bilan qayta yuboriladi, server tekshiriladi | To'g'ri |
| 8 | Valyuta | Hamma sotuv `currency: UZS`; ilova summani belgisiz ko'rsatadi, SMS — "so'm" | Izchil. Dollar kerak bo'lsa — backendda valyuta maydoni kerak |
| 9 | Tasdiqlash ekrani | Bo'sh `try {} catch` qoldig'i | **O'chirildi** |

Tekshirilgan, to'g'ri ishlaydi: 3 oygacha → Naqd guruhlash (`isCashLike`), hisob-kitoblar (`isPlan`),
kechikish kuni, oylik jadval yig'indisi (6 ta nasiyada ham `oylik × (oy−1) + oxirgi = qoldiq`).

---

## 3. Backend kamchiliklari (prod javoblari bo'yicha)

Tekshirildi: `cars`, `sales`, `payments`, `notifications`, `settings` — hammasi 200, `limit=500` ishlaydi.

1. **Nasiya yaxlitlash** — yuqoridagi 2-band. Batafsil: `docs/BACKEND-VAZIFALAR-v1.5.1.md`.
2. **Va'da xabarlari va push** to'xtatilsin.
3. **Kunlik kechikish xabari** — bitta umumiy xabar (v1.5 vazifasi bajarilmagan).
4. Javob formati: `{success, message, data: {data: [...], meta}}` — spetsifikatsiyada `{data, meta}`.
   Ilova ikkalasini o'qiydi; hujjat bilan moslashtirilsa yaxshi.
5. `GET /payments` javobida bekor qilinganlik belgisi (`voided_at` / `status`) yo'q — bekor qilingan
   to'lovlar tarixda qanday ko'rinishini backend bilan aniqlashtirish kerak.
6. `sales` hali `promise_date` / `promise_note` qaytaradi — zarari yo'q, keyin olib tashlash mumkin.

---

## 4. HTTPS ga o'tish (bugun) — qadamlar

Ilova tayyor, faqat manzil o'zgaradi:

1. `env/prod.json` → `"API_BASE_URL": "https://<domen>/api/v1"`.
2. `android/app/src/main/res/xml/network_security_config.xml` — `45.151.122.12` uchun ochiq HTTP
   ruxsatini **o'chiring** (HTTPS ishlagandan keyin). iOS allaqachon faqat HTTPS (`NSAllowsArbitraryLoads=false`).
3. Qayta yig'ish: `flutter build appbundle --dart-define-from-file=env/prod.json` (iOS: `flutter build ipa ...`).
4. Serverda: sertifikat (Let's Encrypt), HTTP → HTTPS yo'naltirish, CORS ga sayt domeni.
5. Tekshirish: login, ro'yxatlar, pasport rasmi (`Authorization` bilan), push.

Eslatma: eski IP manzilli ilova versiyasi HTTPS ga o'tgach ishlamay qoladi — yangilanishni bir vaqtda chiqaring.

---

## 5. Xavfsizlik tekshiruvi

Kod va git tarixida **kalit, token, parol topilmadi**. `google-services.json`, imzo kalitlari (`*.jks`,
`key.properties`) git'da yo'q. Tokenlar `flutter_secure_storage` da.

Bu sessiyada tuzatilgan:
- **Eskiz login/paroli** eski versiyalardan telefonda qolgan edi → ilova ochilganda o'chiriladi.
- Debug log PIN maydonlarini (`pin`, `old_pin`, `new_pin`, `device_token`) endi yashiradi
  (parol va tokenlar avval ham yashirilgan; log faqat debug rejimida).

Sizning e'tiboringiz uchun:
- `docs/BACKEND_TZ.md` da demo kirish ma'lumoti bor: `+998940090356` / `7777`.
  Agar bu prod serverdagi haqiqiy PIN bo'lsa — **PIN ni almashtiring** va hujjatdan olib tashlang.
- `env/prod.json` git'da (faqat manzil, sir emas) — muammo emas.
- Men kodga hech qanday shaxsiy ma'lumot yozmadim; vaqtinchalik skriptlar loyiha tashqarisida.

---

## 6. Qolgan ishlar

- Prodda sinov yozuvlari: **"TEST Cobalt"** mashinasi va **"TEST Naqd"** nasiya sotuvi — o'chirish/bekor qilish kerak.
- To'lov qabul qilish oqimi prodda sinalmadi (qo'lda tekshiring yoki ruxsat bering).
- Push, kamera (pasport rasmi) — faqat haqiqiy Android telefonda tekshiriladi.
- Backend: 3-bo'limdagi 1–3 bandlar.
- O'zgarishlarni commit qilish.
