# Himoya (demo) stsenariysi

Davomiyligi: ~12 daqiqa (zaxira bilan, 14 daqiqagacha). Manzil: **http://127.0.0.1:8080**. Hisob ma'lumotlari `.env` faylida (`ZAMMAD_ADMIN_EMAIL`, `ZAMMAD_ADMIN_PASSWORD`, `ZAMMAD_DEMO_PASSWORD`); ularni ekranga chiqarmang va hujjatga yozmang. Demo foydalanuvchilar: `agent.tech@example.com`, `agent.sales@example.com`, `agent.general@example.com`, mijoz `customer.demo@example.com` (parol — `ZAMMAD_DEMO_PASSWORD`).

## 0. Tayyorgarlik (himoyadan 15 daqiqa oldin)

- [ ] `docker compose -p helpdesk ps` — hamma servis Up/healthy (`zammad-init` — `exited(0)`, bu normal); `bash scripts/health-check.sh` — chiqish kodi 0
- [ ] Brauzerda 3 ta alohida profil/inkognito oyna: administrator, operator (`agent.tech`), mijoz (`customer.demo`) — oldindan kirib qo'ying
- [ ] Terminal (Git Bash) `helpdesk-system` papkasida; `.env` fayli ekranda **ochilmasin**
- [ ] Bitta yangi zaxira olingan (`bash scripts/backup.sh`); `docs/testing.md`, `docs/architecture.md`, `screenshots/` ochiq
- [ ] Oldindan tayyor tiket: yopilgan #36003 (Technical Support, `printer-log.txt` ilovasi bilan) — zaxira materiali sifatida

## 1. Kirish (1 daq)

Maqsad: Docker Compose'da Zammad helpdesk, 3 rol, zaxira/tiklash. `docs/architecture.md` dagi Mermaid diagrammani ko'rsating: nginx -> Rails/WebSocket -> PostgreSQL/Redis/Memcached/Elasticsearch; hostga faqat nginx ochiq.

## 2. Tizim ishlayapti (1 daq)

```bash
docker compose -p helpdesk ps
bash scripts/health-check.sh
```
Brauzerda `http://127.0.0.1:8080` — login sahifasi. **Kutilgan:** 9 servis Up, health-check `[OK]` qatorlari.

## 3. Administrator (2 daq)

1. Administrator oynasi: *Dashboard*; *Admin (shesternya) -> Manage -> Groups* (Technical / Sales / General), *Users* (3 agent + mijoz), *SLAs* (Normal / High / Urgent), *Trigger* (`[Helpdesk] ...`), *Overviews*.
2. (Ixtiyoriy, jonli) *Manage -> Users -> New User*: rol **Agent**, guruh `Technical Support` — `full`. **Kutilgan:** foydalanuvchi ro'yxatda paydo bo'ladi.

## 4. Mijoz tiketi (1 daq)

Mijoz oynasi (`customer.demo`): *New Ticket* -> guruh `Technical Support`, mavzu va tavsif (ixtiyoriy fayl) -> *Create*. **Kutilgan:** tiket raqami (36xxx), holat `new`, priority `2 normal`.

## 5. Operator ishi (3 daq)

Operator oynasi (`agent.tech`):

1. Yangi tiketni `Helpdesk: New` overview'idan toping va oching.
2. *Owner* = o'zi -> *Update*. **Kutilgan:** tarixda `owner` o'zgardi; trigger `[Helpdesk] Ticket assigned - notify agent` ishga tushadi (logda ko'rinadi).
3. *Priority* = `3 high` -> *Update*. **Kutilgan:** SLA High qo'llandi (eskalatsiya vaqtlari yangilanadi).
4. Javob: **ichki izoh (*Note*)** yoki tiket ichidagi javob yozing; mijoz oynasida tiketni yangilab ko'ring. Email haqiqatda ketmasligini **o'zingiz ayting** (SMTP yo'q, 7-test qisman).
5. *State*: `open` -> `pending reminder` -> `open` -> `closed` -> *Update*. **Kutilgan:** tiket "Open" ro'yxatidan chiqadi; trigger "closed - notify customer" ishga tushadi (logda), xat yetkazilmaydi.

Logni ko'rsatish (ixtiyoriy): `docker compose -p helpdesk logs --tail=200 zammad-railsserver | grep "Execute trigger"`.

## 6. Dashboard / statistika (1 daq)

Administrator oynasi: chap panelda `Helpdesk: New / Open / Pending / Work by agent / Work by group / SLA breached` sonlari; *Dashboard*. **Kutilgan:** sonlar tiket holatlari bilan mos (testda: jami 12 tiket, new 6, open 2, pending 1, closed 3). Eslatma: "o'rtacha hal qilish vaqti" standart dashboard ko'rsatkichi emas — testda API/`jq` bilan hisoblangan; Reporting/XLSX UI tekshirilmagan.

## 7. Zaxira (1 daq)

```bash
bash scripts/backup.sh
ls backups/ && cat backups/$(cat backups/LATEST)/manifest.txt
(cd backups/$(cat backups/LATEST) && sha256sum -c SHA256SUMS)
```
**Kutilgan:** `db.dump: OK`, `storage.tar.gz: OK`, `manifest.txt: OK`. Ayting: biriktirmalar `db.dump` ichida (`storage_provider = DB`), shuning uchun `storage.tar.gz` deyarli bo'sh.

## 8. Tiklash — faqat TEST muhitida (2 daq)

Tiklash ~1–3 daqiqa oladi — jonli bajarish o'rniga `docs/testing.md` (11–12-qatorlar) va `docs/backup-restore.md` (4-bo'lim) dagi oldindan olingan natijalarni ko'rsating; vaqt bo'lsa:

```bash
bash scripts/restore.sh backups/<vaqt> --dry-run     # asosiy tizim: faqat tekshiruv va reja, hech narsa o'zgarmaydi
```
Test muhitida tiklash (alohida loyiha, port 8081, `HELPDESK_ENV_FILE`) — `docs/backup-restore.md` dagi ketma-ketlik bo'yicha. **Asosiy (`helpdesk`) tizimga `--yes` bilan tiklash demo qilinmaydi.**

## 9. Xulosa va savollar (1 daq)

`docs/testing.md` jadvali: 1–6, 8–10 o'tdi, 7 qisman (email yo'q); zaxira/tiklash natijalari jadvalda. Cheklovlar halol aytiladi (`docs/project-report.md`, 9-bo'lim).

## Zaxira reja (agar nimadir ishlamasa)

| Muammo | Nima qilish |
|--------|-------------|
| Sahifa ochilmaydi / 502 | `docker compose -p helpdesk ps`; `docker compose -p helpdesk logs --tail=50 zammad-railsserver`; 502 qisqa vaqt normal (qayta ishga tushish) — 30–60 s kuting |
| Servis tushib qolgan | `docker compose -p helpdesk up -d` (ma'lumot saqlanadi). **`down -v` ishlatmang** |
| Login ishlamaydi | Parolni `.env` dan oling; "Too many failed logins" bo'lsa 1–2 daq kuting yoki boshqa foydalanuvchi bilan kiring |
| Tiket yaratish xato beradi (`Not authorized`) | Foydalanuvchining guruh huquqini tekshiring (*Manage -> Users*), admin uchun 4 guruhga `full` bo'lishi kerak |
| Hamma narsa ishlamasa | `screenshots/01..11-*.png` va `docs/testing.md` dalillarini ko'rsating; terminal chiqishlari oldindan saqlangan bo'lsin |

## Mumkin bo'lgan savollar va qisqa javoblar

| Savol | Qisqa javob |
|-------|-------------|
| Nega Zammad? | Ochiq kod (AGPLv3), tayyor tiket/SLA/trigger/overview/rollar, REST API, Docker bilan oson o'rnatiladi. |
| Nega PostgreSQL, Redis, Elasticsearch? | PG — ma'lumotlar; Redis/Memcached — kesh va websocket; Elasticsearch — to'liq matnli qidiruv. Rasmiy stek shularni talab qiladi. |
| Mijozga email ketdimi? | Yo'q. SMTP kanali sozlanmagan (server ma'lumotlari berilmagan). Trigger ishlaydi, lekin yetkazish `fail`. Yechim `docs/email-setup.md` da (jonli sinalmagan). |
| Zaxira ishlashini qanday bilasiz? | `sha256sum -c`, `pg_restore --list`, va test loyihada (`helpdesk-restore-test`) tiklab, tiket/qidiruv/fayl yo'lini tekshirdik (`testing.md`). |
| Biriktirmalar qayerda? | Zammad `storage_provider = DB`: bazada, `db.dump` ichida; `storage.tar.gz` deyarli bo'sh. |
| Nega admin 4 guruhga huquqli? | Zammad'da guruh huquqi avtomatik berilmaydi; admin faqat `Users` ni ko'rardi. Test qulayligi uchun `full` berildi; production'da cheklanadi. |
| SLA vaqtlari haqiqiymi? | Birinchi javob vaqtlari talabdan; yechim vaqtlari demo qiymatlar. Admin *Manage -> SLAs* da o'zgartiradi. |
| Urgent ustuvorlik qayerdan? | Zammad'da standart emas; `setup-zammad.sh` API orqali qo'shgan. |
| HTTPS bormi? | `config/nginx/https-letsencrypt.yml` tayyor, lekin domen va 80/443 portlar yo'qligi uchun jonli sinalmagan. Hozir `127.0.0.1:8080`. |
| O'rtacha hal qilish vaqti? | Standart dashboard ko'rsatkichi emas; API natijasidan `jq` bilan hisoblandi (demo ma'lumot, ma'nosiz tez). Reporting/XLSX tekshirilmagan. |
| Sozlash qo'lda qilinganmi? | Yo'q: `render-autowizard.sh` + `setup-zammad.sh`, idempotent (qayta ishga tushirsa `Created 0, Failed 0`). |
| Qanday muammolar bo'ldi? | `.env` dagi apostrof, base64 `AUTOWIZARD_JSON`, trigger operatori `422`, object-manager keyin `502` va qayta ishga tushirish, biriktirmalar bazada (`project-report.md`, 8-bo'lim). |
| Xavfsizlik? | Sirlar faqat `.env` (git'da yo'q), faqat nginx `127.0.0.1` da ochiq, parol siyosati, zaxira SHA-256 va `600/700` ruxsat (`security.md`). |
