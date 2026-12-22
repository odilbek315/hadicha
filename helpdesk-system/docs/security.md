# Xavfsizlik

## 1. Sirlar va hisob ma'lumotlari

- `.env` va zaxira nusxalari (`backups/`) **git'ga kiritilmaydi** (`.gitignore`). `.env` fayliga faqat egasi kirishi kerak.
- `.env.example` da faqat `CHANGE_ME_...` o'rinbosarlari bor; haqiqiy parollarni (`POSTGRES_PASS`, `ZAMMAD_ADMIN_PASSWORD`, `ZAMMAD_DEMO_PASSWORD`) faqat `.env` ga yozing. `POSTGRES_SUPERUSER_PASS` alohida qo'yilishi mumkin (izohlangan, ixtiyoriy).
- Autowizard shabloni (`config/autowizard.json`) parol saqlamaydi; `render-autowizard.sh` parolni `.env` dan olib, `AUTOWIZARD_JSON` (base64) sifatida `.env` ga yozadi — demak `.env` ichida admin paroli bor va uni git'ga kiritmaslik shart. `setup-zammad.sh` tashqaridan berilgan demo parolni chiqarmaydi (faqat o'zi yaratgan tasodifiy parolni, bir marta).
- Parollarni hujjat, skript, skrinshot yoki hisobotga yozmang. Parol menejeridan foydalaning.
- Administrator parolini o'zingiz tanlaysiz (autowizard uchun `.env` da yoki sozlash ustasida); umumiy/standart parol ishlatmang. Parol siyosati autowizard orqali qo'llangan: kamida 10 belgi, maxsus belgi talab qilinadi (jonli tekshirilgan: zaif parol rad etiladi).

## 2. Tarmoq

- Faqat `zammad-nginx` porti hostga ochiq va `docker-compose.override.yml` orqali **faqat `127.0.0.1`** ga bog'langan (`NGINX_BIND`; boshqa qurilmalardan kirish uchun `0.0.0.0` qilinadi — bu holda TLS kerak). PostgreSQL, Redis, Memcached, Elasticsearch hostga chiqarilmagan (ularga `scenarios/add-hostport-to-elasticsearch.yml` kabi qo'shimchalarni faqat zarurat bo'lsa ulang).
- Elasticsearch `xpack.security.enabled=false` (rasmiy konfiguratsiya) — shuning uchun uni hech qachon internetga ochmang.
- Internetga chiqarishda TLS kerak: `config/nginx/https-letsencrypt.yml` (nginx-proxy + Let's Encrypt; **tayyorlangan, lekin jonli sinalmagan** — domen va 80/443 portlar kerak) yoki `scenarios/add-nginx-proxy-manager.yml`; `.env` da `ZAMMAD_HTTP_TYPE=https`, `ZAMMAD_FQDN`, `NGINX_SERVER_SCHEME=https`.
- Brandmauer: tashqaridan faqat 80/443 (yoki tanlangan port).

## 3. Kirish nazorati

- Rollar: Admin / Agent (operator) / Customer. Operatorlarga faqat kerakli **guruhlar**ga ruxsat bering (eng kam huquq tamoyili).
- Administrator hisobi sonini kamaytiring; kundalik ishda operator hisobidan foydalaning. Eslatma: demo/test uchun administratorga 4 guruhning hammasiga `full` huquq berilgan (aks holda u faqat `Users` guruhini ko'radi) — production'da huquqlarni cheklang.
- Ketgan xodim hisobini darhol o'chiring/faolsizlantiring.
- Zammad'da ikki bosqichli autentifikatsiyani (Admin -> Settings -> Security) yoqish tavsiya etiladi (loyihada yoqilmagan/sinalmagan).
- Ommaviy veb-forma (`form_submit`) standart holatda o'chirilgan; testda yoqilgan va tiketlar `Users` guruhiga tushadi. Ochiq internetga chiqarishda spamga qarshi himoyani (token, CAPTCHA/cheklov) alohida ko'rib chiqing.

## 4. Ma'lumotlarni himoyalash

- PostgreSQL ilova roli superuser emas: Zammad faqat o'z bazasiga egalik qiladi (rasmiy compose'da shunday).
- Zaxira fayllari `600`/`700` ruxsatlari bilan yaratiladi (Linux/macOS/WSL; Windows'da papkaga NTFS ruxsatlarini cheklang). Ularda shaxsiy ma'lumotlar bor — shifrlangan diskda saqlang va tashqi qurilmaga nusxalang.
- Zaxiralar SHA-256 bilan tekshiriladi; tiklashdan oldin checksum majburiy.
- Zammad `storage_provider = DB` bilan ishlaydi: biriktirmalar `db.dump` ichida, `storage.tar.gz` deyarli bo'sh. `.env` zaxiraga kirmaydi — uni alohida va xavfsiz saqlang.

## 5. Yangilanishlar

- `VERSION` ni muntazam yangilang va Zammad xavfsizlik e'lonlarini kuzating. Yangilashdan oldin zaxira oling.
- Konteyner image'larini faqat rasmiy manbalardan (`ghcr.io/zammad/zammad`, `postgres`, `redis`, `elasticsearch`, `memcached`) oling.

## 6. Operatsion xavfsizlik

- `docker compose down -v` va `docker volume rm` — ma'lumotlarni yo'qotadi; faqat test loyihada (`helpdesk-restore-test`) ishlating.
- Tiklash skripti `--yes`siz hech narsani o'zgartirmaydi va avval xavfsizlik zaxirasini oladi.
- Loglarda shaxsiy ma'lumot bo'lishi mumkin; ularni ommaga bermang.

## 7. Tekshiruv ro'yxati (topshirishdan oldin)

- [ ] `.env` git'da yo'q (`git status`, `git check-ignore .env`)
- [ ] `CHANGE_ME` qiymatlari almashtirilgan (DB, admin, demo parollar)
- [ ] Faqat 8080 (yoki proxy) ochiq va `127.0.0.1` ga bog'langan (yoki TLS bor)
- [ ] Zaxira olingan va tiklash test muhitida sinalgan
- [ ] Ishlatilmayotgan hisoblar o'chirilgan
