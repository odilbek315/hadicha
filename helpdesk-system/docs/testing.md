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
| 11 | Zaxira (backup) | `bash scripts/backup.sh`; `sha256sum -c SHA256SUMS` | `backups/<vaqt>/` yaratildi, checksum OK | KUTILMOQDA | KUTILMOQDA |
| 12 | Tiklash (restore) | Test muhitda `restore.sh --yes` (docs/backup-restore.md, 4-bo'lim) | Ma'lumotlar va fayllar tiklandi, qidiruv ishlaydi | KUTILMOQDA | KUTILMOQDA |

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
