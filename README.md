# AvtoHisob

AvtoHisob uchun ilova (Android, iOS, veb): mashina ombori, naqd va nasiya sotuv, to‘lovlarni qabul qilish, qarzdorlar va kassa. Hamma ma’lumot serverda (backend API); telefonda faqat internetsiz ko‘rish uchun nusxa saqlanadi.

## 1. Ishga tushirish

Server manzili kodda yozilmaydi — `env/prod.json` faylidan beriladi (namuna: `env/example.json`):

```json
{ "API_BASE_URL": "https://api.example.uz/api/v1", "WEB_URL": "https://example.uz/" }
```

`WEB_URL` — veb-sayt manzili: "Sotildi" sahifasidagi "Saytda ko‘rish" shu sotuvning shartnomasini (`/clients/<sotuv ID>`) ochadi.

```bash
flutter pub get
flutter test
flutter run --dart-define-from-file=env/prod.json
```

Server ko‘chsa yoki domenga o‘tsa, faqat `env/prod.json` o‘zgaradi va ilova qayta yig‘iladi. Manzilsiz yig‘ilgan ilova DEMO rejimda ishlaydi (ma’lumot faqat telefonda) — shuning uchun Android release yig‘ish `API_BASE_URL` bo‘sh bo‘lsa xato bilan to‘xtaydi (ataylab demo APK: `AVTOHISOB_ALLOW_DEMO=1`).

Dizaynni brauzerda ko‘rish (serverga ulanmaydi, xotiradagi namuna ma’lumot):

```bash
flutter run -d chrome -t test/preview/main_preview.dart
```

Namuna ma’lumotni serverga yuklash tugmasi faqat debug versiyada ko‘rinadi (Sozlamalar).

## 2. Arxitektura

Clean Architecture, holat boshqaruvi: **flutter_bloc** (BLoC + Cubit), bog‘liqliklar: **get_it**.

```
lib/
  main.dart                 DI ni sozlaydi, ilovani ishga tushiradi
  app/                      MaterialApp, ekranlar almashinuvi, pastki/yon menyu
  core/
    di/injection.dart       barcha bog'liqliklar shu yerda ulanadi
    network/                Dio mijozi, token, 401 da yangilash, 429 da kutish, oflayn nusxa
    events/data_changes.dart  yozuvdan keyin ro'yxatlarni yangilash signali
    services/               push (FCM), SMS, ovoz
    error/, theme/, utils/, widgets/
  features/<bo'lim>/        auth, cars, sales, clients, notifications, reminders, report, settings
    domain/                 entity, repozitoriy interfeysi, use case, hisob-kitob (Flutter'siz)
    data/                   API data source, DTO, repozitoriy
    presentation/           ekran, BLoC/Cubit, widget
test/
  core/, data/, domain/, presentation/   unit va widget testlar
  helpers/fakes.dart        xotiradagi soxta repozitoriy
  preview/                  brauzerda ko'rish uchun kirish nuqtasi
```

**Ma’lumot oqimi:** Ekran → Cubit (use case) → Repozitoriy → API. Yozuvdan keyin repozitoriy `changes` signalini beradi, `InventoryBloc` va `SalesBloc` qayta yuklaydi.

**Ishonchlilik:**
- To‘lov ikki marta yozilmaydi: har urinishga `Idempotency-Key` beriladi; javob kelmasa server tekshiriladi, qayta bosilganda avval tekshiriladi.
- Sotuv javobi kelmasa, qayta bosilganda 409 o‘rniga yozilgan sotuv topiladi.
- Server 429 qaytarsa, `x-ratelimit-reset` kutib qayta so‘raladi; ilovaga qaytilganda ma’lumot ko‘pi bilan daqiqada bir marta yangilanadi.
- Server push yuborsa, telefondagi kunlik eslatmalar o‘chadi (bir xabar ikki marta chiqmaydi).
- Server ID lari (UUID) ilovada barqaror raqamga aylanadi: telefonda saqlangan narsa boshqa yozuvga o‘tib qolmaydi.

**Veb:** pasport rasmi yuklanmaydi — ID-karta raqami va JShShIR kiritiladi.

**Backend'dan kutilayotgan ishlar:** HTTPS va domen (iOS uchun majburiy), `POST /notifications/read-all`, `Idempotency-Key` sarlavhasini qo‘llash, PIN uchun urinishlar cheklovi.

## 3. Biznes qoidalari

**Ombor**
- Mashina `stock` (omborda) yoki `sold` (sotilgan) holatida bo‘ladi.
- Omborda bir xil davlat raqamli ikkita mashina bo‘lmaydi.
- Faqat omborda turgan mashinani tahrirlash va o‘chirish mumkin.

**Sotish**
- "Mashina rusumi" ro‘yxatida faqat `stock` holatidagi mashinalar chiqadi.
- Sotish bitta tranzaksiyada bajariladi: `UPDATE cars SET status='sold' WHERE id=? AND status='stock'` + shartnoma + boshlang‘ich to‘lov. Agar mashina allaqachon sotilgan bo‘lsa, hech narsa yozilmaydi. `sales.car_id UNIQUE` bitta mashinani ikki marta sotishni baza darajasida ham taqiqlaydi.
- Sotuv narxi mashina kartochkasidan olinadi, lekin o‘zgartirish mumkin. Shartnomaga yozilgan narx alohida saqlanadi.

**Muddatli to‘lov (foizsiz)**
- Qoldiq = narx − boshlang‘ich to‘lov. Ustama/foiz yo‘q: qoldiq oylarga teng bo‘linadi.
- Oylik to‘lov 1000 so‘mgacha pastga yaxlitlanadi, qoldiq oxirgi oyga qo‘shiladi. Grafik yig‘indisi shartnomaga aniq teng.
- Birinchi to‘lov sanasi tanlanadi (standart: sotuvdan bir oy keyin, ko‘pi bilan 3 oy ichida). Keyingi oylar shu kundan har oy; 31-sana qisqa oylarda oy oxiriga tushadi.
- Sotishdan oldin "Tekshirib tasdiqlang" qadamida oyma-oy jadval (sana, summa, qoladigan qarz) ko‘rsatiladi.

**To‘lovlar**
- Har bir to‘lov alohida yozuv: sana, summa, usul (naqd, karta, o‘tkazma), izoh.
- Qarz, grafik holati va kechikish **saqlanmaydi**, har safar to‘lovlardan hisoblanadi. Ma’lumotlar bir-biriga zid bo‘lib qolishi mumkin emas.
- Oylik to‘lovlar grafikka ketma-ket taqsimlanadi: ortiqcha summa keyingi oyga "qisman" bo‘lib o‘tadi.
- Pul qabul qilish: "qaysi oygacha to‘ladi" tanlanadi (kechikkan oylar avtomatik belgilanadi) yoki boshqa summa kiritiladi.
- Eslatmalar: to‘lov kuni belgilangan vaqtda (standart 09:00) server push yuboradi; push ulanmagan telefonda ilovaning o‘zi eslatadi.
- Muddati o‘tgan va to‘liq yopilmagan oy "kechikkan" hisoblanadi. Kechikish kuni eng eski yopilmagan oydan sanaladi. Bugun to‘lanishi kerak bo‘lgan oy hali kechikkan emas.
- Qarzdan ko‘p summa, sotuvdan oldingi sana yoki kelajak sanasi qabul qilinmaydi.
- Xato kiritilgan oylik to‘lovni o‘chirish mumkin (tasdiqlash bilan). Boshlang‘ich to‘lov o‘chmaydi, kerak bo‘lsa sotuv bekor qilinadi.
- Sotuvni bekor qilish: shartnoma va to‘lovlar bekor qilinadi (serverda tarixda qoladi), mashina omborga qaytadi.

## 4. Build

Android:

```bash
flutter build appbundle --release --dart-define-from-file=env/prod.json
```

Imzolash kaliti: `android/key.properties` (git'ga kirmaydi). Fayl bo‘lmasa release yig‘ish xato bilan to‘xtaydi — debug kalit bilan imzolangan APK keyingi yangilanish ustidan o‘rnatilmaydi (ataylab: `AVTOHISOB_ALLOW_DEBUG_SIGNING=1`). Kalitni yo‘qotmang va zaxiralang: yo‘qolsa ilovani yangilab bo‘lmaydi.

Veb:

```bash
flutter build web --release --dart-define-from-file=env/prod.json
```

iOS (App Store) — Mac va Apple Developer akkaunt kerak:

1. Server HTTPS va domenda bo‘lishi shart (App Store IP manzilli HTTP serverga ruxsat bermaydi).
2. Firebase konsolidan `GoogleService-Info.plist` ni `ios/Runner/` ga qo‘ying (git'ga kirmaydi). Firebase'da APNs kalitini yuklang.
3. Xcode'da `ios/Runner.xcworkspace` → Signing & Capabilities: jamoa, Bundle ID `uz.avtohisob.mobile`, Push Notifications va Background Modes → Remote notifications.
4. Yig‘ish va yuklash:

```bash
cd ios && pod install && cd ..
flutter build ipa --release --dart-define-from-file=env/prod.json
```

Hosil bo‘lgan `build/ios/ipa/*.ipa` ni Transporter orqali App Store Connect'ga yuklang. Mac bo‘lmasa — Codemagic.

## 5. Eslatmalar

- Paketlar Flutter 3.41 bilan mos eng yangi versiyalarda. Qolgan yangilanishlar yangiroq Flutter talab qiladi: `flutter upgrade`, keyin `flutter pub upgrade --major-versions`.
