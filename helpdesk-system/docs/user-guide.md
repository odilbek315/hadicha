# Foydalanuvchi qo'llanmasi

Manzil: <http://localhost:8080> (yoki `.env` dagi `NGINX_EXPOSE_PORT`). Menyu nomlari Zammad versiyasiga qarab biroz farq qilishi mumkin. Bu hujjatda hisob ma'lumotlari berilmagan — ularni administrator beradi.

## 1. Administrator

**Vazifasi:** tizimni sozlash, foydalanuvchi va guruhlarni boshqarish, zaxira.

1. **Kirish.** Sozlash ustasida yaratilgan administrator hisobi bilan kiring.
2. **Guruh yaratish.** Admin paneli (shesternya belgisi) -> *Manage* -> *Groups* -> *New Group* (masalan, "Qo'llab-quvvatlash").
3. **Operator yaratish.** *Manage* -> *Users* -> *New User*: ism, e-pochta, rollar: **Agent**, guruh ruxsatlari (*Group permissions*) — kerakli guruhga `full` yoki `change`. Parolni yoki "taklif yuborish" usulini tanlang.
4. **Mijoz hisobi** (ixtiyoriy): rol **Customer**. Mijozlar o'zlari ro'yxatdan o'tishi ham mumkin (*Settings* -> *System* -> *Security* -> "Sign up" yoqilgan bo'lsa).
5. **Ustuvorlik / holatlar:** *Manage* -> *Ticket* -> *Priorities* / *States* — standart qiymatlar yetarli: priorities `1 low`, `2 normal`, `3 high`; states `new`, `open`, `pending reminder`, `pending close`, `closed`.
6. **Statistika:** *Dashboard* (bosh sahifa) — tiketlar soni, statuslar bo'yicha taqsimot, operatorlar faoliyati.
7. **Zaxira:** `bash scripts/backup.sh` (`docs/backup-restore.md`).

## 2. Operator (Agent)

**Vazifasi:** mijoz murojaatlarini qabul qilish va hal qilish.

1. **Kirish** va chap paneldan *Overview* -> "Unassigned & open" yoki guruh bo'yicha yangi tiketlarni ko'ring.
2. **Tiketni o'ziga biriktirish:** tiketni oching -> *Owner* maydonida o'zingizni tanlang -> *Update*.
3. **Ustuvorlikni o'zgartirish:** *Priority* maydonidan tanlang (masalan `3 high`) -> *Update*.
4. **Mijozga javob:** pastdagi javob maydoniga yozing, *Reply* (mijozga ochiq) yoki *Note* (ichki, mijoz ko'rmaydi); kerak bo'lsa fayl biriktiring; *Update*.
5. **Holatni yangilash:** *State* -> `open` (jarayonda), `pending reminder` (mijoz javobini kutish), kerak bo'lsa eslatma sanasi bilan.
6. **Tiketni yopish:** *State* -> `closed` -> *Update*. Yopilgan tiket qidiruvda saqlanadi.
7. **Qidiruv:** yuqoridagi qidiruv satri (Elasticsearch asosida).

## 3. Mijoz (Customer)

**Vazifasi:** muammoni xabar qilish va javobni kuzatish.

1. **Kirish** (yoki ro'yxatdan o'tish) — mijoz hisobi bilan.
2. **Yangi tiket:** *New Ticket* (yoki "+") -> mavzu (*Title*), tavsif (*Text*), kerak bo'lsa fayl -> *Create*.
3. **Javobni kuzatish:** *My Tickets* ro'yxatida tiket holati ko'rinadi (`new`, `open`, `closed`); operator javobi e-pochtaga ham yuboriladi (agar e-pochta sozlangan bo'lsa).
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
