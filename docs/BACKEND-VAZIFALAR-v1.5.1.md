# Backend vazifalari — v1.5.1

Mobil ilovani prod serverga ulab tekshirildi (2026-10-27). Javoblar to'g'ri keladi, `limit=500` ishlaydi.
Ikki joyni tuzatish kerak.

## 1. Nasiya oylik to'lovi teng bo'linsin (kichik summalarda 1 000 ga yaxlitlanmasin)

**Hozir:** narx 10 000, boshlang'ich 5 000, 3 oy → server saqlagan:
`monthly_payment: 1000`, `last_payment: 3000` (jadval: 1 000, 1 000, 3 000).
Oylik 1 000 ga pastga yaxlitlanadi va qolgan hamma pul oxirgi oyga tushadi.

**Kerak:** oylar teng bo'lsin, faqat oxirgi oy bir necha birlik farq qilsin: **1 666, 1 666, 1 668**.

Qoida (mobil ilova `calculatePlan` bilan bir xil):

```
per_month = financed / months
if per_month >= 1 000 000:          // so'm miqyosi
    monthly = floor(per_month / 1000) * 1000
else:                               // kichik summa (dollar va h.k.)
    monthly = floor(per_month)
last = financed - monthly * (months - 1)
```

Tekshiruv:
- 5 000 / 3 → 1 666, 1 666, 1 668
- 5 000 / 2 → 2 500, 2 500
- 170 000 000 / 12 → 14 166 000 × 11, oxirgi 14 174 000 (o'zgarmaydi)

`summary.schedule`, qarz, kechikish va xabarlardagi summa shu jadvaldan olinsin.
Yangi shartnomalar uchun; eskilarini o'zgartirmang (sinov sotuvi "TEST Naqd" ni o'chirsa bo'ladi).

## 2. "To'lov va'dasi" xabarlari endi kerak emas

Mobil ilovadan "to'lashga va'da" olib tashlandi. Server hali ham shunday xabar yuboradi:
`type: due_today`, `title: "Bugun to‘lov vaʼdasi"`, `body: "... to‘lashga vaʼda bergan ..."`.

- `promise_date` bo'yicha kunlik xabar va push yuborilmasin.
- (Ilova bunday xabarni hozircha o'zi yashiradi, lekin push telefonga baribir keladi.)
