# Zammad konfiguratsiyasi (Helpdesk loyihasi)

> **Holat (2026-12-22):** hujjat va skriptlar **jonli Zammad 7.3.1** ustida sinab ko'rildi (wizard, `setup-zammad.sh`: `Failed 0`, qayta ishga tushirish idempotent). Jonli tekshiruv natijalari: `docs/testing.md`. Quyida topilgan tuzatmalar belgilangan: **[tuzatma]**.

## 1. Fayllar

| Fayl | Vazifasi |
|---|---|
| `config/autowizard.json` | Zammad avto-sozlash (autowizard) shabloni: admin, tashkilot, guruhlar, tizim URL, parol siyosati. Parollar yo'q, faqat `__PLACEHOLDER__`lar. |
| `scripts/render-autowizard.sh` | Shablonni `.env` qiymatlari bilan to'ldiradi (parol `.env` dan olinadi). |
| `scripts/setup-zammad.sh` | REST API orqali qolgan hamma narsani yaratadi (idempotent: qayta ishga tushirsa dublikat yaratmaydi). |
| `config/zammad.env.example` | Barcha o'zgaruvchilar namunasi (`.env` ga ko'chiriladi). |

## 2. Ishga tushirish tartibi

```bash
cd helpdesk-system
cp .env.dist .env                       # agar hali yo'q bo'lsa
# config/zammad.env.example dagi kerakli qatorlarni .env ga qo'shing va parollarni o'zgartiring:
#   ZAMMAD_ADMIN_EMAIL, ZAMMAD_ADMIN_PASSWORD, ZAMMAD_DEMO_PASSWORD ...

# 1) Autowizard JSON ni tayyorlash (stekni BIRINCHI marta ishga tushirishdan oldin)
./scripts/render-autowizard.sh --write-env      # .env ga AUTOWIZARD_JSON='...' yozadi
docker compose up -d                            # (bu qadamni INFRA bajaradi)

# 2) Brauzerda bir marta oching (faqat tizim hali sozlanmagan bo'lsa ishlaydi):
#    http://localhost:8080/#getting_started/auto_wizard[/<ZAMMAD_AUTOWIZARD_TOKEN>]

# 3) Stek ishlab turganda qolgan sozlamalar:
./scripts/setup-zammad.sh --dry-run             # faqat ulanish va autentifikatsiyani tekshiradi
./scripts/setup-zammad.sh                       # hammasini yaratadi, oxirida xulosa chiqaradi
```

Talablar: `bash`, `curl`, `jq`. `.env` git'da **ignor qilingan** (`.gitignore`), shuning uchun parol repozitoriyga tushmaydi.

**Autowizard haqida [tuzatma]:** Zammad autowizard muhit o'zgaruvchilarini o'zi almashtirmaydi, shuning uchun `render-autowizard.sh` ishlatiladi.
Rasmiy imijda (`bin/docker-entrypoint`, `zammad-init`) `AUTOWIZARD_JSON` **base64** bo'lishi shart (`base64 -d`), xom JSON emas;
`render-autowizard.sh --write-env` buni to'g'ri yozadi (`.env` ga base64 qator + `AUTOWIZARD_RELATIVE_PATH=storage/auto_wizard.json`;
`storage/` - `zammad-init` va `railsserver` o'rtasida ulashiladigan yagona papka). Muhim cheklovlar:
- `zammad-init` faylni faqat **birinchi o'rnatishda** (bo'sh baza) yozadi. Stek allaqachon ishga tushgan, lekin wizard bajarilmagan bo'lsa:
  `./scripts/render-autowizard.sh | docker compose exec -T zammad-railsserver sh -c 'cat > storage/auto_wizard.json'`, so'ng
  `curl http://127.0.0.1:8080/api/v1/getting_started/auto_wizard` (yoki brauzerda `/#getting_started/auto_wizard`) -> `{"auto_wizard":true,"auto_wizard_success":true}`. Shundan keyin tizim sozlangan (`setup_done`) va admin kira oladi.
- Git Bash (Windows) da `jq.exe` `/c/...` yo'llarini ochmaydi - skript `cygpath -m` ishlatadi; `jq` PATH da bo'lishi kerak.
- Autowizard JSON shabloni (`config/autowizard.json`) jonli sinovdan o'tdi: admin, tashkilot, 3 guruh va parol siyosati sozlamalari qo'llandi.
Format namunasi: <https://github.com/zammad/zammad/blob/stable/contrib/auto_wizard_example.json>.

Autentifikatsiya: `setup-zammad.sh` yoki `ZAMMAD_API_TOKEN` (Profil → Token Access), yoki
`ZAMMAD_ADMIN_EMAIL` + `ZAMMAD_ADMIN_PASSWORD` (HTTP Basic; admin sozlamalarida *API Password Access* yoqilgan bo'lishi kerak) bilan ishlaydi.

## 3. Nima sozlanadi

### 3.1 Guruhlar
`Technical Support`, `Sales Support`, `General Support` (`POST /api/v1/groups`,
<https://docs.zammad.org/en/latest/api/group.html>). Admin: **Sozlamalar (Admin) → Manage → Groups**.

### 3.2 Rollar
Yangi rol yaratilmaydi, Zammad'ning o'rnatilgan rollari ishlatiladi
(<https://docs.zammad.org/en/latest/api/role.html>):

| Talab | Zammad'dagi nomi |
|---|---|
| Administrator | **Admin** |
| Agent | **Agent** |
| Customer | **Customer** |

### 3.3 Demo foydalanuvchilar
Parol `ZAMMAD_DEMO_PASSWORD` dan olinadi (o'rnatilmasa tasodifiy parol yaratiladi va **faqat bir marta** chiqariladi).

| Foydalanuvchi | Rol | Guruh huquqi |
|---|---|---|
| `agent.tech@<domen>` | Agent | Technical Support: `full` |
| `agent.sales@<domen>` | Agent | Sales Support: `full` |
| `agent.general@<domen>` | Agent | General Support: `full` |
| `customer.demo@<domen>` | Customer | tashkilot: Demo Organization |

Guruh huquqlari `group_ids: {"<guruh id>": ["full"]}` ko'rinishida beriladi, faqat Agent rolidagilarga
ta'sir qiladi (<https://docs.zammad.org/en/latest/api/user.html>). `<domen>` = `ZAMMAD_DEMO_DOMAIN` (standart `example.com`).
Mavjud foydalanuvchining paroli qayta yozilmaydi.

### 3.4 Ustuvorliklar (priority)
Zammad'da standart ustuvorliklar: `1 low`, `2 normal` (standart), `3 high`.
**Standart "urgent" darajasi yo'q**, shuning uchun skript `4 urgent` ni API orqali qo'shadi
(`POST /api/v1/ticket_priorities`, <https://docs.zammad.org/en/latest/api/ticket/priority.html>; hujjatdagi `4 disaster` namunasiga o'xshash).
Standart uchtasining nomi o'zgartirilmaydi.

| Talab | Zammad |
|---|---|
| Low | `1 low` |
| Normal | `2 normal` |
| High | `3 high` |
| Urgent | `4 urgent` (skript yaratadi) |

### 3.5 Holatlar (state)
Hujjat holatlarni API orqali yaratish/o'zgartirishni **tavsiya etmaydi**
(<https://docs.zammad.org/en/latest/api/ticket/states.html>), shuning uchun standart holatlar ishlatiladi va faqat id'lari o'qiladi:

| Talab | Zammad holati |
|---|---|
| New | `new` |
| Open | `open` |
| Pending | `pending reminder` (va `pending close`) |
| Closed | `closed` |

### 3.6 Kategoriya (`category`)
Ticket'ga maxsus tanlov maydoni: Technical / Sales / Billing / General
(`POST /api/v1/object_manager_attributes` va `POST /api/v1/object_manager_attributes_execute_migrations`,
<https://docs.zammad.org/en/latest/api/object.html>).
**Muhim [tuzatma]:** migratsiyadan keyin Zammad'ni qayta ishga tushirish shart (`docker compose restart zammad-railsserver zammad-scheduler zammad-websocket`); migratsiya paytida va undan keyin bir necha soniya API `502` qaytaradi, shuning uchun skriptni qayta ishga tushirish kerak (u idempotent);
skript Docker'ga tegmaydi, faqat eslatma chiqaradi. O'chirish uchun: `ZAMMAD_SETUP_CATEGORY=no`.
Variantlarni o'zgartirish: **Admin → System → Objects → Ticket → category**.

### 3.7 SLA va ish vaqti
Ish vaqti kalendari **Helpdesk Business Hours** (Du–Ju 09:00–18:00, vaqt zonasi `ZAMMAD_TIMEZONE`, standart `Asia/Tashkent`)
(`/api/v1/calendars`, <https://docs.zammad.org/en/latest/api/calendar.html>). SLA'lar ustuvorlikka bog'langan
(`/api/v1/slas`, <https://docs.zammad.org/en/latest/api/sla.html>), vaqtlar **daqiqada**:

| SLA | Shart | Birinchi javob | Yechim |
|---|---|---|---|
| SLA Normal | priority = `2 normal` | 8 soat (480) | 48 soat (2880) |
| SLA High | priority = `3 high` | 2 soat (120) | 8 soat (480) |
| SLA Urgent | priority = `4 urgent` | 1 soat (60) | 4 soat (240) |

Yechim vaqtlari (solution) so'rovda bo'lmagan, o'zimiz qo'shgan demo qiymatlar. `1 low` uchun SLA yo'q.
**Admin SLA vaqtlarini qanday o'zgartiradi:** *Admin → Manage → SLAs* → kerakli SLA'ni tanlang → *First response time / Solution time* ni o'zgartiring → *Submit*.
Ish vaqti: *Admin → System → Calendars*. Yoki `.env` da `SLA_*_MIN` qiymatlarini o'zgartirib skriptni qayta ishga tushiring (skript mavjud SLA'ni yangilaydi).
SLA o'tkazib yuborilganda ticket "escalated" bo'ladi (ticket'da `escalation_at`).

### 3.8 Triggerlar (email xabarnomalar)
(`/api/v1/triggers`, <https://docs.zammad.org/en/latest/api/trigger.html>)

| Trigger | Qachon | Kimga |
|---|---|---|
| `[Helpdesk] Ticket created - notify customer` | ticket yaratilganda | mijoz (`ticket_customer`) |
| `[Helpdesk] Ticket assigned - notify agent` | `owner` o'zgarganda (tayinlanganda) | yangi agent (`ticket_owner`) |
| `[Helpdesk] Ticket closed - notify customer` | holat `closed` ga o'tganda | mijoz |

Matnlar o'zbek tilida. O'zgartirish: *Admin → Manage → Trigger*. Cheklovlar:
- Zammad'da "ticket yaratilganda mijozga avto-javob" beruvchi standart trigger bor (`auto reply (on new tickets)`).
  Dublikat xat ketmasligi uchun skript uni o'chiradi (`ZAMMAD_DISABLE_STOCK_AUTOREPLY=no` bilan o'chirish bekor qilinadi).
- Ticket yaratilish paytida darrov agentga tayinlansa, "assigned" trigger ishlamaydi (u faqat *yangilanish*da ishlaydi).
- Agentlarga "yangi ticket / biriktirilgan ticket" xabarlari Zammad'ning ichki bildirishnomalari (Profil → Notifications) orqali ham boradi.
- Xatlar faqat **chiquvchi pochta (SMTP)** sozlangandan keyin yetib boradi, qarang: `docs/email-setup.md`.
- **[tuzatma]** `ticket.state_id` uchun `has changed to` operatori Zammad 7.3.1 da `422 Invalid object selector conditions` beradi. Yopish triggeri shartlari: `ticket.action = update`, `ticket.state_id is [closed]`, `ticket.close_at has changed` (jonli sinovda ishladi). `ticket.owner_id has changed` ham ishlaydi.
- **[tuzatma] Email yetkazish:** triggerlar ishga tushadi (railsserver logida `Execute trigger (...)`), lekin xat ketmaydi, chunki (1) guruhda email manzil bo'lishi kerak (`Unable to send trigger based notification ... no email address is set for group`), (2) email manzil kanalga (`Email::Account`) bog'langan bo'lishi kerak (`no channel is set for email address`), (3) tizim bildirishnoma kanali `host.example.com` placeholder SMTP'ga qaraydi. Agent javobi (`type: email`) ham `delivery_status: fail` bo'ladi va Zammad tiketni qayta `open` qiladi. Yechim: docs/email-setup.md (haqiqiy SMTP/IMAP kanal).
- Xuddi shu sababli yangi admin faqat `Users` guruhiga huquqli bo'ladi: boshqa guruhlardagi tiketlarni ko'rish/yaratish uchun `PUT /users/<id>` bilan `group_ids` bering (overview sonlari shunda mos keladi).

### 3.9 Overview'lar (dashboard ro'yxatlari)
Prefiks: `Helpdesk:` (faqat Agent roli ko'radi). Rasmiy API hujjatida overview sahifasi **yo'q**;
skript Zammad UI o'zi ishlatadigan `/api/v1/overviews` resursidan foydalanadi (maydonlar Zammad'ning `db/seeds/overviews.rb` faylidan) — **jonli tekshirildi** (6 ta overview Zammad'da yaratildi va hisoblar `docs/testing.md` bilan mos keldi).

| Overview | Shart |
|---|---|
| Helpdesk: New | holat = new |
| Helpdesk: Open | holat = open |
| Helpdesk: Pending | holat = pending reminder / pending close |
| Helpdesk: SLA breached | `escalation_at` <= hozir (SLA muddati o'tgan) |
| Helpdesk: Work by agent | new+open, **agent (owner) bo'yicha guruhlangan** |
| Helpdesk: Work by group | new+open, **guruh bo'yicha guruhlangan** |

Tahrirlash: *Admin → Manage → Overviews*. Overview faqat agent ko'ra oladigan guruhlardagi ticket'larni ko'rsatadi; bittasida eng ko'pi 2100 ta ticket chiqadi.

### 3.10 Parol siyosati
Sozlama nomlari Zammad manba kodidan (`db/seeds/settings.rb`), ma'nolari
<https://admin-docs.zammad.org/en/latest/settings/security/password.html> dan. Settings REST resursi (`/api/v1/settings`)
rasmiy API hujjatida yo'q — **jonli tekshiruv kerak**. Xuddi shu qiymatlar `autowizard.json` ichida ham bor (Setting.set orqali, ishonchliroq yo'l).

| Sozlama | Standart (Zammad) | Bu loyiha |
|---|---|---|
| `password_min_size` (4–20) | 10 | `ZAMMAD_PW_MIN_SIZE` = 10 |
| `password_min_2_lower_2_upper_characters` | ha | true |
| `password_need_digit` | ha | true |
| `password_need_special_character` | yo'q | **true** |
| `password_max_login_failed` (4–20) | 5 | 5 |

Eslatma: Zammad hujjatiga ko'ra siyosat **admin** tomonidan o'rnatilgan parollarga qo'llanmaydi.
O'zgartirish: *Admin → Settings → Security → Password*.

### 3.11 Hisobot profillari
Har bir guruh uchun `Helpdesk: <guruh>` profili (`/api/v1/report_profiles`,
<https://docs.zammad.org/en/latest/api/report-profile.html>); *Reporting* oynasida profil almashtirib guruh bo'yicha son va XLSX yuklab olish mumkin.

## 4. Talab qilingan ko'rsatkichlar qayerda va nima qoplanadi

Halol baho: Zammad "bitta tayyor statistik panel"ga ega emas; ko'rsatkichlar bir nechta joyda.

| Ko'rsatkich | Qayerda | Holat |
|---|---|---|
| Jami ticket'lar | *Reporting* (profil `-all-`, davr bo'yicha "created"), qidiruv natijasi soni | Standart (qisman: davr tanlash kerak) |
| Yangi (new) | Overview `Helpdesk: New` + Dashboard | Standart |
| Ochiq (open) | Overview `Helpdesk: Open`, standart `Open Tickets` | Standart |
| Yopilgan (closed) | *Reporting* (davr bo'yicha "closed" soni) | Standart |
| SLA buzilgan | Overview `Helpdesk: SLA breached`, standart `Escalated Tickets` | Standart, lekin faqat **hozirgi** (ochiq) buzilishlar; tarixiy foiz yo'q |
| Agent bo'yicha | Overview `Helpdesk: Work by agent` (guruhlangan ro'yxat); Dashboard shaxsiy statistikasi | Qisman (har agentning jami yuklamasi uchun yagona jadval yo'q) |
| Guruh bo'yicha | Overview `Helpdesk: Work by group`; *Reporting* profillari | Standart |
| **O'rtacha hal qilish vaqti** | — | **Standart emas** (jonli tekshiring: Reporting UI'da ko'rinmasligi mumkin) |

Hujjatlarga ko'ra Dashboard'da shaxsiy statistika (kutish vaqti, escalated soni va h.k.) bor, *Reporting* esa
soni/grafik va XLSX yuklashni beradi (<https://user-docs.zammad.org/en/latest/extras/reporting.html>).
*Reporting* da yuklab olish 6000 qator bilan cheklangan.

**Minimal yechim (o'rtacha hal qilish vaqti):** yopilgan ticket'larning `created_at` va `close_at` maydonlaridan hisoblash
(`GET /api/v1/tickets/search`, <https://docs.zammad.org/en/latest/api/ticket/index.html>; limit `per_page`/`limit` bilan, 500 gacha):

```bash
curl -s -u "$ZAMMAD_ADMIN_EMAIL:$ZAMMAD_ADMIN_PASSWORD" \
  "$ZAMMAD_URL/api/v1/tickets/search?query=state.name:closed&limit=500" |
jq '[.[] | select(.close_at)
     | ((.close_at|sub("[.][0-9]+Z$";"Z")|fromdate) - (.created_at|sub("[.][0-9]+Z$";"Z")|fromdate))]
    | if length>0 then (add/length/3600) else null end'     # o'rtacha soat
```

(**Jonli tekshirilgan:** `GET /tickets/search?query=state.name:closed&limit=500` massiv qaytaradi; ifoda ishlaydi, natija soatlarda. Eslatma: Zammad yopilgan tiket qayta yopilganda `close_at` ni birinchi yopilish vaqtida qoldiradi.)
Boshqa yo'l: *Reporting* dan XLSX yuklab, jadvalda `close_at - created_at` ni hisoblash, yoki Zammad'ning tashqi hisobot vositalari
(<https://docs.zammad.org/en/latest/appendix/reporting-tools-thirdparty.html>, masalan Grafana).

## 5. Jonli tekshiruv natijalari va qolgan bo'shliqlar

Jonli tasdiqlandi: `/api/v1/overviews` (6 ta `Helpdesk:` overview, `/ticket_overviews` da sonlari to'g'ri), `/api/v1/settings` (`PUT /settings/<id>`, parol siyosati ishlaydi: `weak` parol rad etiladi), `group_ids` bilan foydalanuvchi yaratish, `category` atributi (migratsiya + restart), SLA, report profillari, autowizard.
Ochiq qolganlari:
1. Haqiqiy email yetkazish (SMTP/IMAP kanal) - tekshirilmagan, docs/email-setup.md.
2. Reporting UI va XLSX yuklab olish - UI orqali tekshirilmadi.
3. Veb-forma (`form_submit`) standart holatda o'chirilgan (`form_ticket_create=false`), tiketlar `Users` guruhiga tushadi.
4. Zammad versiyasi o'zgarsa maydonlar farq qilishi mumkin (sinalgan: 7.3.1).
