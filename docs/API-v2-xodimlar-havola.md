# API v2: xodimlar (F1) va mijozga qarz havolasi (F3)

Barcha yo'llar `/api/v1` ostida, javob odatdagidek `{ success, message, data, error }` ichida.

## Kirish va token
- `POST /auth/login` — egasi va xodim uchun bir xil (telefon + 4 xonali PIN). Telefon butun tizimda yagona.
  Xodim javobi: `{ id, name, phone, role: "staff", position, dealership_id, dealership_name, subscription, access_token, refresh_token, expires_in }`.
  Egasida `role: "owner"`.
- Token ichida: `sub` (egasida diler id, xodimda xodim id), `dealership_id`, `role` (`owner` | `staff`).
- `GET /auth/me` — xodimda yuqoridagi profil; egasida qo'shimcha `owner_name`.
- `PUT /auth/change-password` — xodim o'z PIN'ini almashtira oladi (boshqa qurilmalari chiqadi).
- Xatolar: `403 STAFF_BLOCKED` (login, xodim bloklangan), `401 STAFF_BLOCKED` (ishlab turgan sessiya — ilova chiqarishi kerak),
  `403 DEALERSHIP_BLOCKED` / `403 SUBSCRIPTION_EXPIRED` (salon — xodimga ham), `401 SESSION_REVOKED` (PIN tiklangan).
- PIN brute-force bloki (2026-12-02, S-1): bitta raqamga barcha IP'lardan 15 xato → `429 TOO_MANY_ATTEMPTS`, blok o'sib boradi
  15 daqiqa → 1 soat → 24 soat (muvaffaqiyatli kirish yoki 24 soat tinchlik — noldan). Har 429 da `Retry-After` sarlavhasi (soniya)
  va `error.retry_after`; `message` tayyor o'zbekcha matn ("... 1 soatga bloklandi"). Blokda salon egasiga push + ilova ichidagi
  bildirishnoma (`type: "login_locked"`, `data.who`: `owner` | `staff`). Umumiy throttle 429 ham `Retry-After` beradi.
- Ishonchli qurilma: `POST /auth/login` ga ixtiyoriy `refresh_token` (shu qurilmada saqlangani) yuborilsa va u shu raqam
  akkauntiniki, amaldagi bo'lsa — raqam/IP blokidan ozod (begona hujum egasini bloklab qo'ymaydi). Klientlar: chiqishda
  (logout emas, sessiya tugashi/PIN qayta so'ralganda) tokenni saqlab, login'da yuborishi mumkin — ixtiyoriy.
- `POST /sync/import` va `sync` moduli OLIB TASHLANDI (B-1; hech bir klient ishlatmagan) → 404.

## Xodimlar bo'limi (faqat egasi)
| Yo'l | Tana | Javob |
|---|---|---|
| `GET /staff` | — | `[{ id, name, phone, position, is_active, last_login_at, created_at }]` |
| `POST /staff` | `{ name, phone, pin, position? }` | xodim; `409 PHONE_ALREADY_EXISTS`, `422 STAFF_LIMIT_REACHED` (v3: 10 ta FAOL) |
| `PATCH /staff/:id` | `{ name?, position?, is_active? }` | xodim; `is_active:false` — bloklash (sessiyalar va xodim qurilmalari o'chiriladi); `is_active:true` — limit to'la bo'lsa `422 STAFF_LIMIT_REACHED` |
| `POST /staff/:id/reset-pin` | `{ pin }` | `{ ok: true }` |

## Xodim cheklovlari
Xodim tokeni bilan quyidagilar `403 FORBIDDEN_FOR_STAFF`:
`GET /reports/cash`, `/reports/today-payments`, `/reports/month`; `/overheads/*`; `/settings` (GET va PUT);
`POST /sales/legacy`; `POST /sales/:id/cancel`; `POST /payments/:id/void`; `DELETE /cars/:id`; `DELETE /expenses/:id`; `/staff/*`.
`GET /reports/overdue` va `/debtors` xodimga ochiq.

**v3 (2026-12-02) — avvalgi qoida BEKOR:** xodim individual mashina tannarxi, xarajatlari (shu jumladan
"Mashina olingan narxi" yozuvi) va sotuv foydasini KO'RADI. Xodim javobidan faqat salon bo'yicha umumiy kalitlar
(`net_profit`, `gross_profit`, `total_profit`, `overheads_total` va h.k.) olib tashlanadi — ular baribir faqat
egasiga ochiq endpointlarda. `GET /payments` (to'lovlar jurnali) xodimga ochiq — faqat ro'yxat, summa yig'indisi yo'q.
Bildirishnomalar: `login_locked` turi faqat egasiga (xodimning ro'yxati/soni/o'qish/`read-all` ga kirmaydi; push faqat egasi qurilmalariga).

## Kim kiritgani
Sotuv (`GET /sales/:id`, ro'yxat) va to'lovlarda: `created_by: { id, name } | null` (eski yozuvlarda `null`).

## Mashina kartasi (v3) — `GET /cars`, `GET /cars/:id`, `POST/PUT /cars`
Yangi maydonlar (eski maydonlar o'zgarmagan; hammasi backendda, auth'dagi foydalanuvchidan):
| Maydon | Ma'nosi |
|---|---|
| `created_by: { id, name } \| null` | Mashinani omborga qo'shgan (egasi yoki xodim, ism — o'sha paytdagi). Sana — `created_at`. Eski mashinalarda `null` |
| `purchase_price` | "Mashina olingan narxi" xarajatlari yig'indisi (kiritilmagan — `0`) |
| `expenses_total` | Qolgan xarajatlar (ta'mir, hujjat…), olingan narxsiz |
| `cost_total` | Tannarx = `purchase_price + expenses_total` (= `total_expenses`) |
| `total_expenses` | ESKI kontrakt: barcha xarajatlar (olingan narx bilan). **Diqqat:** `purchase_price + total_expenses` — ikki marta hisoblash; `cost_total` ishlating |
| `profit: number \| null` | `sale.price − cost_total`; faqat sotilgan (faol/yopilgan sotuv) va olingan narxi kiritilgan mashinada, aks holda `null`. Nasiyada ham shartnoma narxidan (tushum emas) |
| `sale.sold_by: { id, name } \| null` | Sotgan (sotuvni kiritgan) foydalanuvchi; eski sotuvlarda `null` |
| `sale.status` | `active` \| `closed` |

Misol: olingan narx 10 000 + 300 + 100 + 50 → `cost_total` 10 450; sotuv 12 000 → `profit` 1 550.
`POST /cars`, `PUT /cars/:id` — `AuditLog` (`CAR_CREATE` / `CAR_UPDATE`, kim + o'zgargan maydonlar; sotuvchi pasporti/PINFL/telefon qiymatlari yozilmaydi).

### Rang va probeg (2026-12-03, migratsiya `20261203100000_car_color_mileage`)
| Maydon | So'rov | Javob |
|---|---|---|
| `color` | ixtiyoriy matn, trim, ≤ 30 belgi; `""`/`null` — tozalash | har doim `string`, eski mashinalarda `""` |
| `mileage` | ixtiyoriy butun son (km), 0…2 000 000; `""`/`null` — tozalash; `"120000"` ham qabul | `number \| null`, kiritilmagan bo'lsa `null` |

So'rovda: `POST /cars`, `PUT /cars/:id` (faqat yuborilgan kalit o'zgaradi; sotilgan mashinada ham tahrirlanadi), `POST /sales/legacy` → `car.color`, `car.mileage`.
Javobda: barcha mashina javoblari (`formatCar`) va sotuv javoblaridagi `car` obyekti (`GET /sales`, `GET /sales/:id`, `POST /sales/legacy` …). Xodim ham ko'radi/kiritadi. Xato: `400 VALIDATION_ERROR` — "Rang 30 belgidan oshmasligi kerak", "Probeg manfiy boʻlmasligi kerak", "Probeg 2 000 000 km dan oshmasligi kerak", "Probeg butun son (km) boʻlishi kerak". `CAR_UPDATE` auditida `changes.color`/`changes.mileage`.

## Admin: obuna oyi va narxi (A-1)
| Yo'l | Tana | Javob |
|---|---|---|
| `POST /admin/dealerships` | `{ dealership_name, owner_name?, phone, password, months, price }` — `months` 1–120 butun (majburiy), `price` ≥ 0 butun $ (majburiy) | salon; `paid_until` = bugun (Toshkent) + `months` oy, shu kun oxirigacha |
| `POST /admin/dealerships/:id/subscription` | `{ months, price }` | salon; muddat hozirgi `paid_until` dan (o'tgan yoki cheklanmagan bo'lsa — bugundan) qo'shiladi; `404 DEALERSHIP_NOT_FOUND` |
| `PATCH /admin/dealerships/:id` | `{ paid_until }` — avvalgidek aniq sana | o'zgarmagan |

Salon javobida (ro'yxat ham): `subscription_months`, `subscription_price`, `subscription_at` — oxirgi obuna (eski salonlarda `null`).
Oy qo'shish: oy oxiri qisqartiriladi (31-yanvar + 1 oy = 28/29-fevral). Har obuna `AuditLog`: `ADMIN_CREATE` (`subscription: {months, price, paid_until}`), `ADMIN_SUBSCRIPTION` (`{months, price, from, to}`). Xato: `400 VALIDATION_ERROR`.

## Mijozga qarz havolasi
| Yo'l | Kim | Javob |
|---|---|---|
| `POST /sales/:id/public-link` | egasi, xodim | `{ token, created_at }` (bor bo'lsa — o'sha); bekor qilingan sotuv `409 SALE_CANCELLED` |
| `DELETE /sales/:id/public-link` | egasi, xodim | `{ ok: true }` — eski token darhol ishlamaydi |
| `GET /public/sales/:token` | hamma (login'siz, 20/daq IP) | pastda |

`GET /sales/:id` da ham `public_link: { token, created_at } | null`. Veb manzil: `<WEB_URL>/q/<token>`.

Ochiq javob (faqat shu maydonlar; pasport, telefon, familiya, xarajat, foyda, id'lar yo'q):
```json
{ "dealership_name": "Avto Lux", "buyer_name": "Alisher",
  "car": { "model": "Cobalt", "year": 2022 }, "sale_date": "2026-09-01",
  "price": 12000, "down_payment": 3000,
  "schedule": [{ "number": 1, "due_date": "2026-10-01", "amount": 3000, "paid": 3000, "left": 0, "status": "paid" }],
  "paid_total": 6000, "remaining": 6000,
  "next_due": { "date": "2026-11-01", "amount": 3000 },
  "overdue": { "days": 5, "amount": 3000 },
  "updated_at": "2026-10-01T09:00:00.000Z" }
```
`status`: `paid` | `partial` | `overdue` | `upcoming`. `next_due`/`overdue` bo'lmasa `null`.
Noma'lum/bekor qilingan token, bekor qilingan sotuv, bloklangan yoki obunasi tugagan salon — `404 PUBLIC_LINK_NOT_FOUND`.
