# Test hujjati (qoralama)

> Barcha natijalar hozircha **KUTILMOQDA**. Testlar jonli tizimda bajarilgach, natija (O'tdi / O'tmadi), sana va dalil (skrinshot nomi yoki buyruq chiqishi) qo'lda to'ldiriladi. Oldindan "o'tdi" deb yozilmaydi.

Test muhiti: Docker Compose loyiha `helpdesk`, Zammad versiyasi: _____ (to'ldiring), sana: _____, bajaruvchi: _____.

| № | Stsenariy | Qadamlar | Kutilgan natija | Natija | Dalil |
|---|-----------|----------|-----------------|--------|-------|
| 1 | Zammad ishga tushishi | `docker compose -p helpdesk up -d`; `ps` | Barcha servislar Up/healthy; `http://localhost:8080` ochiladi | KUTILMOQDA | KUTILMOQDA |
| 2 | Administrator kirishi | Admin hisobi bilan login | Dashboard ochiladi | KUTILMOQDA | KUTILMOQDA |
| 3 | Operator yaratish | Manage -> Users -> New (rol Agent, guruh ruxsati) | Operator ro'yxatda; u kira oladi | KUTILMOQDA | KUTILMOQDA |
| 4 | Mijoz tiket yaratadi | Mijoz sifatida New Ticket | Tiket `new` holatida paydo bo'ladi | KUTILMOQDA | KUTILMOQDA |
| 5 | Operatorga biriktirish | Tiket -> Owner = operator | Owner o'zgargan, tiket operatorning ro'yxatida | KUTILMOQDA | KUTILMOQDA |
| 6 | Ustuvorlikni o'zgartirish | Priority -> 3 high | Ustuvorlik saqlandi, tarixda yozuv bor | KUTILMOQDA | KUTILMOQDA |
| 7 | Operator javobi | Reply yozib yuborish | Javob tiketda ko'rinadi; mijoz ko'ra oladi | KUTILMOQDA | KUTILMOQDA |
| 8 | Holatni yangilash | State -> open / pending reminder | Holat yangilandi | KUTILMOQDA | KUTILMOQDA |
| 9 | Tiketni yopish | State -> closed | Tiket yopilgan, faol ro'yxatdan chiqdi | KUTILMOQDA | KUTILMOQDA |
| 10 | Dashboard statistikasi | Dashboard / Reporting ni ochish | Tiket soni va holatlar mos | KUTILMOQDA | KUTILMOQDA |
| 11 | Zaxira (backup) | `bash scripts/backup.sh`; `sha256sum -c SHA256SUMS` | `backups/<vaqt>/` yaratildi, checksum OK | O'TDI (2026-12-22, jonli `helpdesk` stek, ~7 s; skript xatosiz ishladi) | `db.dump: OK`, `storage.tar.gz: OK`, `manifest.txt: OK`; `db.dump` 7 826 515 bayt, boshi `PGDMP`; `gzip -t`/`tar -t`/`pg_restore --list` OK; jonli stek tegilmadi (9 konteyner Up). Eslatma: Zammad `storage_provider = DB`, shu sabab `storage.tar.gz` deyarli bo'sh (117 bayt) - biriktirmalar `db.dump` ichida |
| 12 | Tiklash (restore) | Alohida loyiha `helpdesk-restore-test` (port 8081, yangi volume'lar, `HELPDESK_ENV_FILE`), `restore.sh --yes --no-pre-backup` (docs/backup-restore.md, 4-bo'lim) | Ma'lumotlar va fayllar tiklandi, qidiruv ishlaydi | O'TDI (2026-12-22; 2 marta: toza muhitga ~2.5 min, so'ng mavjud bazaga qayta ~1 min). Cheklov: tiklash vaqtida jonli bazada tiket-biriktirma (store_files) yo'q edi | Soni (jonli = tiklangan): users 2, tickets 1, groups 1, ticket_articles 1, roles 3, store_files 0. `http://127.0.0.1:8081/` -> HTTP 200. ES qayta qurildi (`rake zammad:searchindex:rebuild`, ticket indeksi 1 hujjat, jonli bilan teng); `Ticket.search("example")` -> `["36001"]`. Fayl yo'li sinovi: test stekda `storage/ab/cd/canary.bin` zaxiralandi, o'chirildi, tiklandi - mazmuni va egasi (`zammad:zammad`) saqlandi. Test loyiha `down -v` bilan faqat o'z 5 volume'i o'chirildi; `helpdesk_*` volume'lari butun |

## Qo'shimcha tekshiruvlar (ixtiyoriy)

| Tekshiruv | Natija | Dalil |
|-----------|--------|-------|
| `restore.sh --dry-run` zaxirani tekshiradi | KUTILMOQDA | KUTILMOQDA |
| Buzilgan zaxirada `restore.sh` to'xtaydi (checksum) | KUTILMOQDA | KUTILMOQDA |
| `--yes`siz `restore.sh` hech narsani o'zgartirmaydi | KUTILMOQDA | KUTILMOQDA |

## Topilgan muammolar

| Sana | Tavsif | Yechim |
|------|--------|--------|
| | | |
