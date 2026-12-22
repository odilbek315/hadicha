# Helpdesk tizimi (Zammad + Docker Compose)

> Bu papka — rasmiy [zammad-docker-compose](https://github.com/zammad/zammad-docker-compose) asosida kurs loyihasi uchun tayyorlangan helpdesk (qo'llab-quvvatlash) tizimi: ishga tushirish, zaxira/tiklash skriptlari va o'zbekcha hujjatlar. Zammad'ning asl README'si uchun qarang: [upstream](https://github.com/zammad/zammad-docker-compose).

## Loyiha maqsadi

Docker Compose yordamida Zammad helpdesk tizimini joriy etish; administrator, operator va mijoz uchun tiket jarayonini ta'minlash; ma'lumotlarni zaxiralash va tiklashni avtomatlashtirish va hujjatlashtirish.

## Talablar

- Docker Desktop / Engine va **Docker Compose >= 2.23.1** (`docker compose version`)
- Windows 11 (Git Bash) yoki Linux; >= 8 GB RAM, >= 10 GB disk
- Bo'sh port 8080

## Tez boshlash

```bash
cd helpdesk-system
cp .env.dist .env                 # sirlarni o'zgartiring; .env git'ga kirmaydi
docker compose -p helpdesk up -d
docker compose -p helpdesk ps
# brauzerda: http://localhost:8080  (birinchi kirishda administrator hisobini yaratasiz)
```

Zaxira va tiklash:

```bash
bash scripts/backup.sh                                   # backups/<vaqt>/ (db.dump, storage.tar.gz, SHA256SUMS, manifest)
bash scripts/restore.sh backups/<vaqt> --dry-run         # tekshiruv + reja
bash scripts/restore.sh backups/<vaqt> --yes             # DESTRUKTIV; avval test muhitda sinang
```

> `docker compose down -v` volume'larni (barcha ma'lumotlarni) o'chiradi — ishlatmang.

## Tuzilma

```
helpdesk-system/
├── docker-compose.yml      # Zammad steki (rasmiy)
├── .env.dist / .env        # sozlamalar / sirlar (.env git'da yo'q)
├── scenarios/              # ixtiyoriy compose qo'shimchalari
├── scripts/
│   ├── backup.sh           # zaxira (pg_dump + storage + sha256 + manifest + retention)
│   ├── restore.sh          # tiklash (--dry-run, --yes)
│   └── lib/common.sh       # umumiy funksiyalar
├── backups/                # zaxiralar (git'da yo'q)
└── docs/
    ├── architecture.md     # arxitektura va Mermaid diagramma
    ├── installation.md     # o'rnatish
    ├── security.md         # xavfsizlik
    ├── backup-restore.md   # zaxira/tiklash, test muhiti
    ├── user-guide.md       # administrator / operator / mijoz
    ├── testing.md          # 12 ta test (natijalar: KUTILMOQDA)
    ├── project-report.md   # hisobot skeleti
    └── demo-scenario.md    # himoya stsenariyi
```

## Hujjatlar

[Arxitektura](docs/architecture.md) · [O'rnatish](docs/installation.md) · [Xavfsizlik](docs/security.md) · [Zaxira/tiklash](docs/backup-restore.md) · [Qo'llanma](docs/user-guide.md) · [Testlar](docs/testing.md) · [Hisobot](docs/project-report.md) · [Demo](docs/demo-scenario.md)

## Litsenziya

Zammad — AGPLv3 (`LICENSE`).
