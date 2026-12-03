# Google Play va App Store'ga topshirish — AvtoHisob v1.5.0

Ilova kodi tayyor. Quyida — topshirishdan oldin kerakli narsalar va do'kon formalarida nima yozish.

## 0. Avval bajarilishi shart

| # | Ish | Kim | Holat |
|---|---|---|---|
| 1 | Server HTTPS domenda (`https://api.<domen>/api/v1`) | Backendchi | ⏳ |
| 2 | `env/prod.json` da yangi manzil, Android'dagi HTTP ruxsatini o'chirish (pastda) | Mobil | ⏳ (1 dan keyin) |
| 3 | Production bazadan sinov yozuvlarini tozalash | Backendchi | ⏳ |
| 4 | Test dilerlik ochish va sotuv/to'lov/SMS/push'ni haqiqiy telefonda sinash | Siz + mobil | ⏳ |
| 5 | Maxfiylik siyosati saytda ochiq (`docs/privacy.html` → masalan `https://<domen>/privacy`) | Webchi | ⏳ |
| 6 | Do'kon tekshiruvchisi uchun **demo akkaunt** (test dilerlikdagi xodim: telefon + parol) | Backendchi | ⏳ |

`privacy.html` dagi `[KOMPANIYA NOMI]`, `[EMAIL]`, `[TELEFON]`, `[SANA]`, `[SERVER JOYLASHUVI]`, `[MUDDAT]` ni to'ldiring.

**HTTPS tayyor bo'lgach (2-band):**
1. `env/prod.json`: `"API_BASE_URL": "https://api.<domen>/api/v1"`, kerak bo'lsa `"WEB_URL"` ham.
2. `android/app/src/main/res/xml/network_security_config.xml` dagi `45.151.122.12` blokini o'chiring.
3. Qayta yig'ing va bir marta kirib tekshiring.

## 1. Google Play (Android)

**Yig'ish:**
```bash
flutter build appbundle --release --dart-define-from-file=env/prod.json
```
Natija: `build/app/outputs/bundle/release/app-release.aab`. Imzo `android/key.properties` dan olinadi — kalit faylini
(`.jks`) va parolini xavfsiz joyda zaxiralang: yo'qolsa, ilovani yangilab bo'lmaydi.

**Play Console:**
1. Ilova yaratish: nomi "AvtoHisob", tili o'zbek, turi App, bepul.
2. **Avval "Internal testing"** ga yuklang, 3–5 xodim bilan bir necha kun ishlating, keyin Production.
3. Store listing: qisqa tavsif (80 belgi), to'liq tavsif, ikonka 512×512, banner 1024×500, kamida 2 ta telefon skrinshoti.
4. **App access:** "All or some functionality is restricted" → demo akkaunt telefon raqami va parolini yozing.
5. **Content rating:** so'rovnoma — zo'ravonlik/qimor yo'q; natija odatda "3+" / "Everyone".
6. **Target audience:** 18+.
7. **Ads:** No.
8. **Privacy policy:** saytdagi manzil.
9. **Data safety** — javoblar:

| Savol | Javob |
|---|---|
| Ma'lumot yig'iladimi | Ha |
| Shifrlab uzatiladimi | Ha (faqat HTTPS bo'lgach!) |
| Foydalanuvchi o'chirishni so'rashi mumkinmi | Ha (email orqali) |
| Personal info → Name, Phone number | Collected; App functionality, Account management; uchinchi tomonga berilmaydi |
| Personal info → Other info (pasport raqami, JShShIR) | Collected; App functionality |
| Photos | Collected (pasport rasmi); App functionality |
| Financial info → Purchase history (sotuv, to'lovlar) | Collected; App functionality |
| Device or other IDs (push token) | Collected; App functionality |
| Location, Contacts, Web history, Ads ID | Yig'ilmaydi |

## 2. App Store (iPhone)

**Kerak:** Mac + Xcode 16+, Apple Developer akkaunti ($99/yil), Firebase'dan `GoogleService-Info.plist`.

1. Firebase Console → loyiha → iOS ilova qo'shish, Bundle ID: `uz.avtohisob.mobile` → `GoogleService-Info.plist`
   ni `ios/Runner/` ga qo'ying (git'ga tushmaydi).
2. Apple Developer → Keys → **APNs Auth Key** (.p8) yarating va Firebase → Cloud Messaging → iOS ga yuklang
   (aks holda iPhone'ga push kelmaydi).
3. Mac'da:
   ```bash
   flutter pub get
   cd ios && pod install && cd ..
   flutter build ipa --release --dart-define-from-file=env/prod.json
   ```
   Xcode'da `ios/Runner.xcworkspace` → Signing & Capabilities → Team ni tanlang; Push Notifications yoqilgan
   bo'lsin. Yuklash: Xcode Organizer yoki Transporter.
4. App Store Connect:
   - Ilova: nomi "AvtoHisob", Bundle ID yuqoridagi, SKU `avtohisob`.
   - Kategoriya: Business. Yosh: 4+ (so'rovnoma bo'yicha).
   - Skrinshotlar: 6.7" (1290×2796) va 6.5" (1242×2688) — kamida 3 tadan.
   - Privacy Policy URL — saytdagi manzil.
   - **App Privacy** (ma'lumotlar yorliqlari): Contact Info (Name, Phone), Identifiers (Device ID — push),
     Sensitive Info / Other (pasport), Photos, Purchases — hammasi "App Functionality", "Linked to user",
     **Tracking: No**.
   - **App Review Information:** demo akkaunt (telefon + parol) va izoh:
     "Ilova avtosalon xodimlari uchun. Akkauntlarni diler beradi, ilovada ro'yxatdan o'tish yo'q."
   - Export compliance: Info.plist'da `ITSAppUsesNonExemptEncryption = false` — savol chiqmaydi.
5. Avval **TestFlight** da xodimlar bilan sinang, keyin "Submit for Review".

**Apple rad etishi mumkin bo'lgan joylar:**
- Demo akkaunt ishlamasa yoki server o'chiq bo'lsa — darhol rad. Ko'rib chiqish paytida server ishlab tursin.
- HTTP server — ulanmaydi (shuning uchun HTTPS shart).
- "Faqat bitta kompaniya uchun" ilova (Guideline 3.2) — agar bitta diler uchun bo'lsa, Apple "Unlisted app" yoki
  "Custom App (Apple Business Manager)" ni talab qilishi mumkin. Bir nechta dilerga xizmat qilsa — oddiy chiqariladi.
  Tavsifda "avtosalonlar uchun" deb yozing.

## 3. Har yangi versiyada

1. `pubspec.yaml` → `version: 1.5.1+16` (oxirgi raqam har safar oshadi), `lib/core/constants/app_info.dart` → `version`.
2. `flutter analyze` va `flutter test` toza.
3. Yig'ish (yuqoridagi buyruqlar), avval Internal testing / TestFlight.
