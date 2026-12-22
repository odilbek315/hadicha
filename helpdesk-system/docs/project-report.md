# Loyiha hisoboti

**Mavzu:** Zammad asosida helpdesk (qo'llab-quvvatlash) tizimini Docker Compose'da joriy etish, sozlash, sinash va zaxiralash

> Muallif: [ism] | Guruh: [guruh] | Rahbar: [ism] | Sana: 2026-12-22 (sinov sanasi). Qavs ichidagi joylarni topshirishdan oldin to'ldiring.
> Hisobotda parol, kalit yoki boshqa sir yo'q; ular faqat `.env` da (git'ga kirmaydi). Barcha test ma'lumotlari demo.

## 1. Kirish va dolzarblik

Tashkilotga kelgan murojaatlar (texnik nosozlik, savdo, umumiy savollar) e-pochta yoki og'zaki yo'llar bilan tarqoq kelsa, ular yo'qoladi, kim javob berayotgani noma'lum va javob muddati nazorat qilinmaydi. Helpdesk tizimi har bir murojaatni **tiket** sifatida qayd etadi, mas'ul operatorga biriktiradi, ustuvorlik va SLA bo'yicha muddatini kuzatadi hamda tarixini saqlaydi. Zammad — ochiq kodli (AGPLv3), ko'p kanalli va qidiruv hamda rollar bilan ta'minlangan tayyor helpdesk; Docker Compose esa uni bir buyruq bilan, takrorlanadigan tarzda ishga tushirishga imkon beradi.

## 2. Maqsad

Docker Compose yordamida Zammad helpdesk tizimini o'rnatish, rollar (administrator, operator, mijoz) bo'yicha tiket hayotiy siklini sozlash va sinash, zaxira va tiklashni ta'minlash hamda hammasini hujjatlashtirish.

## 3. Vazifalar va ularning holati

| № | Vazifa | Holat |
|---|--------|-------|
| 1 | Zammad stekini (nginx, Rails, WebSocket, scheduler, PostgreSQL, Redis, Memcached, Elasticsearch) ishga tushirish | Bajarildi (9 servis Up, `zammad-init` bir martalik) |
| 2 | Administrator, operator, mijoz rollarini sozlash | Bajarildi (o'rnatilgan `Admin`/`Agent`/`Customer` rollari + 3 demo agent, 1 demo mijoz) |
| 3 | Tiket jarayonini tekshirish: yaratish, biriktirish, ustuvorlik, javob, holat, yopish | Bajarildi; javob qadami **qisman** (email yetkazilmaydi) |
| 4 | SLA, triggerlar, overview'lar (dashboard ro'yxatlari) | Bajarildi (`setup-zammad.sh`, idempotent) |
| 5 | Statistika ko'rsatish | Bajarildi (overview sonlari qo'lda sanash bilan mos); Reporting UI tekshirilmagan |
| 6 | Zaxira (`backup.sh`) va tiklash (`restore.sh`) | Skriptlar yaratilgan va sinalgan — natija: `docs/testing.md` (11–12-qatorlar) |
| 7 | Xavfsizlik va hujjatlar | Bajarildi (`docs/security.md` va boshqa hujjatlar) |
| 8 | HTTPS (Let's Encrypt) | Konfiguratsiya tayyorlangan, **jonli sinalmagan** |

## 4. Texnologiyalar va qarorlar

| Texnologiya | Vazifasi | Nima uchun tanlandi |
|-------------|----------|---------------------|
| Zammad 7.3.1 | Helpdesk ilovasi | Tayyor tiket, SLA, trigger, overview, rollar, REST API; ochiq kod |
| Docker, Docker Compose >= 2.23.1 | Konteynerlash | Bir buyruqli o'rnatish, takrorlanuvchanlik; rasmiy `zammad-docker-compose` asos qilib olindi |
| PostgreSQL 17 | Asosiy baza | Zammad tomonidan qo'llab-quvvatlanadi, `pg_dump` bilan ishonchli zaxira |
| Redis, Memcached | Kesh, websocket/navbatlar | Rasmiy stekning qismi |
| Elasticsearch 9 | To'liq matnli qidiruv | Zammad qidiruvi uchun tavsiya etilgan |
| nginx | Reverse proxy, yagona kirish nuqtasi | Rasmiy stekda bor; hostga faqat shu port ochiladi |
| nginx-proxy + Let's Encrypt | Production TLS | **Tayyorlangan** (`config/nginx/`), domen va 80/443 portlar yo'qligi sababli jonli sinalmagan |
| Bash + `curl` + `jq` | Avtomatlashtirish | Zaxira/tiklash, autowizard, REST API orqali idempotent sozlash |

Asosiy qarorlar: (1) versiyalar `.env.example` da qat'iy pinlangan; (2) nginx faqat `127.0.0.1:8080` ga bog'langan (`docker-compose.override.yml`), qolgan servislar hostga ochilmagan; (3) sozlash qo'lda emas, `setup-zammad.sh` orqali REST API bilan — qayta ishga tushirsa dublikat yaratmaydi (`Created 0, Already present 34, Failed 0`); (4) zaxira — rasmiy `zammad-backup` ustiga qo'shimcha, SHA-256 bilan tekshiriladigan `backup.sh`; tiklash avval alohida test loyihada (`helpdesk-restore-test`) sinaladi.

## 5. Arxitektura

Mijoz/operator/administrator brauzeri `zammad-nginx` ga ulanadi; nginx so'rovni `zammad-railsserver` ga, real vaqtli kanalni `zammad-websocket` ga yo'naltiradi. Ma'lumotlar PostgreSQL da (biriktirmalar ham — `storage_provider = DB`), qidiruv Elasticsearch da, kesh Redis/Memcached da; `zammad-scheduler` fon ishlarini (trigger, eskalatsiya) bajaradi, `zammad-backup` kunlik rasmiy zaxira oladi.

To'liq **Mermaid diagrammasi**, servislar jadvali va ma'lumot oqimi: [architecture.md](architecture.md).

## 6. Nima sozlandi

`scripts/render-autowizard.sh` (autowizard JSON, base64) va `scripts/setup-zammad.sh` (REST API) orqali:

- **Guruhlar:** `Technical Support`, `Sales Support`, `General Support` (+ standart `Users`).
- **Foydalanuvchilar:** administrator (autowizard), 3 demo agent (`agent.tech|sales|general@example.com`), 1 demo mijoz; parollar `.env` dan (`ZAMMAD_DEMO_PASSWORD`).
- **Ustuvorliklar:** `1 low`, `2 normal`, `3 high` + `4 urgent` (standartda yo'q, skript yaratgan); holatlar standart (`new`, `open`, `pending reminder`, `pending close`, `closed`).
- **SLA:** Normal / High / Urgent — birinchi javob 480/120/60 daqiqa, yechim 2880/480/240 daqiqa (**yechim vaqtlari demo qiymatlar**); ish vaqti kalendari Du–Ju 09:00–18:00 (`Asia/Tashkent`).
- **Triggerlar** (o'zbekcha matn): tiket yaratildi — mijozga; operatorga biriktirildi — operatorga; yopildi — mijozga. Standart "auto reply" trigger o'chirilgan (dublikat xat bo'lmasligi uchun).
- **Overview'lar:** `Helpdesk: New / Open / Pending / Work by agent / Work by group / SLA breached`.
- **Maxsus maydon:** `category` (Technical / Sales / Billing / General).
- **Parol siyosati:** kamida 10 belgi, maxsus belgi va h.k.
- **Zaxira/tiklash:** `backup.sh`, `restore.sh`, `health-check.sh`.

Tafsilotlar: [configuration.md](configuration.md), [installation.md](installation.md), [email-setup.md](email-setup.md).

## 7. Test natijalari

To'liq jadval, buyruqlar va dalillar: [testing.md](testing.md). Sinov jonli tizimda (2026-12-22), REST API (`curl`) va UI skrinshotlari orqali.

| № | Stsenariy | Natija |
|---|-----------|--------|
| 1 | Zammad ishga tushishi | O'TDI |
| 2 | Administrator kirishi | O'TDI |
| 3 | Operator yaratish | O'TDI |
| 4 | Mijoz tiket yaratadi | O'TDI |
| 5 | Operatorga biriktirish | O'TDI |
| 6 | Ustuvorlikni o'zgartirish | O'TDI |
| 7 | Operator javobi | **QISMAN** — javob maqolasi yaratildi, email yetkazilmadi (SMTP yo'q) |
| 8 | Holatni yangilash | O'TDI |
| 9 | Tiketni yopish | O'TDI |
| 10 | Dashboard statistikasi | O'TDI (overview sonlari qo'lda sanash bilan mos) |
| 11 | Zaxira (backup) | `testing.md` ga qarang |
| 12 | Tiklash (restore) | `testing.md` ga qarang |

### Skrinshotlar (dalillar)

| Mavzu | Fayl |
|-------|------|
| Kirish sahifasi | ![Login](../screenshots/01-login.png) |
| Administrator dashboard | ![Dashboard](../screenshots/02-dashboard-admin.png) |
| Overview: Helpdesk New | ![New](../screenshots/03-overview-helpdesk-new.png) |
| Overview: Helpdesk Open | ![Open](../screenshots/04-overview-helpdesk-open.png) |
| Overview: Work by group | ![Work by group](../screenshots/05-overview-work-by-group.png) |
| Yopilgan tiket (#36003) | ![Ticket 3](../screenshots/06-ticket-3-closed.png) |
| Guruhlar | ![Groups](../screenshots/07-admin-groups.png) |
| SLA'lar | ![SLAs](../screenshots/08-admin-slas.png) |
| Triggerlar | ![Triggers](../screenshots/09-admin-triggers.png) |
| Overview'lar | ![Overviews](../screenshots/10-admin-overviews.png) |
| Foydalanuvchilar | ![Users](../screenshots/11-admin-users.png) |

### Tahlil

Asosiy tiket sikli (yaratish, biriktirish, ustuvorlik, holat, yopish) to'liq ishladi; triggerlar railsserver logida `Execute trigger (...)` bilan ishga tushgani tasdiqlandi. Overview sonlari (jami 12 tiket: new 6, open 2, pending 1, closed 3) qo'lda sanash bilan mos keldi. 7-test **qisman**: Zammad javob maqolasini yaratdi, lekin SMTP kanali bo'lmagani uchun `delivery_status = fail` (qarang 9-bo'lim).

## 8. Topilgan muammolar va yechimlar

| Muammo | Sabab | Yechim |
|--------|-------|--------|
| `.env` dagi `AUTOWIZARD_JSON` da apostrof (`'`, masalan "bo'yicha") `docker compose` ni buzdi | Xom JSON bitta tirnoqli qiymatga joylangan | JSON base64 qilib yoziladi (`render-autowizard.sh --write-env`) |
| Autowizard ishlamadi | Rasmiy imij `AUTOWIZARD_JSON` ni **base64** deb kutadi va faqat birinchi o'rnatishda (bo'sh baza) yozadi | Base64 yozish + `AUTOWIZARD_RELATIVE_PATH=storage/auto_wizard.json`; ishlab turgan tizimda fayl `docker compose exec` orqali yoziladi (`configuration.md`) |
| Yopish triggeri `422 Invalid object selector conditions` | `ticket.state_id` uchun `has changed to` operatori 7.3.1 da ruxsat etilmaydi | Shart: `ticket.action = update` + `ticket.state_id is closed` + `ticket.close_at has changed` |
| `category` maydoni yaratilgach API `502` qaytardi | `object_manager_attributes_execute_migrations` dan keyin server qayta ishga tushadi | `docker compose restart zammad-railsserver zammad-scheduler zammad-websocket`, skriptni qayta ishga tushirish (idempotent) |
| Windows'da `jq.exe` `/c/...` yo'lini ochmadi | MSYS yo'l formati | `cygpath -m` ishlatiladi; `jq` PATH da bo'lishi kerak |
| Admin boshida faqat `Users` guruhini ko'rdi (`Not authorized`, overview sonlari mos emas) | Guruh huquqlari avtomatik berilmaydi | Test uchun admin 4 guruhga `full` huquq oldi |
| Zaxirada `storage.tar.gz` deyarli bo'sh (117 bayt) | Zammad `storage_provider = DB`: biriktirmalar bazada | Biriktirmalar `db.dump` ichida zaxiralanadi; hujjatlashtirildi |
| Skript tashqaridan berilgan demo parolni xulosada chiqarardi | Xato mantiq | Endi faqat skript o'zi yaratgan parol chiqariladi |

## 9. Cheklovlar (halol baho)

- **Email haqiqatda yetkazilmaydi.** SMTP/IMAP kanali sozlanmagan (haqiqiy pochta serveri ma'lumotlari berilmagan). Triggerlar ishga tushadi, lekin xat ketmaydi; agentning `email` turidagi javobi `fail` bo'ladi va Zammad tiketni qayta ochadi. Yechim: `docs/email-setup.md` (haqiqiy kanal ulash — jonli sinalmagan).
- **Reporting UI va XLSX eksporti tekshirilmagan** — faqat API va overview'lar orqali tekshirildi.
- **O'rtacha hal qilish vaqti** standart dashboard ko'rsatkichi emas; u `GET /tickets/search` natijasidan `jq` bilan hisoblandi (0.0247 soat, 3 ta yopilgan demo tiket bo'yicha — sun'iy tez, ma'noga ega emas).
- **Veb-forma tiketlari `Users` guruhiga tushadi**; forma standart holatda o'chirilgan (testda yoqildi). Guruhga yo'naltirish triggerlar bilan qilinishi kerak.
- **Administratorga 3 guruhga (va `Users`) to'liq huquq berilgan** — test qulayligi uchun; production'da cheklash kerak.
- **SLA yechim vaqtlari demo qiymatlar** (talab faqat birinchi javobni bergan); `1 low` uchun SLA yo'q.
- **`4 urgent` ustuvorligi skript orqali yaratilgan**, Zammad'da standart emas.
- **HTTPS / Let's Encrypt jonli sinalmagan** (domen va bo'sh 80/443 portlar yo'q); ikki faktorli autentifikatsiya yoqilmagan.
- Test ma'lumotlari kichik (12 tiket); yuklama/unumdorlik sinalmagan.

## 10. Xavfsizlik

Sirlar faqat `.env` da (git'da yo'q); portlar: faqat nginx `127.0.0.1:8080`; PG/Redis/ES hostga chiqmaydi; parol siyosati; zaxiralar SHA-256 bilan va `600/700` ruxsat bilan. Elasticsearch `xpack.security` o'chirilgan — internetga ochish mumkin emas. To'liq: [security.md](security.md).

## 11. Xulosa

Maqsadga erishildi: Zammad helpdesk tizimi Docker Compose'da jonli ishga tushirildi, rollar va guruhlar, ustuvorlik, SLA, triggerlar va overview'lar skript bilan takrorlanuvchan tarzda sozlandi, tiket hayotiy sikli (yaratish – biriktirish – ustuvorlik – holat – yopish) va statistika testlarda tasdiqlandi (12 testdan 1–6, 8–10 o'tdi, 7 qisman; zaxira/tiklash natijalari `testing.md` da). Asosiy cheklov — chiquvchi pochtaning yo'qligi (email yetkazilmaydi). Kelgusi ishlar: haqiqiy SMTP/IMAP kanalini ulash, Reporting/XLSX'ni tekshirish, veb-forma tiketlarini guruhlarga yo'naltirish triggeri, TLS'ni jonli domenda yoqish, 2FA, monitoring va zaxirani tashqi saqlashga nusxalash.

## 12. Foydalanilgan manbalar

- Zammad hujjatlari: <https://docs.zammad.org/>
- Zammad Docker Compose: <https://github.com/zammad/zammad-docker-compose>
- Docker Compose hujjatlari: <https://docs.docker.com/compose/>

## Ilovalar

- A. Skrinshotlar: [`../screenshots/`](../screenshots/)
- B. Zaxira/tiklash: [backup-restore.md](backup-restore.md)
- C. Test hujjati: [testing.md](testing.md)
