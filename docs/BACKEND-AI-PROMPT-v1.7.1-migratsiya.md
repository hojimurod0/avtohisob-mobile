# Backend AI prompt — v1.7.1: v1.7 ustunlari uchun migratsiya

> Quyidagi matnni backend loyihasi (`avto-diler-backend`) ochiq turgan AI yordamchiga to'liq bering.

---

## Vazifa

`e4037b6` (v1.7, "mashina sotuvchi va xaridor pasport ma'lumotlari") commitida `prisma/schema.prisma` ga 8 ta yangi
ustun qo'shilgan, lekin `prisma/migrations/` ichida ular uchun **migratsiya fayli yo'q**. Production serverda baza
`pnpm prisma db push` bilan yangilangan, shuning uchun hozir u ishlaydi. Ammo:

- toza bazada `prisma migrate deploy` (CI, yangi server, zaxiradan tiklash) bu ustunlarni yaratmaydi;
- natijada `cars` va `sales` so'rovlari `P2022 ColumnNotFound` bilan yiqiladi. Sinovda `prisma/seed.ts` aynan shunday
  yiqildi: "The column `seller_passport` of relation `cars` does not exist".

Migratsiyasiz qolgan ustunlar:

| Jadval | Ustun | Tur |
|---|---|---|
| `cars` | `seller_passport` | `VARCHAR(9) NOT NULL DEFAULT ''` |
| `cars` | `seller_pinfl` | `VARCHAR(14) NOT NULL DEFAULT ''` |
| `cars` | `seller_passport_photo` | `TEXT NOT NULL DEFAULT ''` |
| `cars` | `seller_passport_photo_back` | `TEXT NOT NULL DEFAULT ''` |
| `sales` | `prev_owner_name` | `VARCHAR(80) NOT NULL DEFAULT ''` |
| `sales` | `prev_owner_phone` | `VARCHAR(13) NOT NULL DEFAULT ''` |
| `sales` | `prev_owner_passport` | `VARCHAR(9) NOT NULL DEFAULT ''` |
| `sales` | `prev_owner_pinfl` | `VARCHAR(14) NOT NULL DEFAULT ''` |

Turlarni `schema.prisma` dan qayta tekshiring: u yerdagi `@db.*` va `@default` asosiy manba hisoblanadi.

## Nima qilish kerak

1. Yangi migratsiya yarating: `prisma/migrations/20261101120000_v1_7_passport_columns/migration.sql`.
   - Har bir ustun uchun `ALTER TABLE ... ADD COLUMN IF NOT EXISTS ...` yozing. `IF NOT EXISTS` **shart**: production
     bazada bu ustunlar `db push` orqali allaqachon bor, migratsiya ularda xato bermasligi kerak.
2. Toza bazada tekshiring:
   ```bash
   pnpm prisma migrate reset --force   # faqat lokal/test bazada!
   pnpm prisma migrate deploy
   pnpm prisma migrate diff --from-migrations prisma/migrations --to-schema-datamodel prisma/schema.prisma --shadow-database-url "$SHADOW_DATABASE_URL"
   ```
   Oxirgi buyruq **bo'sh farq** ko'rsatishi kerak.
3. Seed ishlashini tekshiring: `node --experimental-strip-types prisma/seed.ts`.
4. Production'da (ustunlar bor): migratsiyani "qo'llangan" deb belgilang, keyin deploy qiling:
   ```bash
   pnpm prisma migrate resolve --applied 20261101120000_v1_7_passport_columns
   pnpm prisma migrate deploy
   ```
   Natijada `migrate status` "Database schema is up to date" deb chiqishi kerak.
5. Bundan keyin production'da `db push` ishlatmang. Har bir schema o'zgarishi `prisma migrate dev --name ...` orqali
   migratsiya bo'lib commit qilinsin. `docs/BACKEND-DEPLOYMENT-HISOBOT.md` dagi "`git pull`, `pnpm prisma db push`"
   eslatmasini "`git pull`, `pnpm prisma:deploy`" ga almashtiring.

## Qo'shimcha (kichik)

- `package.json` dagi `"prisma:seed": "node prisma/seed.ts"` — seed TypeScript, `--experimental-strip-types` siz
  ishlamaydi. `"seed"` skripti esa umuman yo'q. Ikkalasini ham `node --experimental-strip-types prisma/seed.ts` qiling.
- `pnpm start:dev` Node 22.13 da `ERR_REQUIRE_CYCLE_MODULE` (`ora` / `@angular-devkit`) bilan yiqiladi. `@nestjs/cli`
  ni yangilang yoki `engines.node` da ishlaydigan versiyani ko'rsating.

## Qabul mezonlari

- [ ] Toza bazada `migrate deploy` + seed xatosiz o'tadi.
- [ ] `migrate diff` schema bilan migratsiyalar orasida farq ko'rsatmaydi.
- [ ] Production'da `migrate status` toza, ma'lumot yo'qolmagan.
- [ ] e2e testlar o'tadi.
