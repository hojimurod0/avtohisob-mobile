# AvtoHisob — "Akmal akaning daftari" (hikoya formatidagi Reels)

Format: vertikal 9:16, ~50 soniya, o'zbekcha ovoz + subtitr + musiqa.
Uslub: kino uslubidagi 2D multik (aniq konturlar, dramatik yorug'lik: iliq sariq va sovuq ko'k kontrasti).
Qoida: brend faqat hikoyaning ikkinchi yarmida chiqadi. Birinchi yarmi — muammo va hissiyot.

Qahramon (to'qima, real odam emas): **Akmal aka** — 40 yoshlar atrofida, Toshkentdagi kichik avtosalon egasi.

---

## Qanday ishlaymiz

1. **ChatGPT yoki Gemini'da** avval 0-promptdan qahramon rasmini yasang. Eng yoqqanini saqlang.
2. Har bir sahna uchun shu qahramon rasmini yuklab, sahna promptini yozing va boshiga **"Use the same character as in the attached image."** deb qo'shing. Shunda Akmal aka barcha sahnalarda bir xil chiqadi.
3. Har bir rasm **vertikal (9:16)** bo'lsin. Fayllarni `qollanma-video/hikoya/rasmlar/` papkasiga `01.png`, `02.png` ... `10.png` deb saqlang.
4. Qolganini men qilaman: kamera harakati, o'tishlar, ovoz, subtitr, musiqa, ovoz effektlari.

Telefon ekrani ko'rinadigan sahnalarda (07, 08, 09) AI chizgan ekran emas, **ilovaning haqiqiy skrinshotlari** qo'yiladi. AI ekrandagi yozuvlarni buzib chizadi.

## Umumiy uslub (har bir promptning boshiga qo'shiladi)

```
Vertical 9:16 cinematic 2D cartoon illustration, clean bold outlines, semi-realistic proportions, expressive face, dramatic cinematic lighting with warm amber vs cool blue contrast, detailed background, modern animated-documentary look, no text, no letters, no logos.
```

## 0 — Qahramon (avval shuni yasang)

```
[UMUMIY USLUB] Character design of Akmal, a 42-year-old Uzbek car dealer from Tashkent: short black hair with a little grey at the temples, neat short beard, warm brown eyes, slightly tired but kind face, navy blue jacket over a white shirt, no tie, a silver wristwatch. Front view, waist-up, neutral light-beige background.
```

---

## Sahnalar

| # | Vaqt | Ovoz (o'zbekcha) | Kamera |
|---|---|---|---|
| 01 | ~6s | Akmal aka o'n ikki yil mashina sotdi. Lekin bir kuni hammasidan ayrilishiga sal qoldi. | Sekin yaqinlashadi (zoom in) |
| 02 | ~5s | U mashinalarni nasiyaga sotardi. Hamma hisob bitta daftarda edi. | Chapdan o'ngga suriladi |
| 03 | ~4s | Kim qancha to'ladi, kim qancha qarz — hammasi shu sahifalarda. | Daftarga yaqinlashadi |
| 04 | ~2s | Bir kuni daftar yo'qoldi. | Tez yaqinlashish + chayqalish |
| 05 | ~6s | Mijoz qo'ng'iroq qildi: "Men hammasini to'laganman." Akmal aka isbotlay olmadi. | Yuzga sekin yaqinlashadi |
| 06 | ~6s | O'sha kecha u bitta savol haqida o'yladi: hisob daftarda emas, telefonda tursa-chi? | Sekin uzoqlashadi (zoom out) |
| 07 | ~4s | Endi har bir mashina, har bir to'lov AvtoHisobda. | Rasm → ilova skrinshoti |
| 08 | ~6s | To'lov kuni kelsa — bir tugma bilan eslatma ketadi. Mijoz qarzini telefonida ko'radi. | Rasm → ilova skrinshoti |
| 09 | ~5s | Oy oxirida esa eng muhim savolga aniq javob bor: qancha foyda qildim? | Rasm → hisobot skrinshoti |
| 10 | ~5s | AvtoHisob. Daftarni yoping — hisobni telefonda yuriting. | Logo, sekin yaqinlashadi |

---

## Rasm promptlari

Har birining boshiga **[UMUMIY USLUB]** matnini va "Use the same character as in the attached image." jumlasini qo'shing.

**01 — Hook: tunda, daftar ustida**
```
Akmal sits alone at a small desk in his car dealership office late at night, head resting on one hand, staring worriedly at an old paper notebook full of handwritten numbers. A single warm desk lamp lights his face; behind him a window shows dark parked cars under cold blue streetlights.
```

**02 — Kunduz, mashina bozori, nasiyaga sotuv**
```
Daytime at a busy outdoor car lot in Tashkent, rows of white and silver sedans. Akmal smiles and shakes hands with a young customer next to a white sedan, holding a thick paper notebook under his other arm. Bright warm sunlight, cheerful mood.
```

**03 — Daftar yaqindan**
```
Close-up top-down view of an open, worn paper notebook on a wooden desk: messy handwritten columns of numbers, crossed-out amounts, sticky notes, a pen and a calculator beside it. Akmal's hand is turning a page. Warm desk-lamp light. The handwriting is illegible scribbles, no readable text.
```

**04 — Daftar yo'qoldi**
```
Akmal in panic searching his office: desk drawers pulled open, papers flying in the air, a coffee cup knocked over, his eyes wide with shock. Dramatic tilted camera angle, harsh warm light with deep shadows.
```

**05 — Qo'ng'iroq**
```
Close-up of Akmal holding a phone to his ear, eyebrows raised in disbelief, mouth slightly open, sweat on his forehead. A blurred office behind him. Cold, uneasy lighting.
```

**06 — Tungi o'ylash**
```
Night. Akmal stands alone in his empty car lot under a single tall streetlight, hands in his jacket pockets, looking down at his smartphone with a thoughtful face. Cold blue night, soft fog, the glow of the phone lighting his face from below. Wide shot, he is small in the frame.
```

**07 — Ilovaga mashina qo'shish**
```
Next morning, bright and fresh. Akmal stands next to a silver sedan on his car lot, confidently tapping on his smartphone, a calm half-smile. Warm golden morning sunlight. The phone screen faces away from the viewer.
```

**08 — Mijoz qarzini telefonda ko'radi**
```
A young customer sits on a sofa at home in the evening, looking at his smartphone and nodding, relaxed expression. Cozy warm living-room light. The phone screen faces away from the viewer.
```

**09 — Oy oxiri, mamnun**
```
Akmal leans back in his office chair, smiling with relief, holding his smartphone, the closed old paper notebook lying aside on the desk. Warm golden evening light through the window, calm and successful mood.
```

**10 — Yakun (logo uchun fon)**
```
Wide shot of Akmal's tidy car dealership at golden hour: clean rows of cars, warm sunset sky, Akmal walking toward the cars from behind. Leave the upper third of the image calm and empty (sky) for a logo.
```
