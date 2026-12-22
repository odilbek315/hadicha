# Himoya (demo) stsenariyi

Davomiyligi: ~10–12 daqiqa. Hisob ma'lumotlarini oldindan tayyorlab, parol menejerida saqlang (ekranga chiqarmang).

## 0. Tayyorgarlik (himoyadan oldin)

- [ ] `docker compose -p helpdesk ps` — hamma servis Up/healthy
- [ ] Brauzerda 3 ta profil/oyna: administrator, operator, mijoz
- [ ] Bitta zaxira oldindan olingan; `helpdesk-restore-test` muhiti ko'tarilgan (port 8081)
- [ ] Terminal (Git Bash) `helpdesk-system` papkasida

## 1. Kirish (1 daq)

Maqsad va arxitektura: `docs/architecture.md` diagrammasini ko'rsating (nginx -> Rails/WebSocket -> PostgreSQL/Redis/Elasticsearch).

## 2. Tizim ishlayapti (1 daq)

```bash
docker compose -p helpdesk ps
```
Brauzerda `http://localhost:8080` — login sahifasi.

## 3. Administrator (2 daq)

1. Administrator sifatida kiring.
2. *Manage -> Users* — operator yarating (rol Agent, guruh ruxsati).
3. Dashboard'ni ko'rsating.

## 4. Mijoz tiketi (1 daq)

Mijoz oynasida *New Ticket*: mavzu va tavsif yozing -> *Create*. Tiket `new` holatida.

## 5. Operator ishi (3 daq)

1. Operator oynasida yangi tiketni toping.
2. Owner = operator; Priority = `3 high`; *Update*.
3. Javob yozing (Reply) -> mijoz oynasida javobni ko'rsating.
4. State -> `open`, so'ng `closed`.

## 6. Dashboard (1 daq)

Administrator oynasida Dashboard: tiketlar soni va holatlar o'zgarganini ko'rsating.

## 7. Zaxira (1 daq)

```bash
bash scripts/backup.sh
ls backups/ && cat backups/$(cat backups/LATEST)/manifest.txt
(cd backups/$(cat backups/LATEST) && sha256sum -c SHA256SUMS)
```

## 8. Tiklash — faqat TEST muhitida (2 daq)

```bash
bash scripts/restore.sh backups/<vaqt> --dry-run          # asosiy tizim: faqat reja
COMPOSE_PROJECT_NAME=helpdesk-restore-test NGINX_EXPOSE_PORT=8081 \
  bash scripts/restore.sh backups/<vaqt> --yes --no-pre-backup
```
`http://localhost:8081` da tiket va fayllar tiklanganini ko'rsating. **Asosiy (`helpdesk`) tizimga `--yes` bilan tiklash demo qilinmaydi.**

## 9. Xulosa va savollar

`docs/testing.md` jadvalini (haqiqiy natijalar bilan) va `docs/security.md` asosiy fikrlarini ayting.

## Zaxira reja (agar nimadir ishlamasa)

- Skrinshotlar va oldindan olingan terminal chiqishlari ilovada tayyor tursin.
- Servis ishlamasa: `docker compose -p helpdesk logs --tail=50 <servis>`.
