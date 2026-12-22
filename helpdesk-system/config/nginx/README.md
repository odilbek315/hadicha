# HTTPS (Let's Encrypt) - hujjat

Mahalliy ishlatishda HTTPS shart emas: Zammad `http://127.0.0.1:8080` da ishlaydi.

Ishlab chiqarish (production) uchun ikki variant:

1. `https-letsencrypt.yml` - nginx-proxy + acme-companion (shu papkada, avtomatik sertifikat).
2. Rasmiy `scenarios/add-nginx-proxy-manager.yml` - veb-interfeysli proxy manager (port 81).

## Variant 1 talablari
- Domen (misol: `ticket.example.com` - o'z domeningiz bilan almashtiring) A-yozuvi serverga qaragan.
- Serverda 80 va 443 portlar bo'sh (bu mashinada proxy-manager ularni band qilgan, shu sabab lokal ishga tushirilmagan).
- `.env` ga: `VIRTUAL_HOST`, `LETSENCRYPT_HOST`, `LETSENCRYPT_EMAIL`, `ZAMMAD_FQDN`, `ZAMMAD_HTTP_TYPE=https`, `NGINX_SERVER_SCHEME=https`.

## Ishga tushirish
```
docker compose -p helpdesk -f docker-compose.yml -f docker-compose.override.yml \
  -f config/nginx/https-letsencrypt.yml up -d
```
Sertifikat birinchi so'rovdan bir necha daqiqada olinadi. Tekshirish: `curl -I https://ticket.example.com`.
