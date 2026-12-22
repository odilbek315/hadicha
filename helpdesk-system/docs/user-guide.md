# Foydalanuvchi qo'llanmasi

Manzil: <http://127.0.0.1:8080> (yoki `.env` dagi `NGINX_BIND`/`NGINX_EXPOSE_PORT`). Menyu nomlari Zammad versiyasiga qarab biroz farq qilishi mumkin. Bu hujjatda hisob ma'lumotlari berilmagan: administrator va demo hisoblar `.env` da (`ZAMMAD_ADMIN_EMAIL`, `ZAMMAD_ADMIN_PASSWORD`, `ZAMMAD_DEMO_PASSWORD`); demo agentlar `agent.tech|sales|general@example.com`, mijoz `customer.demo@example.com` (`setup-zammad.sh` yaratadi).

> **Cheklov:** chiquvchi pochta (SMTP) sozlanmagan, shuning uchun mijozga email haqiqatda ketmaydi (trigger ishlaydi, yetkazilmaydi). Javoblar tiket ichida ko'rinadi. Qarang: `docs/email-setup.md`, `docs/testing.md` (7-test).

## 1. Administrator

**Vazifasi:** tizimni sozlash, foydalanuvchi va guruhlarni boshqarish, zaxira.

1. **Kirish.** Sozlash ustasida yaratilgan administrator hisobi bilan kiring.
2. **Guruh yaratish.** Admin paneli (shesternya belgisi) -> *Manage* -> *Groups* -> *New Group*. Loyihada tayyor: `Technical Support`, `Sales Support`, `General Support` (+ standart `Users`).
3. **Operator yaratish.** *Manage* -> *Users* -> *New User*: ism, e-pochta, rollar: **Agent**, guruh ruxsatlari (*Group permissions*) — kerakli guruhga `full` yoki `change`. Parolni yoki "taklif yuborish" usulini tanlang.
4. **Mijoz hisobi** (ixtiyoriy): rol **Customer**. Mijozlar o'zlari ro'yxatdan o'tishi ham mumkin (*Settings* -> *System* -> *Security* -> "Sign up" yoqilgan bo'lsa).
5. **Ustuvorlik / holatlar:** *Manage* -> *Ticket* -> *Priorities* / *States*. Priorities: `1 low`, `2 normal`, `3 high` (standart) va `4 urgent` (`setup-zammad.sh` qo'shgan); states: `new`, `open`, `pending reminder`, `pending close`, `closed`.
   - **SLA:** *Manage* -> *SLAs* — normal / high / urgent uchun birinchi javob va yechim vaqtlari (yechim vaqtlari demo qiymatlar). Triggerlar: *Manage* -> *Trigger* (`[Helpdesk] ...`).
6. **Statistika:** chap paneldagi `Helpdesk:` overview'lar (New, Open, Pending, Work by agent, Work by group, SLA breached) va *Dashboard*. Eslatma: "o'rtacha hal qilish vaqti" standart dashboard ko'rsatkichi emas (testda API orqali hisoblandi); *Reporting* bo'limi (grafik/XLSX) UI orqali tekshirilmagan. Administratorga barcha guruhlar tiketlarini ko'rish uchun guruh huquqlari (`full`) berilgan bo'lishi kerak.
7. **Zaxira:** `bash scripts/backup.sh` (`docs/backup-restore.md`).

## 2. Operator (Agent)

**Vazifasi:** mijoz murojaatlarini qabul qilish va hal qilish.

1. **Kirish** va chap paneldan *Overview* -> "Unassigned & open" yoki guruh bo'yicha yangi tiketlarni ko'ring.
2. **Tiketni o'ziga biriktirish:** tiketni oching -> *Owner* maydonida o'zingizni tanlang -> *Update*.
3. **Ustuvorlikni o'zgartirish:** *Priority* maydonidan tanlang (masalan `3 high`; SLA shunga mos qayta hisoblanadi) -> *Update*.
4. **Mijozga javob:** pastdagi javob maydoniga yozing, *Reply* (mijozga ochiq) yoki *Note* (ichki, mijoz ko'rmaydi); kerak bo'lsa fayl biriktiring; *Update*. Email turidagi javob uchun guruhda chiquvchi email manzil bo'lishi kerak; SMTP bo'lmasa yetkazish `fail` bo'ladi va Zammad tiketni qayta `open` qiladi — shuning uchun demo'da ichki izoh (*Note*) ishonchli ishlaydi (7-test, (c)).
5. **Holatni yangilash:** *State* -> `open` (jarayonda), `pending reminder` (mijoz javobini kutish), kerak bo'lsa eslatma sanasi bilan.
6. **Tiketni yopish:** *State* -> `closed` -> *Update*. Yopilgan tiket qidiruvda saqlanadi.
7. **Qidiruv:** yuqoridagi qidiruv satri (Elasticsearch asosida).

## 3. Mijoz (Customer)

**Vazifasi:** muammoni xabar qilish va javobni kuzatish.

1. **Kirish** (yoki ro'yxatdan o'tish) — mijoz hisobi bilan.
2. **Yangi tiket:** *New Ticket* (yoki "+") -> mavzu (*Title*), guruh, tavsif (*Text*), kerak bo'lsa fayl -> *Create*. Ommaviy veb-forma yoqilgan bo'lsa, undan yaratilgan tiketlar `Users` guruhiga tushadi (keyin operator qayta yo'naltiradi).
3. **Javobni kuzatish:** *My Tickets* ro'yxatida tiket holati ko'rinadi (`new`, `open`, `closed`); operator javobi e-pochtaga faqat SMTP kanali sozlangan bo'lsa yuboriladi (loyihada sozlanmagan).
4. **Qo'shimcha ma'lumot yuborish:** tiketni ochib javob yozing.
5. Tiket yopilgach, yangi muammo uchun yangi tiket yarating.

## 4. Odatiy ish jarayoni

```mermaid
sequenceDiagram
    participant M as Mijoz
    participant S as Zammad
    participant O as Operator
    M->>S: Yangi tiket (new)
    S-->>O: Guruhda ko'rinadi
    O->>S: O'ziga biriktiradi, ustuvorlikni belgilaydi
    O->>S: Javob yozadi (open)
    S-->>M: Javob xabari
    O->>S: Holat: closed
```
