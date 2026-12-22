# Helpdesk tizimi (Zammad + Docker Compose)

> Bu papka — rasmiy [zammad-docker-compose](https://github.com/zammad/zammad-docker-compose) asosida kurs loyihasi uchun tayyorlangan helpdesk (qo'llab-quvvatlash) tizimi: ishga tushirish, avtomatik sozlash, zaxira/tiklash skriptlari va o'zbekcha hujjatlar. Zammad'ning asl README'si: [upstream](https://github.com/zammad/zammad-docker-compose).

## Loyiha maqsadi

Docker Compose yordamida Zammad helpdesk tizimini joriy etish; administrator, operator va mijoz uchun tiket jarayonini ta'minlash; ma'lumotlarni zaxiralash va tiklashni avtomatlashtirish va hujjatlashtirish.

**Holat:** tizim jonli ishga tushirilgan va sinalgan (Zammad 7.3.1, 2026-12-22). Test natijalari: [docs/testing.md](docs/testing.md). Ma'lum cheklovlar (SMTP yo'q — email haqiqatda yetkazilmaydi va boshqalar): [docs/project-report.md](docs/project-report.md), 8-bo'lim.

## Talablar

- Docker Desktop / Engine va **Docker Compose >= 2.23.1** (rasmiy talab; `docker-compose.override.yml` dagi `!override` yangiroq versiyani talab qilishi mumkin — loyiha v5.8.1 da sinalgan) (`docker compose version`)
- Windows 11 (Git Bash) yoki Linux; >= 8 GB RAM, >= 10 GB disk
- Bo'sh port 8080 (o'zgartirish: `.env` da `NGINX_EXPOSE_PORT`)
- Skriptlar uchun: `bash`, `curl`, `jq`

## Tez boshlash

```bash
cd helpdesk-system
cp .env.example .env              # CHANGE_ME qiymatlarini almashtiring; .env git'ga kirmaydi
# config/zammad.env.example dagi ZAMMAD_* qatorlarini ham .env ga qo'shing (admin email/parol, demo parol)
bash scripts/render-autowizard.sh --write-env     # .env ga AUTOWIZARD_JSON (base64) yozadi
docker compose -p helpdesk up -d
docker compose -p helpdesk ps
bash scripts/setup-zammad.sh                      # guruh, SLA, trigger, overview, demo foydalanuvchilar (idempotent)
# brauzerda: http://127.0.0.1:8080
```

Batafsil (autowizard, tartib, cheklovlar): [docs/installation.md](docs/installation.md) va [docs/configuration.md](docs/configuration.md). Hisob ma'lumotlari `.env` ichida (`ZAMMAD_ADMIN_EMAIL`, `ZAMMAD_ADMIN_PASSWORD`, `ZAMMAD_DEMO_PASSWORD`) — hujjatlarda berilmaydi.

Zaxira va tiklash:

```bash
bash scripts/backup.sh                                   # backups/<vaqt>/ (db.dump, storage.tar.gz, SHA256SUMS, manifest.txt)
bash scripts/restore.sh backups/<vaqt> --dry-run         # tekshiruv + reja
bash scripts/restore.sh backups/<vaqt> --yes             # DESTRUKTIV; avval test muhitda sinang
bash scripts/health-check.sh                             # servislar va HTTP holati
```

> `docker compose down -v` volume'larni (barcha ma'lumotlarni) o'chiradi — asosiy loyihada ishlatmang.

## Tuzilma

```
helpdesk-system/
├── docker-compose.yml                  # Zammad steki (rasmiy)
├── docker-compose.override.yml         # lokal (git'da yo'q): nginx 127.0.0.1:8080, healthcheck'lar
├── .env.example / .env                 # pinlangan versiyalar shabloni / sirlar (.env git'da yo'q)
├── .env.dist                           # upstream namuna (asl)
├── config/
│   ├── autowizard.json                 # autowizard shabloni (__PLACEHOLDER__lar, parol yo'q)
│   ├── zammad.env.example              # setup-zammad.sh o'zgaruvchilari namunasi
│   ├── docker-compose.override.example.yml
│   └── nginx/                          # HTTPS (Let's Encrypt) varianti — tayyorlangan, jonli sinalmagan
├── scenarios/                          # upstream ixtiyoriy compose qo'shimchalari
├── scripts/
│   ├── render-autowizard.sh            # autowizard JSON (base64) yaratadi
│   ├── setup-zammad.sh                 # REST API orqali sozlash (idempotent)
│   ├── backup.sh / restore.sh          # zaxira / tiklash
│   ├── health-check.sh                 # holat tekshiruvi
│   └── lib/common.sh                   # umumiy funksiyalar
├── screenshots/                        # UI skrinshotlari (test dalillari)
├── backups/                            # zaxiralar (git'da yo'q)
└── docs/                               # hujjatlar (quyida)
```

## Hujjatlar

[Arxitektura](docs/architecture.md) · [O'rnatish](docs/installation.md) · [Konfiguratsiya](docs/configuration.md) · [E-pochta](docs/email-setup.md) · [Xavfsizlik](docs/security.md) · [Zaxira/tiklash](docs/backup-restore.md) · [Qo'llanma](docs/user-guide.md) · [Testlar](docs/testing.md) · [Hisobot](docs/project-report.md) · [Himoya stsenariysi](docs/demo-scenario.md)

## Litsenziya

Zammad — AGPLv3 (`LICENSE`).
