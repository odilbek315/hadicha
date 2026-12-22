# Email sozlamasi (kiruvchi va chiquvchi)

> **Muhim:** loyiha topshirig'ida **haqiqiy pochta serveri ma'lumotlari berilmagan**. Shuning uchun bu hujjatdagi hamma
> host, port, login va parol — **namuna (placeholder)**. Hech qanday email kanali avtomatik yaratilmagan va
> jonli Zammad ustida sinab ko'rilmagan. Haqiqiy ma'lumotlar olingach quyidagi qadamlarni bajaring.

Rasmiy hujjat: <https://admin-docs.zammad.org/en/latest/channels/email/settings.html> va
<https://admin-docs.zammad.org/en/latest/channels/email/accounts/account-setup.html>.

## 1. Ikki yo'nalish

| Yo'nalish | Nima qiladi | Protokol |
|---|---|---|
| Kiruvchi (inbound) | Pochta qutisini o'qib, har bir xatdan ticket yaratadi | IMAP (tavsiya) yoki POP3 |
| Chiquvchi (outbound) | Trigger/avto-javob/agent javoblarini yuboradi | SMTP (yoki sendmail) |

Docker'dagi Zammad'da standart `sendmail` ishlamaydi (konteynerda pochta serveri yo'q), shuning uchun
chiquvchi pochta uchun **SMTP** kerak. SMTP sozlanmaguncha `docs/configuration.md` dagi triggerlar xat yubora olmaydi
(Zammad ularni navbatga qo'yadi/xato yozadi, ticket'lar esa normal ishlayveradi).

## 2. Namuna ma'lumotlar (`.env` uchun placeholder'lar)

`config/zammad.env.example` ichida:

```
MAIL_ADDRESS=support@your-domain.example
MAIL_IMAP_HOST=imap.your-domain.example     MAIL_IMAP_PORT=993   (SSL/TLS)
MAIL_IMAP_USER=support@your-domain.example  MAIL_IMAP_PASSWORD=CHANGE_ME
MAIL_SMTP_HOST=smtp.your-domain.example     MAIL_SMTP_PORT=587   (STARTTLS)  yoki 465 (SSL)
MAIL_SMTP_USER=support@your-domain.example  MAIL_SMTP_PASSWORD=CHANGE_ME
```

Bu o'zgaruvchilarni **hech qaysi skript o'qimaydi** — Zammad kanallarni o'z bazasida saqlaydi, shuning uchun qiymatlar UI formasiga
ko'chiriladigan ro'yxat sifatida ishlatiladi. Haqiqiy parollarni faqat `.env` da (git'ga tushmaydi) saqlang.

Ko'p ishlatiladigan standart portlar: IMAP 993 (SSL) / 143 (STARTTLS), POP3 995 (SSL) / 110, SMTP 587 (STARTTLS) / 465 (SSL) / 25.
Gmail va Microsoft 365 uchun oddiy IMAP emas, alohida **Google** / **Microsoft 365** kanali (OAuth) tavsiya etiladi (yuqoridagi rasmiy sahifaga qarang).

## 3. UI orqali sozlash

### 3.1 Kiruvchi kanal (IMAP/POP3)
1. Admin sifatida kiring → **Admin (shesternya) → Channels → Email → Accounts → New Account**.
2. *Organization & Department Name*, *Email*, *Password* ni kiriting. Zammad ko'pincha provayder sozlamasini o'zi aniqlaydi.
3. Aniqlay olmasa, *Expert* oynasida: Type = IMAP yoki POP3, Host, Port, User, SSL/STARTTLS ni qo'lda kiriting.
4. **Destination group**: kelgan xatlar tushadigan guruh (masalan `General Support`). Boshqa guruhlarga yo'naltirish: *Channels → Email → Filters*.
5. Saqlashdan oldin hujjatdagi ogohlantirishni o'qing:
   - Standart holatda Zammad import paytida qutidagi **eski xatlarni o'chiradi** (Experts oynasida o'chirib qo'ying).
   - Zammad import qilingan **har bir xatga avto-javob yuboradi** (eskilariga ham) — avval avto-javobni o'chirib turing.
   - Sinov uchun alohida, bo'sh pochta qutisi ishlating.

### 3.2 Chiquvchi kanal (SMTP)
- Yangi account qo'shganda odatda chiquvchi qismi ham so'raladi (shu hisob orqali SMTP).
- Alohida o'zgartirish: **Channels → Email → Accounts**, hisob qatoridagi *Outbound* (SMTP/sendmail) tugmasi → *SMTP*: Host, Port, User, Password, SSL/STARTTLS.
- **Notification Sender** (tizim xabarnomalari va parol tiklash yuboruvchisi): **Channels → Email → Settings**; standart `Notification Master <noreply@#{config.fqdn}>`.
  Haqiqiy domen bo'lsa shu manzilni o'zingizning SMTP hisobingizga mos qilib o'zgartiring (aks holat: xatlar spam bo'lishi yoki rad etilishi mumkin).
- Guruh uchun yuboruvchi manzil: **Admin → Manage → Groups → guruh → Email** (shu guruh javoblari qaysi manzildan ketishi).

### 3.3 Ixtiyoriy: autowizard orqali (faqat toza tizimda)
Rasmiy namuna fayl (<https://github.com/zammad/zammad/blob/stable/contrib/auto_wizard_example.json>) `Channels` va `EmailAddresses`
bloklarini ko'rsatadi. Haqiqiy ma'lumotlar bo'lganda `config/autowizard.json` ga quyidagiga o'xshash blok qo'shish mumkin
(**hozir qo'shilmagan**, chunki haqiqiy server yo'q; `active: false` qoldirilgan):

```json
"EmailAddresses": [{ "id": 1, "channel_id": 10, "name": "Helpdesk", "email": "support@your-domain.example" }],
"Channels": [{
  "id": 10, "area": "Email::Account", "group_id": 1, "active": false,
  "options": {
    "inbound":  { "adapter": "imap", "options": { "host": "imap.your-domain.example", "user": "support@your-domain.example", "password": "CHANGE_ME", "ssl": "ssl" } },
    "outbound": { "adapter": "smtp", "options": { "host": "smtp.your-domain.example", "port": 587, "user": "support@your-domain.example", "password": "CHANGE_ME", "start_tls": true } }
  }
}]
```
Outbound `smtp` opsiyalarining aniq nomlari (`start_tls`, `port` ...) rasmiy namunada faqat `sendmail` uchun ko'rsatilgan — **jonli tekshiruv kerak**; ishonchli yo'l — UI.

## 4. Keyinroq haqiqiy hisoblar bilan sinash

1. Ikkita pochta qutisi tayyorlang: `support@...` (Zammad uchun) va oddiy shaxsiy quti (mijoz sifatida).
2. Yuqoridagi 3.1 va 3.2 ni to'ldiring, *Verify/Save* qiling (Zammad ulanishni darrov tekshiradi).
3. **Kiruvchi sinov:** shaxsiy qutidan `support@...` ga xat yuboring → 1–2 daqiqada (Zammad pochtani davriy tekshiradi) *Technical/General* guruhida yangi ticket paydo bo'lishi kerak; `Helpdesk: New` overview'ida ham ko'rinadi.
4. **Chiquvchi sinov:** ticket yaratilganda mijozga "Murojaatingiz qabul qilindi" xati kelishini tekshiring (`[Helpdesk] Ticket created` trigger).
5. Agentni ticket'ga tayinlang → agentga xat kelishi; ticket'ni yoping → mijozga "yopildi" xati.
6. Mijoz xatga javob bersa, xat o'sha ticket'ga qo'shilishi kerak (follow-up aniqlash: subject'dagi ticket raqami; *Channels → Email → Settings → Additional follow-up detection*).
7. Natijalarni skrinshot/log bilan hujjatlashtiring.

## 5. Nosozliklarni bartaraf etish

| Alomat | Ehtimoliy sabab | Tekshirish |
|---|---|---|
| Hisobni qo'shganda "connection failed" | host/port/SSL noto'g'ri; konteynerdan tashqi portga chiqish bloklangan | `docker compose exec zammad-railsserver bash -c "timeout 5 bash -c '</dev/tcp/HOST/993' && echo OK"` |
| Autentifikatsiya xatosi | Gmail/M365 uchun oddiy parol rad etiladi; 2FA bor | App password yoki Google/Microsoft 365 kanali (OAuth) |
| Xatlar ticket bo'lmayapti | kanal *Active* emas; xat hajmi limitdan katta (standart 10 MB); xat boshqa filtrga tushgan | *Channels → Email → Accounts* (xato matni qatorda ko'rinadi), *Filters*, *Settings* |
| Trigger xati ketmayapti | SMTP sozlanmagan; mijozda email yo'q | *Monitoring* sahifasi, ticket ichidagi xato; log: `docker compose logs -f zammad-scheduler zammad-railsserver` |
| Xatlar spam'ga tushyapti | yuboruvchi domen SPF/DKIM/DMARC sozlanmagan; *Notification Sender* boshqa domen | DNS yozuvlari, yuboruvchi manzilni SMTP hisobiga moslang |
| Bir xatga ikki marta javob | stok `auto reply (on new tickets)` va bizning trigger ikkalasi faol | *Manage → Trigger*; skript standartini o'chiradi (`ZAMMAD_DISABLE_STOCK_AUTOREPLY`) |
| Import paytida qutidagi xatlar o'chdi / eski xatlarga avto-javob ketdi | standart import xatti-harakati | Hisobni qo'shishdan oldin *Experts* da o'chirish belgisini olib tashlang, avto-javob triggerini vaqtincha o'chiring |
| Eski xatlar kech keladi | Zammad pochtani davriy (taxminan 1 daqiqa) tekshiradi | scheduler konteyneri ishlayaptimi: `docker compose ps` |

Qo'shimcha: kanal sozlamalari Zammad bazasida saqlanadi, shuning uchun `docker compose down -v` (volume o'chirish) ularni ham o'chiradi — qayta sozlash kerak bo'ladi.

## Jonli sinov natijasi (qo'shimcha)

SMTP/IMAP kanali sozlanmagani uchun operator javobi `delivery_status=fail` ("No channel defined for email_address") bilan saqlandi; trigger'lar ishga tushdi, lekin xat yuborilmadi. Batafsil: `docs/testing.md`, 7-test (PARTIAL). Haqiqiy SMTP/IMAP ma'lumotlari bilan sinash alohida bajariladi.
