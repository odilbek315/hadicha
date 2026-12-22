# Xavfsizlik

## 1. Sirlar va hisob ma'lumotlari

- `.env` va zaxira nusxalari (`backups/`) **git'ga kiritilmaydi** (`.gitignore`). `.env` fayliga faqat egasi kirishi kerak.
- Standart parollar (`POSTGRES_PASS=zammad`) faqat lokal sinov uchun. Haqiqiy foydalanishdan oldin o'zgartiring; `POSTGRES_SUPERUSER_PASS` alohida qo'yilishi mumkin.
- Parollarni hujjat, skript, skrinshot yoki hisobotga yozmang. Parol menejeridan foydalaning.
- Administrator parolini sozlash ustasida o'zingiz tanlaysiz; umumiy/standart parol ishlatmang.

## 2. Tarmoq

- Faqat `zammad-nginx` porti (standart 8080) hostga ochiq. PostgreSQL, Redis, Memcached, Elasticsearch hostga chiqarilmagan (ularga `scenarios/add-hostport-to-elasticsearch.yml` kabi qo'shimchalarni faqat zarurat bo'lsa ulang).
- Elasticsearch `xpack.security.enabled=false` (rasmiy konfiguratsiya) — shuning uchun uni hech qachon internetga ochmang.
- Internetga chiqarishda TLS kerak: reverse proxy (masalan `scenarios/add-nginx-proxy-manager.yml`) va `.env` da `ZAMMAD_HTTP_TYPE=https`, `ZAMMAD_FQDN`, `NGINX_SERVER_SCHEME=https`.
- Brandmauer: tashqaridan faqat 80/443 (yoki tanlangan port).

## 3. Kirish nazorati

- Rollar: Admin / Agent (operator) / Customer. Operatorlarga faqat kerakli **guruhlar**ga ruxsat bering (eng kam huquq tamoyili).
- Administrator hisobi sonini kamaytiring; kundalik ishda operator hisobidan foydalaning.
- Ketgan xodim hisobini darhol o'chiring/faolsizlantiring.
- Zammad'da ikki bosqichli autentifikatsiyani (Admin -> Settings -> Security) yoqish tavsiya etiladi.

## 4. Ma'lumotlarni himoyalash

- PostgreSQL ilova roli superuser emas: Zammad faqat o'z bazasiga egalik qiladi (rasmiy compose'da shunday).
- Zaxira fayllari `600`/`700` ruxsatlari bilan yaratiladi (Linux/macOS/WSL; Windows'da papkaga NTFS ruxsatlarini cheklang). Ularda shaxsiy ma'lumotlar bor — shifrlangan diskda saqlang va tashqi qurilmaga nusxalang.
- Zaxiralar SHA-256 bilan tekshiriladi; tiklashdan oldin checksum majburiy.

## 5. Yangilanishlar

- `VERSION` ni muntazam yangilang va Zammad xavfsizlik e'lonlarini kuzating. Yangilashdan oldin zaxira oling.
- Konteyner image'larini faqat rasmiy manbalardan (`ghcr.io/zammad/zammad`, `postgres`, `redis`, `elasticsearch`, `memcached`) oling.

## 6. Operatsion xavfsizlik

- `docker compose down -v` va `docker volume rm` — ma'lumotlarni yo'qotadi; faqat test loyihada (`helpdesk-restore-test`) ishlating.
- Tiklash skripti `--yes`siz hech narsani o'zgartirmaydi va avval xavfsizlik zaxirasini oladi.
- Loglarda shaxsiy ma'lumot bo'lishi mumkin; ularni ommaga bermang.

## 7. Tekshiruv ro'yxati (topshirishdan oldin)

- [ ] `.env` git'da yo'q (`git status`, `git check-ignore .env`)
- [ ] Standart DB paroli almashtirilgan
- [ ] Faqat 8080 (yoki proxy) ochiq
- [ ] Zaxira olingan va tiklash test muhitida sinalgan
- [ ] Ishlatilmayotgan hisoblar o'chirilgan
