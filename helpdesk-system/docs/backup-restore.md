# Zaxira nusxa va tiklash (Backup / Restore)

Asos: Zammad rasmiy hujjatlari — [Backup and Restore](https://docs.zammad.org/en/latest/appendix/backup-and-restore.html) va Docker Compose bo'limi.

## 1. Nimalar zaxiralanadi

| Qism | Qayerda | Zaxira usuli |
|------|---------|--------------|
| PostgreSQL (barcha tiketlar, foydalanuvchilar, sozlamalar) | `postgresql-data` volume | `pg_dump -Fc` -> `db.dump` |
| Fayllar / ilovalar (attachments) | `zammad-storage` volume, `/opt/zammad/storage` | `tar.gz` -> `storage.tar.gz` |
| Elasticsearch indeksi | `elasticsearch-data` volume | Zaxiralanmaydi — tiklashdan keyin qayta quriladi |
| `.env` (sirlar!) | `helpdesk-system/.env` | Alohida, xavfsiz joyda qo'lda saqlang (zaxira papkasiga kiritilmaydi) |

Qo'shimcha: `docker-compose.yml` dagi `zammad-backup` servisi Zammad'ning **rasmiy** avtomatik zaxirasini (`BACKUP_TIME`, standart 03:00; `HOLD_DAYS` kun saqlanadi) alohida `zammad-backup` volume ichida (`/var/tmp/zammad`) yaratadi: `<vaqt>_zammad_db.psql.gz` va `<vaqt>_zammad_files.tar.gz`.

## 2. Zaxira yaratish — `scripts/backup.sh`

```bash
bash helpdesk-system/scripts/backup.sh               # istalgan katalogdan
bash helpdesk-system/scripts/backup.sh --keep 14     # eng yangi 14 ta saqlanadi
bash helpdesk-system/scripts/backup.sh --official    # + rasmiy zammad-backup (BACKUP_ONCE=true)
bash helpdesk-system/scripts/backup.sh --dry-run     # faqat reja
```

Natija: `backups/<YYYYMMDDTHHMMSSZ>/` ichida:

- `db.dump` — PostgreSQL custom format dump;
- `storage.tar.gz` — fayllar arxivi;
- `manifest.txt` — vaqt, loyiha, Zammad/PostgreSQL image, hajmlar;
- `SHA256SUMS` — barcha fayllarning SHA-256 yig'indisi;
- `official/` — faqat `--official` bilan.

Xususiyatlari:

- Jonli stekka tegmaydi: `pg_dump` va `tar` faqat o'qiydi, hech qaysi servis to'xtatilmaydi.
- Yozish `.partial-*` papkasiga, muvaffaqiyatdan keyin atomik `mv`; xato bo'lsa to'liqsiz fayllar o'chiriladi.
- Ruxsatlar: papkalar `700`, fayllar `600` (Linux/macOS/WSL da; NTFS da Windows ACL ishlaydi).
- Butunlik tekshiruvi: `gzip -t`, `tar -t`, `pg_restore --list`, so'ng `sha256sum -c`.
- Retention: `--keep N` yoki `.env` da `HELPDESK_BACKUP_KEEP=N` (standart 7; `0` = o'chirmaslik). Faqat `SHA256SUMS` bor, nomi `YYYYMMDDTHHMMSSZ` bo'lgan papkalar o'chiriladi.
- Sozlamalar `.env` dan o'qiladi (fayl `source` qilinmaydi): `COMPOSE_PROJECT_NAME` (standart `helpdesk`), `HELPDESK_BACKUP_DIR`, `HELPDESK_BACKUP_KEEP`.

Rejalashtirish (ixtiyoriy): Windows Task Scheduler yoki cron orqali kuniga bir marta `bash .../scripts/backup.sh` chaqiring. Zaxirani **boshqa jismoniy qurilmaga** ham nusxalang.

## 3. Tiklash — `scripts/restore.sh`

> **OGOHLANTIRISH.** Tiklash joriy bazani O'CHIRIB, zaxiradagisi bilan almashtiradi. Avval **nusxa/test muhitida** sinab ko'ring (4-bo'lim).

```bash
# 1) Faqat tekshiruv va reja (hech narsa o'zgarmaydi)
bash helpdesk-system/scripts/restore.sh helpdesk-system/backups/20260101T030000Z --dry-run
# 2) Haqiqiy tiklash (faqat --yes bilan)
bash helpdesk-system/scripts/restore.sh helpdesk-system/backups/20260101T030000Z --yes
```

Skript bosqichlari:

1. `SHA256SUMS` bo'yicha checksum va `gzip -t` tekshiruvi — mos kelmasa to'xtaydi.
2. `--yes` bo'lmasa to'xtaydi; `--dry-run` shu yerda tugaydi.
3. Tiklashdan oldingi xavfsizlik zaxirasi (`backup.sh --keep 0`; o'tkazish: `--no-pre-backup`).
4. Faqat ilova servislarini to'xtatadi: `zammad-nginx`, `zammad-railsserver`, `zammad-scheduler`, `zammad-websocket`, `zammad-backup`. **`down -v` hech qachon ishlatilmaydi**; PostgreSQL, Redis, Memcached, Elasticsearch ishlashda qoladi.
5. DB: `DROP DATABASE ... WITH (FORCE)`, `CREATE DATABASE`, `pg_restore`.
6. Fayllar: `/opt/zammad/storage` tozalanadi va `storage.tar.gz` dan tiklanadi (rasmiy hujjat ham tiklashdan oldin storage'ni tozalashni talab qiladi, chunki tiklash faqat qo'shadi/ustiga yozadi).
7. Elasticsearch qayta indekslash — rasmiy buyruq: `docker compose run --rm zammad-railsserver bundle exec rake zammad:searchindex:rebuild` (o'tkazish: `--no-reindex`).
8. `docker compose up -d` va sog'liq tekshiruvi (`/api/v1/signshow`, `tickets` soni).

Rasmiy usul (muqobil): zaxira fayllarini `zammad-backup` volume ichidagi `/var/tmp/zammad/restore/` ga qo'yib, stekni ishga tushirish — `zammad-backup` servisi `restore` papkasini aniqlab tiklaydi. `latest_zammad_*.gz` havolalarini ishlatmang.

## 4. Test muhiti (`helpdesk-restore-test`)

Destruktiv tiklashni jonli tizimda emas, alohida nusxada sinang. Boshqa Compose loyiha nomi yangi, bo'sh volume'lar va alohida konteynerlar beradi (volume nomlari `helpdesk-restore-test_...` bo'ladi), shuning uchun asosiy tizimga ta'sir qilmaydi.

```bash
cd helpdesk-system
# 1. Asosiy tizimdan zaxira oling
bash scripts/backup.sh
# 2. Test stekni boshqa nom va boshqa port bilan ko'taring (yangi volume'lar)
export COMPOSE_PROJECT_NAME=helpdesk-restore-test
export NGINX_EXPOSE_PORT=8081
docker compose up -d            # zammad-init bazani yaratguncha kuting
# 3. Test stekka tiklang
bash scripts/restore.sh backups/<vaqt> --yes --no-pre-backup
# 4. http://localhost:8081 da tekshiring, so'ng (faqat TEST loyiha uchun!) tozalash:
docker compose -p helpdesk-restore-test down -v   # faqat test loyihada, asosiy 'helpdesk' da EMAS
```

Eslatma: `COMPOSE_PROJECT_NAME` shell o'zgaruvchisi `.env` qiymatidan ustun. Test tugagach `unset COMPOSE_PROJECT_NAME NGINX_EXPOSE_PORT`, aks holda keyingi buyruqlar test loyihaga tegadi. `down -v` ni faqat nomi `helpdesk-restore-test` ekaniga ishonch hosil qilgandan keyin bajaring.

## 5. Tiklashni tekshirish (checklist)

- [ ] Login sahifasi ochiladi, admin kira oladi.
- [ ] Tiketlar soni zaxira vaqtidagi bilan mos (Dashboard / Overview).
- [ ] Tiketdagi biriktirilgan fayl yuklab olinadi (storage tiklangani).
- [ ] Qidiruv natija qaytaradi (indeks qayta qurildi).
- [ ] Foydalanuvchilar (operator, mijoz) saqlangan.

Natijalarni `docs/testing.md` ning 11–12-qatorlariga dalil bilan yozing.

## 6. Cheklovlar va farazlar

- Zaxira va tiklash **bir xil Zammad versiyasida** bo'lishi kerak (`manifest.txt` da image ko'rsatilgan; farq bo'lsa skript ogohlantiradi).
- Test/yangi stekda `.env` dagi `POSTGRES_DB` va `POSTGRES_USER` nomlari asosiy stek bilan bir xil bo'lsin (dump `--no-owner`, lekin DB/rol nomlari skriptda `.env` dan olinadi).
- Skriptlar jonli stekda hali sinalmagan bo'lishi mumkin — natijani `docs/testing.md` da qayd eting.
