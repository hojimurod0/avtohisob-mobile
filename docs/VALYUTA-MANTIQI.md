# So'm va dollarda savdo: taklif qilinayotgan mantiq

Holat: **RAD ETILDI (2026-12-01).** Foydalanuvchi qarori: tizim faqat dollarda ishlaydi, so'm qo'shilmaydi. Quyidagi taklif faqat tarix uchun saqlanadi.

## Asosiy qoida
Har bir yozuv (mashina, sotuv, to'lov) **o'z valyutasida** saqlanadi. Hech narsa jimgina almashtirilmaydi.
Kurs faqat valyutalar aralashganda ishlatiladi va **o'sha yozuvning o'zida eslab qolinadi**, shunda keyin kurs o'zgarsa ham eski hisob buzilmaydi.

## 1. Mashina olish
- Olingan narx: summa + valyuta (USD yoki so'm).
- So'mda olingan bo'lsa, shu kundagi kurs ham yoziladi (masalan 12 650). Foyda hisobi shu kursdan foydalanadi.

## 2. Sotuv (shartnoma)
- Shartnoma **bitta valyutada** tuziladi: narx, boshlang'ich to'lov va oylik to'lovlar shu valyutada (ko'pincha dollar).
- Shartnoma valyutasi sotuv paytida tanlanadi.

## 3. To'lov qabul qilish
- Mijoz istalgan valyutada to'lashi mumkin: dollar yoki so'm.
- Shartnoma dollarda, mijoz so'mda to'lasa: diler **o'sha kunning kursini** kiritadi (standart — Sozlamalardagi bugungi kurs).
  Masalan: 12 650 000 so'm ÷ 12 650 = $1 000. Qarzdan $1 000 ayriladi.
- To'lov yozuvida uchta narsa saqlanadi: to'langan summa va valyuta, kurs, shartnoma valyutasidagi ekvivalenti.
  Backendda ekvivalent uchun `contract_amount` maydoni allaqachon bor.

## 4. Hisobotlar (savoling javobi)
- **Kassa ikkiga bo'linadi:** "Dollar kassa" va "So'm kassa" — pul haqiqatda shunday turadi, shuning uchun alohida ko'rinadi.
- Pastda bitta qo'shimcha qator: "Jami ≈ $X (kurs 12 650)". Bu **taxminiy** deb belgilanadi va kursi ko'rsatiladi.
- Hech qaysi ro'yxatda valyutalar belgisiz aralashmaydi: har bir summa yonida `$` yoki `so'm` turadi.

## 5. Foyda
- Foyda **sotuv valyutasida** hisoblanadi.
- Mashina so'mda olingan, dollarda sotilgan bo'lsa: olingan narx mashinada saqlangan kurs bilan dollarga o'giriladi.
- Qarz boshqa valyutada yopilgan bo'lsa, kurs farqi alohida ko'rsatilishi mumkin ("kurs farqi: +$40") — xohlasangiz.

## 6. Sozlamalar
- Standart valyuta (dollar yoki so'm).
- Bugungi kurs (qo'lda kiritiladi; sana bo'yicha tarixi saqlanadi).

## Sizdan kerakli javoblar
1. Shartnoma ko'pincha qaysi valyutada: dollar, so'm yoki ikkalasi ham?
2. Mijoz so'mda to'lasa, kursni kim belgilaydi: diler har to'lovda kiritadimi yoki Sozlamalardagi bitta kurs yetadimi?
3. Foyda faqat dollarda kerakmi yoki so'mda ham?
4. Hisobotda "taxminiy jami" kerakmi, kerak bo'lsa qaysi kurs bilan?

## Ish hajmi (taxminan)
- Backend: schema (mashina, sotuv, to'lov, sozlamalar) + migratsiya + hisobotlar.
- Veb: summa kiritish va ko'rsatish (valyuta belgisi), kassa ikkiga bo'linishi, kurs maydoni.
- Mobil: xuddi shu o'zgarishlar. Demo rejimda ham.
