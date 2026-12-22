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

## 2. Sozlash

```bash
cd helpdesk-system
cp .env.dist .env        # kerak bo'lsa tahrirlang
```

`.env` — **sirlar** saqlanadi, git'ga qo'shilmaydi (`.gitignore` da). Production uchun kamida `POSTGRES_PASS` ni standart (`zammad`) qiymatdan o'zgartiring (`docs/security.md`). Qiymatlarni hujjatga yoki git'ga yozmang.

Muhim o'zgaruvchilar: `VERSION`, `NGINX_EXPOSE_PORT`, `POSTGRES_PASS`, `ELASTICSEARCH_JAVA_OPTS`, `BACKUP_TIME`, `HOLD_DAYS`, `TZ`. Skriptlar uchun (ixtiyoriy): `COMPOSE_PROJECT_NAME` (standart `helpdesk`), `HELPDESK_BACKUP_DIR`, `HELPDESK_BACKUP_KEEP`.

## 3. Ishga tushirish

```bash
docker compose -p helpdesk up -d
docker compose -p helpdesk ps
docker compose -p helpdesk logs -f zammad-init     # migratsiya tugashini kuzating
```

Birinchi ishga tushirish bir necha daqiqa oladi (image'larni yuklab olish, DB migratsiyasi). `zammad-railsserver` holati `healthy` bo'lgach brauzerda <http://localhost:8080> ni oching.

## 4. Birinchi kirish (Getting Started wizard)

1. Brauzerda `http://localhost:8080` — sozlash ustasi ochiladi.
2. Administrator hisobini yarating (ism, e-pochta, **o'zingiz tanlagan kuchli parol**).
3. Tashkilot nomi va tizim URL manzilini kiriting.
4. E-pochta kanalini keyinroq sozlash mumkin.

(Hisob ma'lumotlari bu hujjatda berilmaydi; ularni parol menejerida saqlang.)

## 5. Tekshirish

```bash
docker compose -p helpdesk ps                       # barcha servislar Up / healthy
curl -s -o /dev/null -w '%{http_code}\n' http://localhost:8080/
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
