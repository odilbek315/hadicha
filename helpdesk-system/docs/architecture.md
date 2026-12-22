# Tizim arxitekturasi

Loyiha — Docker Compose asosida ishga tushiriladigan **Zammad** helpdesk (qo'llab-quvvatlash) tizimi. Compose loyiha nomi: `helpdesk`. Konfiguratsiya `docker-compose.yml` (rasmiy `zammad-docker-compose`) da.

## 1. Komponentlar diagrammasi

```mermaid
flowchart LR
    U[Brauzer: administrator / operator / mijoz] -->|HTTP :8080| NGINX[zammad-nginx]
    NGINX -->|HTTP| RAILS[zammad-railsserver<br/>Rails API + veb-ilova]
    NGINX -->|WebSocket| WS[zammad-websocket]
    SCHED[zammad-scheduler<br/>fon vazifalari] --> PG
    RAILS --> PG[(zammad-postgresql<br/>PostgreSQL)]
    RAILS --> REDIS[(zammad-redis<br/>Redis)]
    RAILS --> MEM[(zammad-memcached<br/>Memcached)]
    RAILS --> ES[(zammad-elasticsearch<br/>qidiruv indeksi)]
    WS --> PG
    WS --> REDIS
    SCHED --> REDIS
    SCHED --> MEM
    SCHED --> ES
    INIT[zammad-init<br/>DB migratsiya, bir martalik] --> PG
    BK[zammad-backup<br/>kunlik zaxira 03:00] --> PG
    BK --> ST[(zammad-storage volume<br/>fayllar)]
    RAILS --> ST
    BK --> BV[(zammad-backup volume<br/>/var/tmp/zammad)]
```

## 2. Servislar jadvali

| Servis | Vazifasi | Ma'lumot saqlanadigan joy |
|--------|----------|---------------------------|
| `zammad-nginx` | Reverse proxy; yagona tashqi kirish nuqtasi (`NGINX_EXPOSE_PORT`, standart 8080) | — |
| `zammad-railsserver` | Zammad veb-ilovasi va REST/GraphQL API | `zammad-storage` |
| `zammad-websocket` | Brauzer bilan real vaqt aloqasi (yangilanishlar) | — |
| `zammad-scheduler` | Fon ishlari: e-pochta, triggerlar, eslatmalar, eskalatsiya | — |
| `zammad-init` | Birinchi ishga tushirishda DB migratsiyalari | — |
| `zammad-postgresql` | Asosiy ma'lumotlar bazasi | `postgresql-data` |
| `zammad-redis` | Sessiya/keshlar va navbatlar | `redis-data` |
| `zammad-memcached` | Kesh | — |
| `zammad-elasticsearch` | To'liq matnli qidiruv | `elasticsearch-data` |
| `zammad-backup` | Rasmiy kunlik zaxira (`/var/tmp/zammad`) | `zammad-backup`, `zammad-storage` |

## 3. Ma'lumotlar oqimi

1. Foydalanuvchi brauzerda `http://localhost:8080` ni ochadi; so'rov nginx orqali `railsserver` ga boradi.
2. Real vaqtli yangilanishlar (yangi tiket, javob) WebSocket orqali `zammad-websocket` ga yo'naltiriladi.
3. Tiketlar, foydalanuvchilar, sozlamalar PostgreSQL da; biriktirilgan fayllar `zammad-storage` volume da saqlanadi.
4. Qidiruv Elasticsearch indeksidan, kesh Memcached/Redis dan olinadi.
5. `scheduler` fon vazifalarini bajaradi; `backup` har kecha DB va fayllarni arxivlaydi. Bundan tashqari `scripts/backup.sh` qo'shimcha, tekshiriladigan zaxira yaratadi (`docs/backup-restore.md`).

## 4. Rollar

| Rol | Imkoniyatlari |
|-----|---------------|
| Administrator (Admin) | Foydalanuvchi, guruh, rol, sozlamalarni boshqarish; barcha tiketlar |
| Operator (Agent) | O'ziga ruxsat berilgan guruhlardagi tiketlarni ko'rish, javob berish, holat/ustuvorlikni o'zgartirish |
| Mijoz (Customer) | Faqat o'z tiketlarini yaratish va ko'rish |

## 5. Tarmoq va portlar

- Tashqariga faqat `zammad-nginx` porti ochiladi (`NGINX_EXPOSE_PORT`, standart `8080`). PostgreSQL, Redis, Memcached, Elasticsearch tashqariga chiqarilmagan — faqat Compose ichki tarmog'ida.
- Docker volume'lar: `postgresql-data`, `redis-data`, `elasticsearch-data`, `zammad-storage`, `zammad-backup` (ularni `down -v` o'chiradi — ishlatmang).

## 6. Texnologiyalar

Zammad (versiya `VERSION`, `.env` orqali), PostgreSQL, Redis, Memcached, Elasticsearch, nginx, Docker Compose >= 2.23.1. Aniq versiyalar `docker-compose.yml` va `.env.dist` da.
