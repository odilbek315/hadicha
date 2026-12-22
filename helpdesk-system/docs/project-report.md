# Loyiha hisoboti (skelet)

> Qoralama: `[...]` bilan belgilangan joylar loyiha yakunida to'ldiriladi. Natijalar faqat haqiqiy testlardan keyin yoziladi.

## Titul

- Mavzu: Zammad asosida helpdesk (qo'llab-quvvatlash) tizimini Docker'da joriy etish
- Muallif: [ism] | Guruh: [guruh] | Rahbar: [ism] | Sana: [sana]

## 1. Kirish va dolzarblik

[Nima uchun helpdesk tizimi kerak; murojaatlarni tartibga solish, javob vaqtini kuzatish.]

## 2. Maqsad

Docker Compose yordamida Zammad helpdesk tizimini o'rnatish, rollar (administrator, operator, mijoz) bo'yicha tiket hayotiy siklini sozlash, zaxira va tiklashni ta'minlash, hujjatlashtirish.

## 3. Vazifalar

1. Zammad stekini (nginx, Rails, WebSocket, PostgreSQL, Redis, Memcached, Elasticsearch) ishga tushirish.
2. Administrator, operator va mijoz rollarini sozlash.
3. Tiket jarayonini (yaratish, biriktirish, ustuvorlik, javob, holat, yopish) tekshirish.
4. Dashboard statistikasini ko'rsatish.
5. Zaxira (`scripts/backup.sh`) va tiklash (`scripts/restore.sh`) mexanizmini yaratish va sinash.
6. Xavfsizlik choralari va hujjatlarni tayyorlash.

## 4. Texnologiyalar

| Texnologiya | Vazifasi |
|-------------|----------|
| Zammad | Helpdesk ilovasi |
| Docker, Docker Compose >= 2.23.1 | Konteynerlash va orkestratsiya |
| PostgreSQL | Ma'lumotlar bazasi |
| Redis, Memcached | Kesh va navbatlar |
| Elasticsearch | Qidiruv |
| nginx | Reverse proxy |
| Bash | Zaxira/tiklash skriptlari |

## 5. Arxitektura

[`docs/architecture.md` dagi diagrammani kiriting va izohlang.]

## 6. Amalga oshirish

[O'rnatish bosqichlari (`docs/installation.md`), sozlamalar, skriptlar. Skrinshotlar.]

## 7. Natijalar

| № | Stsenariy | Natija | Dalil |
|---|-----------|--------|-------|
| 1–12 | [`docs/testing.md` dan ko'chiring] | [KUTILMOQDA] | [skrinshot] |

[Tahlil: nimalar ishladi, qanday muammolar uchradi va qanday hal qilindi.]

## 8. Xavfsizlik

[`docs/security.md` xulosasi.]

## 9. Xulosa

[Maqsadga erishilganligi, cheklovlar, kelgusi ishlar (e-pochta kanali, SLA, monitoring, TLS) — loyiha yakunida yoziladi.]

## 10. Foydalanilgan manbalar

- Zammad hujjatlari: <https://docs.zammad.org/>
- Zammad Docker Compose: <https://github.com/zammad/zammad-docker-compose>
- Docker Compose hujjatlari: <https://docs.docker.com/compose/>

## Ilovalar

- A. Skrinshotlar [ ]
- B. Zaxira/tiklash buyruqlari chiqishi [ ]
- C. `docs/testing.md` [ ]
