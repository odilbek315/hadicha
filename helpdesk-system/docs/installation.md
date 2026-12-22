# O'rnatish qo'llanmasi

## 1. Talablar

| Talab | Minimal |
|-------|---------|
| OS | Windows 11 (Docker Desktop, WSL2) yoki Linux |
| Docker Compose | **>= 2.23.1** (`docker compose version`) |
| Docker Desktop / Engine | yangi barqaror versiya |
| RAM | kamida 8 GB tavsiya (Elasticsearch ~1 GB heap + Zammad) |
| Disk | kamida 10 GB bo'sh joy |
| Shell | Git Bash (skriptlar `bash` uchun yozilgan) |
| Port | `8080` bo'sh bo'lishi kerak (yoki `.env` da `NGINX_EXPOSE_PORT`) |
| Asboblar | `bash`, `curl`, `jq` (skriptlar uchun; Windows'da `jq` PATH da bo'lsin) |

## 2. Sozlash

```bash
cd helpdesk-system
cp .env.example .env     # CHANGE_ME qiymatlarini almashtiring
```

`.env.example` — pinlangan versiyalar (`VERSION`, `ELASTICSEARCH_VERSION`, `POSTGRES_VERSION`, `REDIS_VERSION`, `MEMCACHE_VERSION`), port (`NGINX_EXPOSE_PORT`, `NGINX_BIND=127.0.0.1`), DB (`POSTGRES_*`) va `ELASTICSEARCH_JAVA_OPTS` shabloni. `.env.dist` — upstream'ning asl namunasi (pinlanmagan). `BACKUP_TIME` (standart `03:00`) va `HOLD_DAYS` (standart `10`) `.env.example` da yo'q: ular `docker-compose.yml` dagi standart qiymatlar; kerak bo'lsa `.env` ga qo'shing.

`.env` — **sirlar** saqlanadi, git'ga qo'shilmaydi (`.gitignore` da). `POSTGRES_PASS` ni `CHANGE_ME_...` qiymatidan albatta almashtiring (kuchli parol: `openssl rand -base64 24 | tr -d '/+=' | cut -c1-32`). Qiymatlarni hujjatga yoki git'ga yozmang (`docs/security.md`).

Avtomatik sozlash uchun `config/zammad.env.example` dagi kerakli qatorlarni (`ZAMMAD_ADMIN_EMAIL`, `ZAMMAD_ADMIN_PASSWORD`, `ZAMMAD_DEMO_PASSWORD`, `ZAMMAD_DEMO_DOMAIN`, ...) `.env` ga ko'chiring va parollarni almashtiring. Skriptlar uchun (ixtiyoriy): `COMPOSE_PROJECT_NAME` (standart `helpdesk`), `HELPDESK_BACKUP_DIR`, `HELPDESK_BACKUP_KEEP`, `HELPDESK_ENV_FILE`.

Lokal override: `cp config/docker-compose.override.example.yml docker-compose.override.yml` (git'da yo'q; Compose uni avtomatik oladi). U nginx'ni faqat `127.0.0.1:8080` ga bog'laydi va nginx / Elasticsearch / websocket uchun healthcheck qo'shadi.

## 3. Ishga tushirish

Autowizard faqat **birinchi o'rnatishda** (bo'sh baza) ishlaydi, shuning uchun uni stekni birinchi marta ishga tushirishdan oldin tayyorlang:

```bash
bash scripts/render-autowizard.sh --write-env      # .env ga AUTOWIZARD_JSON (base64) va AUTOWIZARD_RELATIVE_PATH yozadi
docker compose -p helpdesk up -d
docker compose -p helpdesk ps
docker compose -p helpdesk logs -f zammad-init     # migratsiya tugashini kuzating
```

Birinchi ishga tushirish bir necha daqiqa oladi (image'larni yuklab olish, DB migratsiyasi). `zammad-railsserver` holati `healthy` bo'lgach <http://127.0.0.1:8080> ni oching.

## 4. Birinchi kirish va sozlash

**Avtomatik yo'l (tavsiya):** autowizard administrator, tashkilot, guruhlar va parol siyosatini yaratadi. Agar stek allaqachon bo'sh bazada ishga tushgan bo'lsa-yu wizard bajarilmagan bo'lsa, `docs/configuration.md` (2-bo'lim) dagi buyruq bilan fayl yoziladi va `/api/v1/getting_started/auto_wizard` chaqiriladi. Keyin:

```bash
bash scripts/setup-zammad.sh --dry-run     # faqat ulanish va autentifikatsiya
bash scripts/setup-zammad.sh               # SLA, trigger, overview, demo foydalanuvchilar (idempotent)
```

`category` maydoni yaratilgach Zammad API qisqa muddat `502` qaytaradi — `docker compose -p helpdesk restart zammad-railsserver zammad-scheduler zammad-websocket` qiling va skriptni qayta ishga tushiring.

**Qo'lda yo'l:** autowizard ishlatilmasa, brauzerda `http://127.0.0.1:8080` — sozlash ustasi ochiladi: administrator hisobini yarating (o'zingiz tanlagan kuchli parol), tashkilot nomi va tizim URL'ini kiriting. E-pochta kanali alohida sozlanadi (`docs/email-setup.md`); u sozlanmaguncha tizim xat yubormaydi.

Hisob ma'lumotlari bu hujjatda berilmaydi; ular `.env` da (`ZAMMAD_ADMIN_EMAIL`, `ZAMMAD_ADMIN_PASSWORD`, `ZAMMAD_DEMO_PASSWORD`).

## 5. Tekshirish

```bash
docker compose -p helpdesk ps                       # barcha servislar Up / healthy
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8080/
bash scripts/health-check.sh                        # servislar + HTTP (chiqish kodi 0 = yaxshi)
```

## 6. To'xtatish / qayta ishga tushirish

```bash
docker compose -p helpdesk stop        # ma'lumotlar saqlanadi
docker compose -p helpdesk start
```

> **Ogohlantirish:** `docker compose down -v` barcha volume'larni (DB, fayllar) **o'chiradi**. Ma'lumotlarni saqlamoqchi bo'lsangiz hech qachon `-v` ishlatmang.

## 7. Yangilash (qisqacha)

1. `bash scripts/backup.sh` bilan zaxira oling.
2. `.env` da `VERSION` ni yangilang (Zammad yo'riqnomasi bo'yicha ketma-ket versiyalar).
3. `docker compose -p helpdesk pull && docker compose -p helpdesk up -d`.

## 8. Muammolar

| Belgi | Tekshiring |
|-------|------------|
| Sahifa ochilmaydi | `docker compose -p helpdesk ps`, `logs zammad-railsserver` |
| Elasticsearch ishga tushmaydi | RAM yetarlimi; Docker Desktop (WSL2) xotirasini oshiring |
| 8080 band | `.env` da `NGINX_EXPOSE_PORT=8081` |
| Skript `/opt/...` yo'lini buzadi (Git Bash) | Skriptlar `MSYS_NO_PATHCONV=1` ni o'zi o'rnatadi |

## 9. HTTPS (production uchun, jonli sinalmagan)

Mahalliy ishlatishda HTTPS shart emas. Production uchun `config/nginx/https-letsencrypt.yml` (nginx-proxy + acme-companion) tayyorlangan; u haqiqiy domen va bo'sh 80/443 portlarni talab qiladi, shu sabab bu mashinada **ishga tushirib sinalmagan**. Qarang: `config/nginx/README.md`.
