# 5-bosqich — Flutter mobil (PART 4)

Sana: 2026-12-02. Usul: faqat o'qish (`grep`, `sed -n`, `wc -l`, `git log/status`, APK ichidagi satrlar). Ko'rilgan holat — **ishchi daraxt** (`docs/qollanma-video` branch, 122 ta o'zgartirilgan + ~54 ta commit qilinmagan yangi fayl `lib/`/`test/` da). Loyiha fayllari o'zgartirilmagan. Xarita — `01-kashfiyot.md`; backend/veb topilmalari (B-, L-, S-, W-) qayta tahlil qilinmagan, faqat mobil tomoni bilan bog'langan.

## Bajarilgan buyruqlar (haqiqiy natija)

| Buyruq | Natija |
|---|---|
| `flutter --version` | Flutter 3.41.6 (stable), Dart SDK `>=3.8.0` |
| `flutter analyze --no-pub` (ildizda) | **No issues found!** (49.6 s; `strict-casts`, `strict-raw-types`, `prefer_const_*`, `use_build_context_synchronously` yoqilgan) |
| `unzip -p release/AvtoHisob-{1.0.0,1.5.3}.apk lib/arm64-v8a/libapp.so \| strings \| grep …` | Ikkala APK'da `sync/import` va `car_ids` satri **yo'q**; `Idempotency-Key` **bor** |
| `git log --all -S"sync/import"` | Faqat stash-commit `8680b36` dagi eski hujjat (`docs/BACKEND_TZ.md`) — kodda hech qachon bo'lmagan |
| `.g.dart` va manba fayllari vaqt belgisi | 6/6 da generatsiya manbadan yangi (eskirgan emas) |

Ishga tushirilmagan: `flutter test` (6-bosqich), `dart run build_runner build` (fayllarni qayta yozadi — audit qoidasi bo'yicha taqiqlangan; generatsiya qayta tiklanishi 6-bosqichda vaqtinchalik nusxada tekshirilsin), qurilmada jonli sinov.

## 1. Qisqa xulosa

Mobil ilova — loyihaning eng yetuk qismi: Clean Architecture (`features/<f>/{data,domain,presentation}`), 17 ta BLoC/Cubit (12 ta holat `Equatable`), use case'lar, `guardApi` bilan xatolarni domen xatosiga aylantirish, `AuthInterceptor` da bitta-parvozli (single-flight) refresh, to'lovda `Idempotency-Key` + "noaniq" holatni tekshirish, faqat HTTPS (`network_security_config`), release'ni debug kalit/demo bilan yig'ishni Gradle'da to'xtatish, debug-only va maxfiy maydonlari yashirilgan log. Static analiz toza.

**P0 yo'q.** Asosiy xavf — katta ma'lumotga tayyorlik:
- **P1 (M-1):** har o'zgarishda (to'lov, xarajat, rasm) va har qayta ochilishda (1 daqiqadan keyin) **butun portfel** — barcha mashinalar, shartnomalar va 2000-yildan beri barcha to'lovlar — sahifama-sahifa qayta yuklanadi. Throttle chelagi **salon bo'yicha umumiy** (100 so'rov/daqiqa: egasi + barcha xodimlar + veb). ~1 000 shartnomali salonda bir yuklash ~28 so'rov → 3–4 faol telefon chelakni to'ldiradi, POST (to'lov) 429 bilan qaytadi (POST qayta urinilmaydi). 200 sahifadan keyin (100 000 yozuv) ro'yxat **jim kesiladi** → qarz noto'g'ri. Bu veb W-1 ning mobil ekvivalenti.
- **P2:** foyda sahifasida har mashinaga alohida `GET /cars/:id/expenses` (N+1), vaholanki backendda `GET /expenses?car_ids=` (≤200) bor va veb uni ishlatadi (M-2); shaxsiy ma'lumot (pasport raqami, JSHSHIR, pasport rasmlari) telefonda shifrlanmagan, sessiya tugaganda/xodim bloklanganda o'chirilmaydi, Android auto-backup'ga tushadi (M-3); olingan narx DELETE+POST atomik emas va S-2 tuzatishi xodim oqimini buzadi (M-4); moliyaviy hisob klientda, server `summary` ishlatilmaydi (M-5).

## 2. Oldingi bosqich savollariga javoblar

| Savol (manba) | Javob | Dalil |
|---|---|---|
| Eski APK `sync/import` ni chaqiradimi? (02 §7, B-1) | **Yo'q** (1.0.0 va 1.5.3 APK, git tarixi). Faqat demo adapter'da `/sync` "xodimga taqiq" ro'yxatida. AvtoDiler davridagi (bu repodan oldingi) APK'lar tekshirilmagan — tasdiqlanmagan qism. B-1 ni olib tashlash mobil uchun xavfsiz. | `core/demo/demo_staff.dart:75`, APK satrlari |
| Logout'da `DELETE /devices/:token`? (03 §7, S-5) | **Ha**, qo'lda chiqishda (token hali amal qilganda). Lekin sessiya tugaganda / `STAFF_BLOCKED` da chaqirilmaydi va FCM token o'chirilmaydi → bloklangan xodim telefoni push olishda davom etadi. Klient buni tuzata olmaydi (token yaroqsiz) — S-5 ni backend bloklashda `DeviceToken` larni o'chirib hal qilishi kerak. | `core/di/injection.dart` (`Logout(sl(), () => sl<UnregisterPushDevice>()())`), `notification_usecases.dart:63-80`, `auth_interceptor.dart:54-58` |
| Xodim push ro'yxatdan o'tkazadimi? | **Ha**, rolga qaramay `_enterHome` da har kim `POST /devices`. | `app/app.dart:171-180` |
| Refresh va parallel refresh (S-7) | Bir jarayonda bitta refresh (`_refreshing ??=`), tarmoq/5xx xatosida sessiya yopilmaydi, 400/401/403 da yopiladi. S-7 (qayta ishlatishni aniqlash) qo'shilsa mobil mos keladi. Kichik xavf: refresh javobi yo'lda yo'qolsa server tokenni almashtirgan, telefon eskisini saqlaydi → keyingi refresh 401 → qayta login. | `auth_interceptor.dart:60-112` |
| PIN ekranida qo'shimcha cheklov? (S-1) | **Yo'q** (va bo'lishi shart emas — himoya serverda). Muhim: PIN klientda **qattiq 4 xona** — S-1 ni 6 xonali PIN bilan tuzatish o'rnatilgan APK'larni buzadi (M-8). | `auth_validation.dart:15-20`, `login_screen.dart:231` |
| Mobil butun portfelni yuklaydimi? (04 §9, W-1) | **Ha** — M-1. | `api_client.dart:86-118` |
| To'lovda `Idempotency-Key`? (W-3) | **Ha**, UUID v4, qayta urinishda o'sha kalit; javob kelmasa serverdagi to'lovlar solishtiriladi. Backend 24 soatlik oyna bilan qo'llaydi. Kamchilik — M-9. | `remote_sales_repository.dart:150-206`, backend `payments-create.ts:65-73` |
| Olingan narx qanday saqlanadi? (W-4/S-2) | Vebdagidek: eski "Mashina olingan narxi" xarajatlari DELETE, keyin POST — atomik emas. Xodim **yangi mashina** qo'shganda olingan narxni kirita oladi. M-4. | `costs_usecases.dart:77-94`, `car_form_screen.dart:311` |
| Qarzni o'zi hisoblaydimi? (W-2) | **Ha**, `summarizeSale` to'lovlardan; server `summary` ataylab ishlatilmaydi; `/sales/preview` chaqirilmaydi. M-5. | `sale_dto.dart:27-28`, `sales_bloc.dart:136-147` |

## 3. Arxitektura (4.1)

- **Tuzilma:** feature-first + Clean Architecture qatlamlari 10 ta feature'da (`auth, cars, clients, costs, notifications, reminders, reports, sales, settings, staff`). `clients` va `reports` da `data` qatlami yo'q — ular `SalesBloc`/`InventoryBloc` holatidan hisoblaydi (to'g'ri, ortiqcha qatlam yo'q).
- **DI:** `get_it` qo'lda (`core/di/injection.dart`, 154 qator): core → data source → repository → use case. `registerFactory` use case'lar uchun, `LazySingleton` repozitoriylar uchun. `Injectable` kerak emas — ro'yxat kichik va o'qilishi oson; generatsiya qo'shish foyda bermaydi.
- **Mantiq UI'dan ajratilgan:** hisob-kitob `domain/logic/*.dart` da sof funksiyalar (`installment.dart`, `costs.dart`, `client_filters.dart`), testlari bor. Ekranlar faqat `AppFailure.message` ko'radi (`api_guard.dart`).
- **Ortiqcha murakkablik:** `IdRegistry` (UUID ↔ int xesh xaritasi, `json_parsers.dart:11-58`) — eski lokal-baza davridan qolgan moslashtiruvchi qatlam: barcha entity'lar `int id`, so'rovda `toUuid()`. Ishlaydi va testlangan (`test/data/id_registry_test.dart`), lekin global holat va noaniq xatolar manbai (M-11).
- **Demo rejim:** `core/demo/` — Dio adapter darajasida soxta server; `API_BASE_URL` bo'sh yig'mada yoqiladi. Android release'da Gradle to'xtatadi, iOS'da bunday himoya yo'q (M-14).

## 4. State (4.2)

- 17 ta BLoC/Cubit, eng kattasi `sell_cubit.dart` 335, `notifications_cubit.dart` 322 qator — "katta BLoC" muammosi yo'q. Murakkab oqim (`AuthBloc`, `SalesBloc`, `InventoryBloc`) — Bloc, qolgani — Cubit; aralash yechim (Provider/Riverpod/setState-holat) yo'q.
- Holatlar `Equatable` (12/13); `NotificationsState` `Equatable` emas (`notifications_cubit.dart:21`) — har `emit` qayta quradi (P3).
- Loading/ready/failure holatlari bor (`LoadStatus`), xatoda oldingi ma'lumot saqlanadi (`sales_bloc.dart:148-157`) — yaxshi.
- Bir vaqtdagi event'lar: `_loading/_again` bayrog'i bilan qayta yuklashlar birlashtiriladi; `SharedLoad` bir xil o'qish so'rovlarini bitta tarmoq so'roviga qo'shadi (`data_changes.dart`). `bloc_concurrency` o'rniga qo'lda — ishlaydi, testlangan (`test/core/shared_load_test.dart`).
- Dispose: BLoC'lardagi obunalar `close()` da bekor qilinadi; `app.dart` `_subs` ni tozalaydi. `RegisterPushDevice` ning `onTokenRefresh` obunasi hech qachon bekor qilinmaydi (logout'dan keyin ham ishlaydi) — M-7.
- Asosiy kamchilik — global `DataChanges` signali: **har qanday** yozuv `SalesBloc` va `InventoryBloc` ni to'liq qayta yuklaydi (M-1).

## 5. Kod generatsiyasi (4.3)

- `json_serializable` 6 ta DTO'da (`auth, car, car_photo, expense, sale, settings`), `part '*.g.dart'` to'g'ri, `@JsonKey(fromJson: …)` bilan xavfsiz parserlar (`intFrom`, `dateOrNull`). Generatsiya fayllari manbadan yangi; qo'lda tahrir izi topilmadi. `car_photo_dto.g.dart` (va manbasi) hali git'da yo'q.
- 3 ta DTO qo'lda (`overhead_dto.dart`, `notification_dto.dart`, `staff_dto.dart`) — kichik, lekin uslub aralash (P3).
- CI'da `build_runner` tekshiruvi yo'q (mobil CI umuman yo'q).
- **Freezed/Injectable:** joriy qilish tavsiya etilmaydi. Holatlar `Equatable` + qo'lda `copyWith` bilan yetarli; Freezed build vaqtini va bog'liqlikni oshiradi, ~17 holat uchun foyda kam. Faqat yangi katta holatlar paydo bo'lsa qayta ko'rilsin.
- Pul maydonlari `int` (backend `BigInt`) — tiyin yo'q, aniqlik yo'qolmaydi; `intFrom` kasr qismni kesadi, lekin backend kasr yubormaydi (`schema.prisma` `BigInt`).

## 6. API/Data (4.4)

- Dio: bitta `ApiClient`, interceptor'lar tartibi: `AuthInterceptor` → `RateLimitRetryInterceptor` (faqat GET, 3 marta, `x-ratelimit-reset` ≤20 s) → debug log. Timeout 20 s (connect/send/receive).
- Konvert `{success,data}` ochiladi, xatolar turlangan (`ValidationException`, `ConflictException`, `TooManyRequestsException`…), `FORBIDDEN_FOR_STAFF`, `STAFF_BLOCKED`, `DEALERSHIP_BLOCKED`, `SUBSCRIPTION_EXPIRED` alohida.
- Offline: GET javoblari `OfflineCache` ga (fayl), tarmoq xatosida nusxa qaytariladi va "Internet yo'q" banneri. Yozuvlar offline navbatga qo'yilmaydi — to'g'ri (moliyaviy amallar faqat onlayn).
- Takroriy tranzaksiya himoyasi: to'lov — `Idempotency-Key` + `_findWritten`; sotuv — 409/timeout'da "shu mashina + shu xaridor" bo'yicha qidirish (`remote_sales_repository.dart:102-145`); sotuvda kalit yo'q (backend sotuvda mashina holati bilan himoyalangan — 409).
- So'rovni bekor qilish (`CancelToken`) ishlatilmaydi — ekran yopilsa ham yuklash davom etadi (P3, amalda zararsiz).
- Backend kontrakti: endpointlar `api_endpoints.dart` da bitta joyda. Ishlatilmaydigan: `/clients`, `/debtors`, `/sales/preview`, `/payments/:id/receipt`, `/reports/*` (mobil o'zi hisoblaydi). Ishlatilishi kerak bo'lgan, lekin ishlatilmayotgan: `GET /expenses?car_ids=` (M-2).

## 7. Katta ma'lumot (4.5)

- Server pagination faqat **bildirishnomalarda** haqiqiy (sahifa + `hasMore`). Mashinalar, shartnomalar, to'lovlar — `getAll` bilan hammasi xotiraga (M-1).
- Ro'yxat render'i: mashinalar va mijozlar — `LazySliverList` (`responsive.dart:105`, builder asosida, bosqichma-bosqich); qarzdorlar (`debtors_list.dart:86-119`) va foyda mashinalari (`profit_cars_screen.dart:51`) — oddiy `ListView(children: [...])`, hammasi birdan quriladi (M-12).
- Rasmlar: kamera/galereya 1600 px, sifat 85 (`device_photo_repository.dart:23-25`) — yaxshi. Mashina rasmlari: xotirada 24 ta FIFO kesh, diskda kesh yo'q, 52 px eskiz ham to'liq o'lchamda dekod qilinadi (M-6).
- Hisob-kitob: har qayta yuklashda barcha shartnomalar uchun `summarizeSale` UI izolyatida (`sales_bloc.dart:144`); `OfflineCache` butun xaritani har 1 s da `jsonEncode` qiladi (`offline_cache.dart:42-50`) — katta portfelda kadr tushishi (M-13). `compute`/`Isolate` hech qayerda ishlatilmaydi.
- Backend hamkorligi: indeks/pagination backendda bor (02, 03); mobil ularni ishlatmaydi — tor joy klientda.

## 8. Xavfsizlik (4.6)

- Tokenlar `flutter_secure_storage` da (Keystore/Keychain/DPAPI), xotirada ham; buzilgan kalit omborida qayta login (`token_storage.dart:21-31`). ✓
- Aloqa: Android `cleartextTrafficPermitted="false"`, iOS ATS, Gradle release'da `https://` majburiy (`build.gradle.kts:46-48`). Sertifikat pinning yo'q (P3, ixtiyoriy).
- Release: `key.properties` gitignore'da, yo'q bo'lsa release yig'ma to'xtaydi (1-bosqich §12 #5 — ishchi daraxtda **yopilgan**, lekin commit qilinmagan).
- Log: `ApiLoggingInterceptor` faqat `kDebugMode`; parol/PIN/token maydonlari yashiriladi; pasport raqami/JSHSHIR yashirilmaydi (faqat debug, P3).
- Ruxsatlar minimal (INTERNET, POST_NOTIFICATIONS, BOOT_COMPLETED, VIBRATE; iOS kamera/galereya izohlari bor).
- Auth hayot sikli: `STAFF_BLOCKED` va h.k. da tokenlar darhol o'chadi ✓; lekin lokal shaxsiy ma'lumot o'chmaydi (M-3), push davom etadi (M-7). Rol noma'lum bo'lsa UI egasi deb oladi (M-10).

## 9. Tezlik (4.7)

- Ishga tushish: `configureDependencies` faqat tokenlarni o'qiydi; splash'dan keyin uchta parallel yuklash (mashinalar, shartnomalar+to'lovlar, bildirishnomalar). Kichik salonda tez; katta salonda M-1 bilan cheklanadi.
- Rebuild: `context.select` (`watchIsOwner`), `Equatable` holatlar — yaxshi. `NotificationsState` istisno.
- Fon: kunlik eslatmalar `flutter_local_notifications` + `Asia/Tashkent` (`local_reminder_scheduler.dart:37`); qolgan sana hisoblari qurilma vaqtida (`today()`) — telefon vaqti noto'g'ri bo'lsa "kechikkan" noto'g'ri (P3, 6-bosqich moslik matritsasida).
- Lifecycle: qayta ochilganda (≥1 daqiqa) va yarim tunda to'liq yangilash (`app.dart:252-265`).

## 10. Topilmalar

### M-1 (P1) — Har o'zgarish va har qayta ochilishda butun portfel qayta yuklanadi; salon bo'yicha umumiy throttle; 100 000 dan keyin jim kesish
- **Joy:** `core/network/api_client.dart:86-118` (`getAll`, `page >= 200`), `features/sales/data/repositories/remote_sales_repository.dart:92` (`from: '2000-01-01'`), `features/sales/presentation/bloc/sales_bloc.dart:106,136-147`, `features/cars/presentation/bloc/inventory_bloc.dart:65`, `app/app.dart:252-265`; backend `common/guards/custom-throttler.guard.ts:20-21` (`user:${dealershipId}`), `THROTTLE_LIMIT` 100.
- **Izoh:** `DataChanges.notify()` har yozuvdan keyin chaqiriladi → `SalesBloc` `getSales()` (barcha holatlar, 500/sahifa) + `getPayments()` (barcha to'lovlar 2000-yildan) + `InventoryBloc` `getCars()`. Sahifalar ketma-ket. Ilova fondan qaytganda (≥1 daqiqa) ham shu. `RateLimitRetryInterceptor` faqat GET'ni qayta yuboradi; bir vaqtdagi POST `/sales/:id/payments` 429 bilan foydalanuvchiga xato bo'lib qaytadi.
- **Ildiz sabab:** qarz/kechikish klientda hisoblanadi (M-5) → klientga barcha to'lovlar kerak; inkremental yangilash (`updated_since`) yoki server agregatlari yo'q.
- **Ta'sir:** 1 000 shartnoma × ~12 to'lov ≈ 12 000 to'lov → bir yuklash ≈ 2 + 2 + 24 = 28 so'rov. Egasi + 3 xodim ilovani qayta ochsa yoki bir nechta to'lov kiritsa — 100/daqiqa chelak to'ladi, to'lov kiritish xato beradi. 50 000 to'lovda bitta yuklash 100 so'rov (chelakning o'zi). 100 000 dan ortiq yozuvda ro'yxat ogohlantirishsiz kesiladi → to'lovlar yo'qolgan ko'rinadi → qarz oshib ko'rinadi. Xotira va `summarizeSale` CPU yuki ham chiziqli o'sadi.
- **Tavsiya (kichik qadamlar):** (1) yozuvdan keyin faqat ta'sirlangan obyektni yangilash (to'lov → `GET /sales/:id/payments` + shu shartnoma), to'liq qayta yuklashni olib tashlash; (2) qayta ochilishdagi oraliqni 5–10 daqiqaga ko'tarish; (3) backendda `updated_since` bilan inkremental `GET /payments` yoki ro'yxatda server `summary` (qarz, kechikish) — keyin to'lovlar faqat shartnoma ochilganda; (4) `page >= 200` da jim kesish o'rniga xato/ogohlantirish; (5) throttle'ni foydalanuvchi bo'yicha yoki yozuv/o'qish uchun alohida chelak (backend, 6-bosqich bilan).
- **Tekshirish:** 1 000 shartnoma + 12 000 to'lov seed, 3 qurilma; bir to'lov kiritilganda serverga ketgan so'rovlar soni (`request-logger`) va 429 lar; 100 001 to'lovda ro'yxat soni.

### M-2 (P2) — Foyda sahifasida har mashina uchun alohida xarajat so'rovi (N+1)
- **Joy:** `features/costs/domain/usecases/costs_usecases.dart:23-48` (`LoadCarsExpenses`, 4 parallel), `features/costs/data/datasources/expenses_remote_data_source.dart:20`; backend `cars.controller.ts:118-129` (`GET /expenses?car_ids=a,b,c`, ≤200); veb `frontend/src/api/remote.ts:167` uni ishlatadi.
- **Izoh:** `needsExpenses` — `total_expenses > 0` bo'lgan har mashina (olingan narx ham xarajat, ya'ni deyarli hammasi). Xato `catch (_) {}` bilan yutiladi → tannarx "noma'lum", foyda to'liq emas, foydalanuvchiga aytilmaydi.
- **Ta'sir:** 300 mashina → 300 so'rov → salonning daqiqalik chelagi 3 marta to'ladi; foyda ekrani daqiqalab ochiladi va shu paytda xodimlarning so'rovlari 429 oladi.
- **Tavsiya:** `getExpensesForCars(carIds)` — 200 talik bo'laklar bilan bulk endpoint; muvaffaqiyatsiz bo'laklarni UI'da ko'rsatish.
- **Tekshirish:** 300 mashinali seed'da foyda ekrani ochilganda so'rovlar soni (kutilgan: 2).

### M-3 (P2) — Telefondagi shaxsiy ma'lumot himoyalanmagan va sessiya tugaganda o'chirilmaydi
- **Joy:** `core/network/offline_cache.dart` (`offline_cache.json`, ochiq JSON: shartnomalar — xaridor ismi, telefoni, `passport_number`, `passport_pinfl`; to'lovlar); `features/sales/data/repositories/device_photo_repository.dart:28-32` (pasport rasmlari `ApplicationDocuments/photos/`); `passport_photo_store.dart` (yo'llar `SharedPreferences` da); `auth_interceptor.dart:54-58,80-84` (sessiya yopilganda faqat tokenlar o'chadi); `auth_repository_impl.dart:76-87` (`OfflineCache.clear()` faqat qo'lda chiqishda); `android/app/src/main/AndroidManifest.xml` (`allowBackup` berilmagan → default `true`).
- **Ta'sir:** bloklangan yoki ishdan ketgan xodim telefonida salonning butun mijozlar bazasi (pasport ma'lumoti bilan) va pasport rasmlari qoladi; Android auto-backup ularni xodimning Google hisobiga nusxalaydi. Qo'lda chiqishda ham pasport rasm fayllari o'chirilmaydi. Veb W-16 ning mobil ekvivalenti, lekin xavfi kattaroq (rasm fayllari + backup).
- **Tavsiya:** sessiya yopilishining barcha yo'llarida (`notifyExpired`, `STAFF_BLOCKED`) `OfflineCache.clear()` + pasport rasmlari papkasini va `passport_photos_v3` ni tozalash; `android:allowBackup="false"` (yoki `dataExtractionRules` bilan `files/`, `shared_prefs/` ni chiqarish); offline nusxada pasport maydonlarini saqlamaslik yoki shifrlash (kalit — secure storage'da).
- **Tekshirish:** xodim bilan kirish → ro'yxatlar yuklansin → egasi xodimni bloklasin → ilova `STAFF_BLOCKED` olsin → `run-as uz.avtohisob.mobile ls files/ app_flutter/photos` bo'sh bo'lishi kerak.

### M-4 (P2) — Olingan narx: DELETE+POST atomik emas; xodim yangi mashinada kiritadi
- **Joy:** `features/costs/domain/usecases/costs_usecases.dart:77-94`, `features/cars/presentation/bloc/car_form_cubit.dart:95-101`, `features/cars/presentation/screens/car_form_screen.dart:311` (`widget.car == null || context.isOwner`).
- **Izoh:** eski "Mashina olingan narxi" yozuvlari birma-bir o'chiriladi, keyin yangisi qo'shiladi. O'rtada tarmoq uzilsa — narx o'chgan, yangisi yo'q (tannarx 0 → foyda oshib ko'rinadi); veb bilan bir vaqtda — ikki yozuv (tannarx ikki baravar). Takroriy bosishga himoya bor (bitta yozuv va summa teng bo'lsa — hech narsa qilmaydi). Xodim yangi mashina qo'shganda olingan narx maydoni ko'rinadi va yuboriladi.
- **Ta'sir:** tannarx/foyda buzilishi (L-2, W-4 bilan bir xil ildiz). S-2 ni backendda "xodimga taqiq" bilan tuzatilsa, mobil xodim yangi mashina qo'shganda doim "olingan narxi saqlanmadi" xabarini ko'radi.
- **Tavsiya:** backendda atomik `PUT /cars/:id/purchase-price` (yoki `Car.purchasePrice` ustuni) — mobil va veb bitta chaqiruvga o'tadi; xodim uchun mahsulot qarori (kirita oladimi) aniq belgilanib, UI shunga moslansin.
- **Tekshirish:** o'chirishdan keyin POST'ni uzib qo'yish (Charles/mock) → tannarx; xodim bilan yangi mashina + olingan narx.

### M-5 (P2) — Moliyaviy hisob klientda; server `summary` va `/sales/preview` ishlatilmaydi
- **Joy:** `features/sales/domain/logic/installment.dart` (`summarizeSale:109`, `calculatePlan:27`), `features/costs/domain/logic/costs.dart`, `sale_dto.dart:27-28`, `sell_cubit.dart:35,78` (`currency = 'UZS'`), `sales_usecases.dart:131`.
- **Izoh:** qarz, kechikish, foyda, hisobotlar to'lovlardan klientda hisoblanadi ("formulalar backend bilan bir xil" — izohda, lekin umumiy fixture yo'q). Shartnoma preview'i ham klientda; backend saqlaganda o'zi qayta hisoblaydi. Mahsulot qarori "faqat dollar" bo'lsa-da, kodda `UZS` default va so'm uchun 1 000 ga yaxlitlash qoidasi qolgan (dollarda amalda ishga tushmaydi — oylik ≥1 000 000 bo'lsagina). Testlar bor (`installment_test.dart`, `costs_test.dart`, `reports_summary_test.dart`).
- **Ta'sir:** backend formulasi o'zgarsa mobil (va o'rnatilgan eski APK'lar) boshqa qarz ko'rsatadi; M-1 ning ildiz sababi.
- **Tavsiya:** ro'yxatda server `summary` (qarz, keyingi to'lov, kechikish) ni asosiy manba qilish, klient hisobini faqat offline zaxira sifatida qoldirish; preview uchun `/sales/preview`; `currency`/so'm qoidasini olib tashlash. 6-bosqichda `installment.dart` ↔ `sale-summary.service.ts` ↔ veb `installment.ts` uchun umumiy fixture.
- **Tekshirish:** bir xil fixture (qisman, kechikkan, legacy, bekor qilingan to'lov) bilan uch platforma natijasini solishtirish.

### M-6 (P3) — Mashina rasmlari: disk kesh yo'q, eskiz to'liq o'lchamda dekod qilinadi
- **Joy:** `features/cars/presentation/widgets/car_photo_image.dart:39` (`Image.memory` `cacheWidth` siz), `features/cars/data/repositories/remote_car_photo_repository.dart:25-71` (24 ta, FIFO, faqat xotira).
- **Ta'sir:** ro'yxatda har eskiz (52 px) 1600 px rasmni dekod qiladi (~7 MB/rasm), har ilova ochilishida rasmlar qayta yuklanadi va salon throttle chelagini sarflaydi.
- **Tavsiya:** `cacheWidth: (size * devicePixelRatio).round()`; diskda kesh (`photoId` o'zgarmas); serverda eskiz o'lchami (ixtiyoriy).

### M-7 (P3) — Push: sessiya tugaganda token qoladi; `onTokenRefresh` obunasi abadiy
- **Joy:** `features/notifications/domain/usecases/notification_usecases.dart:44-58,63-80`, `auth_interceptor.dart:54-58`, `app/app.dart:171-180`.
- **Ta'sir:** S-5 (bloklangan xodimga push) klient tomonidan yopilmaydi; logout'dan keyin FCM token yangilansa `POST /devices` tokensiz yuboriladi (401, zararsiz).
- **Tavsiya:** asosiy tuzatish — backend (bloklashda `DeviceToken` o'chirish, S-5). Klientda — sessiya tugaganda `PushService.deleteToken()`; obunani saqlab, logout'da bekor qilish.

### M-8 (P3) — PIN klientda qattiq 4 xona (S-1 tuzatishi bilan orqaga moslik)
- **Joy:** `features/auth/domain/logic/auth_validation.dart:15-20`, `login_screen.dart:231`, `staff_usecases.dart:17`, `change_password_dialog.dart:123`, `profile_sheets.dart:163` (`^\d{4}$` 5 joyda takrorlangan).
- **Ta'sir:** S-1 ni 6 xonali PIN bilan tuzatish o'rnatilgan APK'larda kirishni imkonsiz qiladi.
- **Tavsiya:** avval mobilda 4–6 xonani qabul qilish (reliz), keyin backendda yangi PIN'lar uchun 6 xona; eski 4 xonali PIN'lar ishlashda davom etsin (S-1 asosiy himoyasi — blokning o'sishi va ogohlantirish).

### M-9 (P3) — Idempotentlik holati faqat xotirada; heuristika
- **Joy:** `remote_sales_repository.dart:150-206`.
- **Ta'sir:** "noaniq" to'lovdan keyin ilova yopilsa, qayta kiritishda yangi kalit → server birinchisini yozgan bo'lsa ikkinchi to'lov. `_findWritten` "shu summa + shu kun + oldin yo'q edi" bo'yicha topadi — shu oraliqda vebdan aynan shunday to'lov kiritilsa, noto'g'ri "yozildi" deydi (ehtimoli past).
- **Tavsiya:** `_uncertain` ni `SharedPreferences` ga saqlash (kalit + imzo, 24 soat); javobdan `payment.id`/`receipt_number` bilan tasdiqlash.

### M-10 (P3) — Rol noma'lum bo'lsa UI egasi deb oladi
- **Joy:** `features/auth/domain/entities/app_user.dart:9-12` (`_ => UserRole.owner`), `features/auth/presentation/user_access.dart:9-14` (`?? true`), `auth_bloc.dart:53-56` (`savedUser()` bo'lmasa `AppUser(id:0)`).
- **Ta'sir:** eski versiyadan yangilangan xodim telefonida `/auth/me` kelguncha (yoki internetsiz) egasi menyulari ko'rinadi; server baribir taqiqlaydi (`FORBIDDEN_FOR_STAFF`). Veb W-13 bilan bir xil.
- **Tavsiya:** noma'lum → `staff` (eng kam huquq), `/me` kelgach yangilash.

### M-11 (P3) — `IdRegistry` (UUID ↔ int) global holati
- **Joy:** `core/network/json_parsers.dart:11-58`.
- **Ta'sir:** ro'yxatdan o'tmagan int `toUuid()` da raqamning o'zi bo'lib serverga ketadi (404); to'qnashuvda `id++` tartibga bog'liq (qayta ochilishda boshqa raqam — amalda ~0 ehtimol); logout'da tozalanmaydi. Barcha DTO'larda `intFrom` istalgan matnni ID ga aylantiradi.
- **Tavsiya:** yangi kodda entity ID'larini `String` qilish, `IdRegistry` ni bosqichma-bosqich olib tashlash (katta refaktor — shoshilinch emas).

### M-12 (P3) — Ba'zi ro'yxatlar lazy emas; `NotificationsState` `Equatable` emas
- **Joy:** `features/clients/presentation/screens/debtors_list.dart:86-119`, `features/costs/presentation/screens/profit_cars_screen.dart:51`, `notifications_cubit.dart:21`.
- **Tavsiya:** `LazySliverList`/`ListView.builder`; holatga `Equatable`.

### M-13 (P3) — `OfflineCache`: bitta katta JSON, UI izolyatida kodlash
- **Joy:** `core/network/offline_cache.dart:25-50`.
- **Ta'sir:** katta portfelda bir necha MB `jsonEncode`/`jsonDecode` asosiy oqimda → kadr tushishi; butun xarita doim xotirada.
- **Tavsiya:** `compute`/`Isolate.run` bilan kodlash yoki kalit bo'yicha alohida fayllar; uzoq muddatda — lokal baza (drift/sqflite) faqat offline uchun.

### M-14 (P3) — Reliz va qayta tiklanuvchanlik
- **Joy:** `android/app/build.gradle.kts:77-79` (`abiFilters arm64-v8a`), iOS (demo himoyasi yo'q), mobil CI yo'q; ishchi daraxtda 122 o'zgartirilgan + ~54 yangi fayl (`lib/features/staff/`, `core/demo/`, mashina rasmlari va h.k.) commit qilinmagan.
- **Ta'sir:** 32-bit Android qurilmalar (arzon telefonlar) o'rnata olmaydi (1.0.0 APK'da 3 ABI bor edi — yangi yig'mada yo'q); `API_BASE_URL` siz iOS yig'ma jim demo bo'ladi; HEAD dan yig'ilgan ilova ishchi daraxtdagi ilovaga mos kelmaydi, APK qaysi koddan yig'ilgani aniqlanmaydi.
- **Tavsiya:** `armeabi-v7a` ni qaytarish yoki `--split-per-abi`; iOS uchun `main.dart` da release'da `isDemoBuild` bo'lsa to'xtatish; v2 ishini commit qilish (ISH-REJA-v2 5-bosqichi); oddiy CI: `flutter analyze` + `flutter test` + `build_runner` farqi.

### M-15 (P3) — Kod generatsiyasi uslubi aralash
- **Joy:** `overhead_dto.dart`, `notification_dto.dart`, `staff_dto.dart` (qo'lda), `car_photo_dto.g.dart` git'da yo'q.
- **Tavsiya:** yangi DTO'larni `json_serializable` bilan; mavjud uchtasini faqat tegilganda ko'chirish. Freezed/Injectable — qo'shmaslik (§5).

## 11. Kuchli tomonlar (saqlash kerak)
- Clean Architecture va use case'lar izchil; sof hisob funksiyalari testlangan (52 test fayli, 6-bosqichda ishga tushiriladi).
- `AuthInterceptor`: bitta refresh, tarmoq xatosini sessiya tugashidan ajratish, `STAFF_BLOCKED`/`DEALERSHIP_BLOCKED` ni darhol qayta ishlash.
- To'lovda `Idempotency-Key` + serverdagi holatni tekshirish; sotuvda 409/timeout'ni to'g'ri talqin qilish.
- `SharedLoad` va qayta yuklashlarni birlashtirish; `RateLimitRetryInterceptor` (GET).
- Faqat HTTPS, secure storage, release'ni debug kalit/demo bilan yig'ishni to'xtatish, log faqat debug'da va maxfiy maydonlarsiz.
- `flutter analyze` qat'iy rejimda toza; `LazySliverList` asosiy ro'yxatlarda; rasm yuklashda o'lcham/sifat cheklovi.

## 12. Topilmalar jadvali

| ID | Jiddiylik | Qisqacha | Joy |
|---|---|---|---|
| M-1 | P1 | Har yozuv/qayta ochilishda butun portfel (2000-yildan barcha to'lovlar) qayta yuklanadi; salon bo'yicha umumiy 100/daq chelak → to'lov POST 429; 100 000 dan keyin jim kesish | `api_client.dart:86-118`, `sales_bloc.dart:136-147`, `remote_sales_repository.dart:92`, `app.dart:252`, `custom-throttler.guard.ts:20` |
| M-2 | P2 | Foyda sahifasida har mashinaga xarajat so'rovi (N+1), bulk `GET /expenses?car_ids=` ishlatilmaydi, xatolar yutiladi | `costs_usecases.dart:23-48` |
| M-3 | P2 | Offline nusxa (pasport raqami/JSHSHIR) va pasport rasmlari shifrlanmagan, sessiya tugaganda/bloklanganda o'chmaydi, auto-backup | `offline_cache.dart`, `device_photo_repository.dart:28`, `auth_interceptor.dart:54`, `AndroidManifest.xml` |
| M-4 | P2 | Olingan narx DELETE+POST atomik emas; xodim yangi mashinada kiritadi (S-2 tuzatishi bilan to'qnashadi) | `costs_usecases.dart:77-94`, `car_form_screen.dart:311` |
| M-5 | P2 | Qarz/foyda/preview klientda, server `summary` va `/sales/preview` ishlatilmaydi; `UZS` qoldiqlari | `installment.dart`, `sale_dto.dart:27`, `sell_cubit.dart:35` |
| M-6 | P3 | Mashina rasmlari: disk kesh yo'q, eskiz to'liq o'lchamda | `car_photo_image.dart:39`, `remote_car_photo_repository.dart:25` |
| M-7 | P3 | Sessiya tugaganda push token qoladi (S-5), `onTokenRefresh` obunasi abadiy | `notification_usecases.dart:44-80` |
| M-8 | P3 | PIN klientda qattiq 4 xona — S-1 tuzatishida orqaga moslik | `auth_validation.dart:15-20`, `login_screen.dart:231` |
| M-9 | P3 | Idempotentlik "noaniq" holati faqat xotirada; summa+sana heuristikasi | `remote_sales_repository.dart:150-206` |
| M-10 | P3 | Noma'lum rol → egasi (UI) | `app_user.dart:9-12`, `user_access.dart:9-14` |
| M-11 | P3 | `IdRegistry` global UUID↔int xaritasi | `json_parsers.dart:11-58` |
| M-12 | P3 | Qarzdorlar/foyda ro'yxatlari lazy emas; `NotificationsState` Equatable emas | `debtors_list.dart:86`, `profit_cars_screen.dart:51`, `notifications_cubit.dart:21` |
| M-13 | P3 | `OfflineCache` bitta JSON, UI izolyatida kodlash | `offline_cache.dart:25-50` |
| M-14 | P3 | Faqat arm64; iOS demo himoyasi yo'q; mobil CI yo'q; katta commit qilinmagan ishchi daraxt | `build.gradle.kts:79` |
| M-15 | P3 | 3 ta DTO qo'lda, `car_photo_dto.g.dart` git'da yo'q | `overhead_dto.dart`, `notification_dto.dart`, `staff_dto.dart` |

## 13. 6-bosqichga uzatiladigan savollar
- **Moslik:** `installment.dart` ↔ backend `sale-summary.service.ts` ↔ veb `installment.ts` umumiy fixture (M-5, W-2); `costs.dart` ↔ veb `costs.ts` ↔ backend `staff-access.helper.ts` (L-2); sana: qurilma vaqti (`today()`) ↔ server `Asia/Tashkent` (kechikish chegarasi); olingan narx oqimi uch platformada (M-4, W-4, S-2).
- **Test:** `flutter test --concurrency=1` (52 fayl) — haqiqiy natija; `build_runner` ni vaqtinchalik nusxada ishga tushirib `.g.dart` farqi (qayta tiklanuvchanlik); M-1 ni seed bilan jonli takrorlash (so'rovlar soni, 429, to'lov POST); M-2 so'rovlar soni; M-3 uchun bloklashdan keyin qurilmadagi fayllar.
- **Infra:** throttle chelagi salon bo'yicha (`custom-throttler.guard.ts:20`) — ko'p xodimli salon uchun limit/strategiya; mobil CI; reliz APK qaysi commit'dan yig'ilishi (M-14).
