# MASTER ENGINEERING PROMPT (foydalanuvchi bergan, qisqartirilgan to'liq tekshiruv ro'yxati)

Rol: tajribali Senior jamoa (arxitektor, tech lead, backend, frontend, Flutter, xavfsizlik, QA, DevOps). Maqsad: tizim arxitektura jihatidan to'g'ri, xavfsiz, qo'llab-quvvatlanadigan, tez, kengayadigan va production'ga tayyor bo'lishi. Texnologiyani taxmin qilmang — koddan aniqlang. Dastlabki auditda HECH QANDAY FAYL O'ZGARTIRILMAYDI. Har topilma: joy, izoh, ildiz sabab, ta'sir, yechim, tekshirish usuli. Kirish imkoni bo'lmagan narsani cheklov deb yozing. Umumiy (generic) tavsiya yozmang.

## PART 1 — Kashfiyot
Barcha papka/ilovalar, tillar va freymvorklar, haqiqiy stek, arxitektura va pattern'lar, baza va ORM, bog'liqliklar (nima uchun), API endpointlar va integratsiyalar, konfiguratsiya, env o'zgaruvchilar, build/deploy, test infratuzilmasi, monitoring/log. To'liq texnik xarita; har muhim papka/modul/qatlam vazifasi.

## PART 2 — Backend
- Arxitektura: modullar, controller, service, repository, DTO, entity, util; mas'uliyat ajratilishi; DI; sirkulyar bog'liqlik; kengayuvchanlik; buzilishlar.
- Baza: to'liq sxema, aloqalar, cheklovlar, indekslar, migratsiyalar, yaxlitlik, ortiqcha maydonlar, tranzaksiyalar, poyga holatlari, so'rov tezligi, zaxira/tiklash.
- Biznes mantiq: daromad, xarajat, foyda/zarar, balans, qarz, to'lov, tranzaksiya, chegirma, foiz, soliq, komissiya, sana va valyuta hisoblari — matematik to'g'rilik, aniqlik (decimal), yaxlitlash, takroriy amallar, bir vaqtdagi so'rovlar, tranzaksiya xavfsizligi.
- API: har endpoint, validatsiya, javob, xato, autentifikatsiya, avtorizatsiya.
- Xavfsizlik: auth/authz, JWT hayot sikli, parol hash, rol/ruxsat, obyekt darajasidagi kirish (IDOR), SQL injection, XSS/CSRF, rate limit, brute-force, maxfiy ma'lumot chiqishi, env sirlari, fayl yuklash, CORS, baza ruxsatlari, xavfsiz log.

## PART 3 — Veb frontend
Stek (freymvork, TS, stil, state, routing, API klient, forma validatsiya, UI kutubxona, build). Arxitektura: komponent tuzilishi, feature tashkil, qayta ishlatiladigan komponentlar, state, mas'uliyat, bog'liqliklar, takror kod, ortiqcha abstraksiya. Biznes mantiq: har hisob; moliyaviy hisobning asosiy manbai backend bo'lishi, formulalar backend bilan mos. API integratsiya: kontrakt, auth, token, loading/error, pagination, filtr, qidiruv, kesh, takroriy so'rov, poyga, eskirgan ma'lumot. Tezlik va xavfsizlik: render, ortiqcha qayta render, bundle, xotira, XSS, token saqlash, maxfiy ma'lumot.

## PART 4 — Flutter mobil (birinchi darajali ilova)
- 4.1 Arxitektura: feature-first, kerakli joyda Clean Architecture (presentation/domain/data), repository, DI, mantiq UI'dan ajratilgan; ortiqcha murakkablik yo'q.
- 4.2 State: flutter_bloc (murakkab oqim — BLoC, oddiy — Cubit), aralash yechim yo'q, mantiq widget'dan tashqarida, katta BLoC yo'q, loading/success/empty/error holatlari, async to'g'ri, ortiqcha rebuild yo'q, lifecycle/dispose, takroriy API so'rov yo'q, bir vaqtdagi eventlar, immutable state (Equatable/Freezed).
- 4.3 Kod generatsiyasi: foydasi aniq bo'lgan joyda (Freezed, json_serializable, build_runner, Injectable). Qo'lda takrorlangan serializatsiya yo'q; `.g.dart`/`.freezed.dart`, `part` to'g'ri; qayta tiklanadigan; xatosiz generatsiya; generatsiya fayllari qo'lda tahrirlanmaydi; `dart run build_runner build --delete-conflicting-outputs`; CI'da tekshiruv; keraksiz joyda generatsiya yo'q; paket versiyalariga mos.
- 4.4 API/Data: Dio, klientlar, interceptor, token yangilash, repository, DTO/domain, xato, serializatsiya, so'rovni bekor qilish, retry; backend kontraktiga moslik.
- 4.5 Katta ma'lumot: server pagination, kerak joyda cursor, infinite scroll/load-more, takror element yo'q, ro'yxat oxiri; lazy, ListView.builder, butun ma'lumotni xotiraga yuklamaslik, rasm kesh, dispose, xotira oqishi; kesh va invalidatsiya, eskirgan ma'lumot, tarmoq uzilishi, kerakli joyda offline, xavfsiz sinxron, retry'da takroriy tranzaksiya yo'q; backend hamkorligi (indeks, pagination, N+1 yo'q, server filtr/sort).
- 4.6 Xavfsizlik: token saqlash, sessiya muddati, lokal maxfiy ma'lumot, aloqa, ruxsatlar, debug log, release sozlama, sertifikat, auth hayot sikli.
- 4.7 Tezlik: rebuild, BLoC, xotira, ishga tushish, render, katta ro'yxat, rasm, tarmoq, fon vazifalar, lifecycle.

## PART 5 — Platformalar mosligi (eng muhim)
Backend, Veb, Flutter yagona tizim: bir xil biznes qoidalar, moliyaviy hisob (daromad/xarajat, foyda/zarar, balans/qarz), tranzaksiya xulqi, sana/vaqt mintaqasi, valyuta aniqligi, validatsiya, API kontrakt, rol/ruxsat, yaratish/o'zgartirish/o'chirish, pagination/filtr. Muhim amallarda backend yagona haqiqat manbai. Moslik matritsasi; har tasdiqlangan nomuvofiqlik va yechim.

## PART 6 — Kod sifati
O'lik kod, ishlatilmagan fayl/bog'liqlik, takror mantiq/komponent, ortiqcha abstraksiya, chala qism, hardcode, noto'g'ri nom, murakkab funksiya, yomon xato boshqaruvi, keraksiz so'rov, validatsiya yo'qligi, ishlatilmagan baza maydoni, hujjat yo'qligi. Olib tashlashdan oldin keraksizligini tasdiqlang; ortiqcha refaktor yo'q.

## PART 7 — Xavfsizlik, test, QA
Unit, integratsiya, API, Flutter widget, E2E, baza, xavfsizlik, moliyaviy hisob, moslik testlari. Test holatlari: oddiy, chegaraviy, noto'g'ri kirish, decimal aniqlik, takroriy tranzaksiya, bir vaqtdagi so'rov, ruxsatsiz kirish, baza xatosi, katta ma'lumot, pagination, tarmoq uzilishi. Xavfsiz bo'lsa testlar va static analizni ishga tushiring; faqat haqiqiy natija.

## PART 8 — Infratuzilma, monitoring, kengayish
Server arxitekturasi, Docker, CI/CD, muhitlar ajratilishi, zaxira, tiklash, log, xato kuzatuvi, tezlik monitoringi, kesh, indekslar, CPU/RAM, gorizontal/vertikal kengayish. Production uchun monitoring va ogohlantirish tavsiyasi; tor joylarni oldindan aniqlash.

## PART 9 — Rivojlantirish qoidalari (keyingi ishlar uchun)
Avval mavjudini tushun; mavjud arxitekturaga amal qil; keraksiz bog'liqlik yo'q; toza kod; mantiq UI'dan alohida; Flutter'da BLoC/Cubit; foydali joyda generatsiya va u qayta tiklanadigan; katta ma'lumotga mo'ljallash; pagination va samarali so'rov; muhim amallarni validatsiya; orqaga moslik; mavjud funksiyani buzmaslik; muhim mantiqqa test; tekshirmasdan "ishladi" demaslik; sir va maxfiy ma'lumotni oshkor qilmaslik; asoslanmagan keng o'zgarish yo'q; kichik, nazoratli, testlanadigan qadamlar; API kontrakti hamma platformada bir xil; xavfsizlik va ma'lumot yaxlitligi asosiy talab.

## PART 10 — Yakuniy hisobot (bitta, professional)
A. Qisqa xulosa (sog'lik, MVP tayyorligi, production tayyorligi, asosiy xavflar). B. To'liq stek (Backend, Veb, Flutter, Baza, Infra, DevOps alohida). C. Arxitektura (diagramma bilan). D. Fayl tuzilishi. E. Backend topilmalari (fayl yo'li, jiddiylik). F. Veb topilmalari. G. Flutter topilmalari (arxitektura, BLoC, generatsiya, API, tezlik, katta ma'lumot). H. Xavfsizlik hisoboti. I. Biznes mantiq hisoboti. J. Platformalar mosligi. K. Kod sifati. L. Test natijalari (bajarilgan va yetishmayotgan). M. Tezlik va kengayish. N. Ustuvorlik rejasi: P0 kritik, P1 MVP/production'dan oldin, P2 relizdan keyin, P3 kelajak. O. Yakuniy ball (0–10, dalil bilan): Backend arxitekturasi, Backend kod sifati, Baza dizayni, Backend xavfsizligi, Veb arxitekturasi, Veb kod sifati, Flutter arxitekturasi, Flutter kod sifati, Flutter state, Kod generatsiyasi, Katta ma'lumotga tayyorlik, Platformalar mosligi, Test qamrovi, Tezlik, Production tayyorligi.

Yakuniy maqsad: MVP'dan katta production platformagacha o'sa oladigan yagona, xavfsiz, aniq, tez, qo'llab-quvvatlanadigan tizim. Arxitektordek o'yla, xavfsizlik muhandisidek tekshir, QA'dek sina, senior'dek qur, tech lead'dek qaror qil.
