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

## 4. Test muhiti (`helpdesk-restore-test`) - sinalgan ketma-ketlik

Destruktiv tiklashni jonli tizimda emas, alohida nusxada sinang. Boshqa Compose loyiha nomi yangi, bo'sh volume'lar (`helpdesk-restore-test_...`) va alohida konteynerlar beradi; asosiy tizimga ta'sir qilmaydi. Quyidagi ketma-ketlik 2026-12-22 da haqiqatan bajarilgan (toza muhitga ~2.5 daqiqa).

Test uchun **alohida env fayl** ishlating (asosiy `.env` ga tegmang; unda `AUTOWIZARD_JSON` bo'lsa, test stekda wizard qayta ishga tushmasligi uchun uni test faylga kiritmang). `HELPDESK_ENV_FILE` ni ham skriptlar, ham `docker compose` (`COMPOSE_ENV_FILES` orqali) o'qiydi.

```bash
cd helpdesk-system
# 0. Xotirani tekshiring: test stek ~2 GB yeydi (ES uchun 512m heap).
# 1. Asosiy tizimdan zaxira (faqat o'qiydi)
bash scripts/backup.sh
# 2. Test env: asosiy .env nusxasi, 4 ta qiymat almashtirilgan (parollar bir xil qoladi!)
sed -E 's/^COMPOSE_PROJECT_NAME=.*/COMPOSE_PROJECT_NAME=helpdesk-restore-test/;
        s/^NGINX_EXPOSE_PORT=.*/NGINX_EXPOSE_PORT=8081/;
        s/^ELASTICSEARCH_JAVA_OPTS=.*/ELASTICSEARCH_JAVA_OPTS=-Xms512m -Xmx512m/;
        /^AUTOWIZARD_JSON=/d' .env > /tmp/restore-test.env     # ichida sirlar bor - ishlatgach o'chiring
export HELPDESK_ENV_FILE=/tmp/restore-test.env
# 3. Tiklash (postgres va boshqa servislarni o'zi yaratadi; oldindan `up` shart emas)
bash scripts/restore.sh "backups/$(cat backups/LATEST)" --yes --no-pre-backup
# 4. Tekshirish (5-bo'lim), http://localhost:8081
# 5. Tozalash - FAQAT test loyiha. Oldin nomni tekshiring:
docker volume ls | grep helpdesk-restore-test      # 5 ta volume bo'lishi kerak
docker compose -p helpdesk-restore-test down -v    # asosiy 'helpdesk' loyihada -v HECH QACHON
unset HELPDESK_ENV_FILE; rm -f /tmp/restore-test.env
```

Soni solishtirish (jonli va test stek uchun bir xil):

```bash
for p in helpdesk helpdesk-restore-test; do
  docker exec $p-zammad-postgresql-1 sh -c 'PGPASSWORD=$ZAMMAD_DB_PASS psql -h 127.0.0.1 -U $ZAMMAD_DB_USER -d $ZAMMAD_DB -Atc \
   "select (select count(*) from users),(select count(*) from tickets),(select count(*) from groups),(select count(*) from store_files)"'
done
```

Eslatma: zaxira olingandan keyin jonli tizimga yozilgan ma'lumotlar tiklangan nusxada bo'lmaydi - solishtirishdan oldin yangi zaxira oling.

## 5. Tiklashni tekshirish (checklist)

- [ ] Login sahifasi ochiladi, admin kira oladi.
- [ ] Tiketlar soni zaxira vaqtidagi bilan mos (Dashboard / Overview).
- [ ] Tiketdagi biriktirilgan fayl yuklab olinadi (storage tiklangani).
- [ ] Qidiruv natija qaytaradi (indeks qayta qurildi).
- [ ] Foydalanuvchilar (operator, mijoz) saqlangan.

Natijalar: `docs/testing.md` 11–12-qatorlar.

**Haqiqiy natija (2026-12-22, haqiqiy demo ma'lumot, zaxira `20261222T184240Z`, 4-bo'lim ketma-ketligi aynan bajarildi):** qator soni jonli = tiklangan (users 9, tickets 12, ticket_articles 15, groups 4, roles 3, slas 3, triggers 6, overviews 16, store_files 2); 3 ta biriktirma sha256 bo'yicha bir xil; admin login (`.env` dagi o'sha parol) 200, noto'g'ri parol 401; overview'lar bir xil (New 6 / Open 2 / Pending 1); qidiruv (`printer`, `VPN`, `invoice`) bir xil tiketlarni qaytardi; tiklash ~1 min 54 s; test stek `down -v` bilan tozalandi (faqat o'z 5 volume'i).


## 6. Cheklovlar va farazlar

- Zaxira va tiklash **bir xil Zammad versiyasida** bo'lishi kerak (`manifest.txt` da image ko'rsatilgan; farq bo'lsa skript ogohlantiradi).
- Test/yangi stekda `.env` dagi `POSTGRES_DB`, `POSTGRES_USER` va parollar asosiy stek bilan bir xil bo'lsin (dump `--no-owner`, DB/rol nomlari skriptda `.env` dan olinadi).
- Zammad standartda fayllarni **bazada** saqlaydi (`storage_provider = DB`), shuning uchun biriktirmalar `db.dump` ichida; `storage.tar.gz` faqat fayl-rejimi (`File`) yoki boshqa fayllar uchun kerak. Biriktirmaning DB orqali tiklanishi **sinalgan** (2026-12-22, 12 tiket, tiket 3/5/8 ilovalari): jonli va tiklangan stekdan API orqali yuklangan fayllarning sha256 qiymatlari mos. Fayl yo'li (`File` rejimi) alohida `canary` fayl bilan sinalgan.
- Sinalgan muhit: Windows 11 + Git Bash + Docker Desktop, Zammad 7.3.1-0060, PostgreSQL 17.12. Git Bash yo'l o'zgartirishi `MSYS_NO_PATHCONV=1` (`lib/common.sh`) bilan hal qilingan; `tar` oqimi `docker compose run -T` orqali toza (stderr alohida) chiqdi; `DROP DATABASE ... WITH (FORCE)` va `pg_restore --no-owner --role` egalik muammosiz ishladi; `searchindex:rebuild` interaktivsiz ishladi.
- Compose `.env` ichidagi qiymatda bitta tirnoq (`'`) bo'lsa (masalan `AUTOWIZARD_JSON='...bo'yicha...'`) butun `docker compose` buyruqlari "unexpected character" xatosi bilan yiqiladi - qiymatda `'` ishlatmang.
