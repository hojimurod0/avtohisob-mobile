# Xodimlar va rollar — reja (1-bosqich, 2026-12-01)

Holat: reja. Kod yozilmagan. Foydalanuvchi javoblaridan keyin "Qarorlar" bo'limi yangilanadi.

## 1. Hozir qanday ishlaydi

**Backend (NestJS)**
- Bitta akkaunt = bitta salon (`Dealership`): `phone` (unikal) + 4 xonali PIN (`passwordHash`, bcrypt). Salonni admin panel / `scripts/dealers.mjs` ochadi.
- `POST /auth/login` — telefon + PIN. Bloklash: telefon+IP 5 xato, IP 20 xato, telefon 15 xato → 15 daqiqa. `status=BLOCKED` yoki `paidUntil` o'tgan bo'lsa 403.
- JWT: `sub = dealership.id`, `role`, `pv` (PIN versiyasi). `JwtStrategy` har so'rovda dilerni o'qiydi, `request.user.role` ni qo'yadi.
- `Role` enum: `OWNER | ADMIN`. Hamma akkaunt amalda `OWNER`. `RolesGuard` + `@Roles('owner')` faqat 6 joyda: mashina o'chirish, sotuvni bekor qilish, to'lovni bekor qilish, sozlamalarni yozish, ikki migratsiya endpointi.
- Foyda backendda hisoblanmaydi: uni mijoz `CarExpense` ("Mashina olingan narxi" + boshqa xarajatlar), `car.total_expenses`, `Overhead` va sotuv narxidan hisoblaydi. Demak foydani yashirish = shu ma'lumotlarni API'da berMASlik.
- `wip/staff-jamoa` shoxida yarim tayyor `Staff` modeli bor (sxema, JWT, login). Migratsiyasi va boshqaruv endpointlari yo'q, 2026-11 dagi kod bilan eskirgan. G'oya sifatida qayta ishlatiladi, shox o'zi merge qilinmaydi.

**Veb (React)**
- `LoginPage`: telefon + PIN. `store/app.tsx`: `isOwner = role !== 'manager'`.
- `isOwner` faqat: mashina o'chirish (`CarsPage`, `CarDetailPage`), xarajat o'chirish (`CarCosts`), to'lov bekor qilish (`ContractPage`).
- Foyda/tannarx ko'rinadigan joylar: `/foyda` (`ProfitPage`), `CarCosts` (mashina sahifasi), `CarFormPage` (olingan narx), `SellPage`/`SellSections` (foyda maslahati), `/saqlash` (`BackupPage`, hamma narsani eksport qiladi).

**Mobil (Flutter)**
- `login_screen` telefon + PIN. `AppUser.role: owner | manager`, `isOwner` faqat `car_costs_card` da ishlatiladi.
- Foyda/tannarx: `Foyda` tab (`profit_screen`, `profit_cars_screen`, `overhead_panel`), `car_costs_card`, `car_form_screen` (olingan narx), `sale_profit_hint` (sotish oynasi).

Xulosa: "PIN" alohida qulf emas — bu login paroli. Xodim tushunchasi yo'q, bitta PIN'ni hamma ishlatadi.

## 2. Taklif: model

- **Egasi** — hozirgi `Dealership` akkaunti, o'zgarmaydi (admin panel ochadi, egasi bilan kiradi).
- **Xodim** — yangi `StaffMember` jadvali, salon ichida:
  `id, dealershipId, name, phone (unikal, egalar raqami bilan ham to'qnashmaydi), pinHash, role, isActive, failedAttempts, lockedUntil, pinChangedAt, lastLoginAt, createdAt`.
- Xodim ham **o'sha login oynasidan** telefon + 4 xonali PIN bilan kiradi. Backend avval egani, keyin xodimni qidiradi. Ilovada alohida ekran kerak emas.
- Xodimni faqat egasi qo'shadi/o'chiradi/PIN'ini tiklaydi (Sozlamalar → "Xodimlar").
- Salon bloklansa yoki obunasi tugasa, xodimlar ham kira olmaydi (diler tekshiruvi umumiy).
- Xodim o'chirilsa yoki PIN'i almashsa — uning sessiyalari darhol yopiladi (`pv` xodim uchun ham).
- Ixtiyoriy: `sales`, `payments`, `cars`, `car_expenses` ga `createdByStaffId` — "kim qildi" (egasi uchun null).

## 3. Taklif: rollar va ruxsatlar (savollarga qarab o'zgaradi)

Ruxsatlar bitta joyda (`backend/src/common/permissions.ts`) ro'yxat bo'ladi; `/auth/login` va `/auth/me` javobida `role` va `permissions: string[]` keladi. Veb va mobil UI'ni shu ro'yxat bo'yicha yashiradi; backend esa baribir o'zi tekshiradi (403 `ACCESS_DENIED`).

| Ruxsat | Egasi | Menejer | Sotuvchi |
|---|:-:|:-:|:-:|
| Mashinalarni ko'rish (narx, rasm, pasport) | ✓ | ✓ | ✓ |
| Mashina qo'shish / tahrirlash | ✓ | ✓ | ? (1) |
| Mashina o'chirish | ✓ | – | – |
| Tannarx: olingan narx, xarajatlar, `total_expenses` | ✓ | ✓ | – |
| Foyda sahifasi, umumiy xarajatlar (overheads) | ✓ | ✓ | – |
| Sotish (naqd / nasiya), shartnoma | ✓ | ✓ | ✓ |
| Sotuvni bekor qilish | ✓ | – | – |
| Mijozlar, qarzdorlar | ✓ | ✓ | ✓ |
| To'lov qabul qilish | ✓ | ✓ | ? (2) |
| To'lovni bekor qilish | ✓ | – | – |
| Hisobot (kassa, nasiya, oylik) | ✓ | ✓ | ? (2) |
| Avvalgi mashinalar (legacy) | ✓ | ✓ | – |
| Ma'lumotlarni saqlash (eksport) | ✓ | – | – |
| Sozlamalar (eslatma, buxgalter) | ✓ | – | – |
| Xodimlar boshqaruvi | ✓ | – | – |
| O'z PIN'ini almashtirish, bildirishnomalar | ✓ | ✓ | ✓ |

Backendda yashiriladigan narsalar (sotuvchi uchun):
- `GET /cars/:id/expenses`, `POST/DELETE expenses`, `/overheads` → 403.
- `GET /cars`, `/cars/:id` javobidan `total_expenses` olib tashlanadi (yoki 0 emas, umuman yo'q).
- Mashina qo'shishda "olingan narx" xarajati faqat `costs` ruxsati bo'lsa yoziladi.
- Bildirishnomalar va hisobot matnlarida foyda bo'lsa — tekshiriladi.

## 4. Ish rejasi (2-bosqich)

Backend admin API sessiyasi tugagandan keyin boshlanadi (u hozir backend fayllarini o'zgartiryapti).

1. **Backend**: `StaffMember` + migratsiya; `refresh_tokens.staff_id`; login/refresh/me/logout/change-password xodim uchun; `permissions.ts` + `@RequirePermission()` guard; `/staff` CRUD (+ PIN tiklash, faqat egasi); javoblardan tannarxni olib tashlash; audit log'da xodim; vitest testlari (har rol uchun ruxsat matritsasi).
2. **Veb**: `User.permissions`, `can('x')` yordamchi; nav (Foyda, Saqlash, Avvalgi), `CarCosts`, `CarFormPage` olingan narx, sotishdagi foyda maslahati, bekor qilish tugmalari; Sozlamalar → Xodimlar (ro'yxat, qo'shish, rol, PIN tiklash, o'chirish); mock rejimga xodim; vitest.
3. **Mobil**: `AppUser.permissions`; Foyda tab yashirish; `car_costs_card`, `car_form_screen`, `sale_profit_hint`, bekor qilish tugmalari; Profil → Xodimlar; demo adapterga xodim; `flutter test --concurrency=1`.
4. **Tekshiruv**: backend testlari, veb `tsc` + `build`, `flutter test --concurrency=1`; jonli: egasi xodim qo'shadi → sotuvchi kiradi → foyda/tannarx 403 va UI'da yo'q → sotish ishlaydi → xodim o'chiriladi → sessiya yopiladi.

`/admin` veb fayllari, logo/ikonka fayllari va so'm/dollar mavzusiga tegilmaydi.

## 5. Savollar (javob kutilmoqda)

1. Rollar: Egasi + Menejer + Sotuvchi yetarlimi yoki Kassir/Hisobchi ham kerakmi?
2. Sotuvchi mashina qo'sha oladimi? (Qo'shsa, olingan narxni kiritadi — demak tannarxni biladi.)
3. Sotuvchi to'lov qabul qiladimi va Hisobot (kassa/nasiya) ni ko'radimi?
4. Menejer foydani ko'radimi? Bekor qilish/o'chirish faqat egadami?
5. Har sotuv/to'lovda "kim qildi" yozilsinmi; sotuvchi faqat o'z sotuvlarini ko'rsinmi?

## 6. Qarorlar

(Javoblardan keyin to'ldiriladi.)
