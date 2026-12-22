#!/usr/bin/env bash
# Zammad (Docker Compose) ni backup.sh yaratgan zaxiradan tiklash.
# DIQQAT: bu DESTRUKTIV amal - joriy ma'lumotlar bazasi va fayllar (storage) almashtiriladi.
# Avval NUSXA/TEST muhitida sinang (COMPOSE_PROJECT_NAME=helpdesk-restore-test) - docs/backup-restore.md.
# Hech qachon `docker compose down -v` ishlatilmaydi; faqat Zammad ilova servislari to'xtatiladi.
set -Eeuo pipefail
umask 077

# shellcheck source=lib/common.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

usage() {
  cat <<'USAGE'
Foydalanish: restore.sh <zaxira-katalogi> [variantlar]

  <zaxira-katalogi>  backups/<YYYYMMDDTHHMMSSZ> (ichida db.dump, storage.tar.gz, SHA256SUMS)
  --yes              DESTRUKTIV tiklashni tasdiqlash (usiz hech narsa o'zgarmaydi).
  --dry-run          Faqat tekshiruv (checksum) va reja; hech narsa o'zgarmaydi.
  --no-pre-backup    Tiklashdan oldingi avtomatik xavfsizlik zaxirasini o'tkazib yuborish
                     (faqat bo'sh test muhiti uchun tavsiya etiladi).
  --no-reindex       Elasticsearch qayta indekslashni o'tkazib yuborish.
  -h, --help         Shu yordam.

Muhit: COMPOSE_PROJECT_NAME (standart: helpdesk), NGINX_EXPOSE_PORT (standart: 8080) - .env yoki muhitdan.

Test muhitida (alohida loyiha, boshqa port, yangi volume'lar):
  COMPOSE_PROJECT_NAME=helpdesk-restore-test NGINX_EXPOSE_PORT=8081 \
    scripts/restore.sh backups/<vaqt> --yes --no-pre-backup
USAGE
}

SRC="" YES=0 DRYRUN=0 PREBACKUP=1 REINDEX=1
while [ $# -gt 0 ]; do
  case "$1" in
    --yes)            YES=1; shift ;;
    --dry-run)        DRYRUN=1; shift ;;
    --no-pre-backup)  PREBACKUP=0; shift ;;
    --no-reindex)     REINDEX=0; shift ;;
    -h|--help)        usage; exit 0 ;;
    -*)               usage >&2; die "noma'lum argument: $1" ;;
    *)                [ -z "$SRC" ] || die "faqat bitta zaxira katalogi beriladi"; SRC=$1; shift ;;
  esac
done
[ -n "$SRC" ] || { usage >&2; die "zaxira katalogi ko'rsatilmagan"; }
[ -d "$SRC" ] || die "katalog topilmadi: $SRC"
SRC="$(cd "$SRC" && pwd)"   # mutlaq yo'l (hs_init cwd ni o'zgartiradi)

hs_init
PORT="$(env_get NGINX_EXPOSE_PORT 8080)"
APP_SERVICES=(zammad-nginx zammad-railsserver zammad-scheduler zammad-websocket zammad-backup)

# --- 1. Zaxira butunligini tekshirish (har doim, --dry-run da ham) --------------
log "Zaxira: $SRC"
for f in db.dump storage.tar.gz manifest.txt SHA256SUMS; do
  [ -f "$SRC/$f" ] || die "zaxirada '$f' yo'q."
done
log "SHA-256 tekshirilmoqda..."
( cd "$SRC" && sha256_check SHA256SUMS ) || die "checksum mos kelmadi - zaxira buzilgan, tiklash TO'XTATILDI."
gzip -t "$SRC/storage.tar.gz" || die "storage.tar.gz buzilgan."
log "Checksum OK."

BK_PROJECT="$(grep -E '^project=' "$SRC/manifest.txt" | cut -d= -f2- | tr -d '\r' || true)"
BK_IMAGE="$(grep -E '^zammad_image=' "$SRC/manifest.txt" | cut -d= -f2- | tr -d '\r' || true)"
log "Manifest: loyiha=${BK_PROJECT:-?} zammad_image=${BK_IMAGE:-?}"

cur_cid="$(dc ps -q zammad-railsserver 2>/dev/null | head -n1 | tr -d '\r' || true)"
if [ -n "$cur_cid" ] && [ -n "$BK_IMAGE" ] && [ "$BK_IMAGE" != unknown ]; then
  cur_image="$(docker inspect --format '{{.Config.Image}}' "$cur_cid" 2>/dev/null || true)"
  if [ -n "$cur_image" ] && [ "$cur_image" != "$BK_IMAGE" ]; then
    warn "Zammad versiyasi farq qiladi: zaxira=$BK_IMAGE, hozir=$cur_image. Bir xil versiyada tiklang."
  fi
fi

cat <<PLAN

=== Tiklash rejasi (loyiha: $HS_PROJECT, port: $PORT) ===
  1. (ixtiyoriy) Tiklashdan oldingi xavfsizlik zaxirasi: backup.sh --keep 0  [pre-backup=$PREBACKUP]
  2. To'xtatiladigan servislar: ${APP_SERVICES[*]}
     (postgresql, redis, memcached, elasticsearch ishlashda qoladi; 'down -v' ISHLATILMAYDI)
  3. DB: DROP DATABASE + CREATE DATABASE + pg_restore (db.dump)
  4. Fayllar: /opt/zammad/storage tozalanadi va storage.tar.gz'dan tiklanadi
  5. Elasticsearch indeksi qayta quriladi  [reindex=$REINDEX]
  6. Servislar qayta ishga tushiriladi, sog'liq tekshiruvi
PLAN

if [ "$DRYRUN" -eq 1 ]; then
  log "[dry-run] Zaxira yaroqli. Hech narsa o'zgartirilmadi."
  exit 0
fi
if [ "$YES" -ne 1 ]; then
  die "Bu destruktiv amal. Tasdiqlash uchun --yes qo'shing (avval --dry-run va TEST muhitida sinang)."
fi

# --- 2. Oldindan tekshiruvlar ---------------------------------------------------
service_running zammad-postgresql \
  || { log "zammad-postgresql ishga tushirilmoqda..."; dc up -d --wait zammad-postgresql; }

if [ "$PREBACKUP" -eq 1 ]; then
  log "Tiklashdan oldingi xavfsizlik zaxirasi..."
  bash "$HS_LIB_DIR/../backup.sh" --keep 0 || die "xavfsizlik zaxirasi bajarilmadi - tiklash to'xtatildi (o'tkazib yuborish: --no-pre-backup)."
fi

# --- 3. Ilova servislarini to'xtatish -------------------------------------------
log "Ilova servislari to'xtatilmoqda: ${APP_SERVICES[*]}"
dc stop "${APP_SERVICES[@]}"

# --- 4. Ma'lumotlar bazasi ------------------------------------------------------
log "DB qayta yaratilmoqda va tiklanmoqda..."
dc exec -T zammad-postgresql sh -c '
  set -e
  export PGPASSWORD="$POSTGRES_PASSWORD"
  psql -v ON_ERROR_STOP=1 --no-password -h 127.0.0.1 -U "$POSTGRES_USER" -d postgres \
    -c "DROP DATABASE IF EXISTS \"$ZAMMAD_DB\" WITH (FORCE)" \
    -c "CREATE DATABASE \"$ZAMMAD_DB\" OWNER \"$ZAMMAD_DB_USER\""
'
dc exec -T zammad-postgresql sh -c '
  set -e
  export PGPASSWORD="$POSTGRES_PASSWORD"
  pg_restore --no-password -h 127.0.0.1 -U "$POSTGRES_USER" -d "$ZAMMAD_DB" \
    --no-owner --role="$ZAMMAD_DB_USER" --exit-on-error
' < "$SRC/db.dump"
log "DB tiklandi."

# --- 5. Fayllar -----------------------------------------------------------------
log "Fayllar (storage) tiklanmoqda..."
dc run --rm --no-deps -T --entrypoint sh zammad-backup -c \
  'set -e; mkdir -p /opt/zammad/storage; find /opt/zammad/storage -mindepth 1 -delete; tar -xzf - -C /opt/zammad' \
  < "$SRC/storage.tar.gz"
log "Fayllar tiklandi."

# --- 6. Qayta indekslash + ishga tushirish ----------------------------------------
dc up -d --wait zammad-elasticsearch zammad-redis zammad-memcached
if [ "$REINDEX" -eq 1 ]; then
  log "Elasticsearch qayta indekslanmoqda (rake zammad:searchindex:rebuild)..."
  dc run --rm -T zammad-railsserver bundle exec rake zammad:searchindex:rebuild
fi
log "Servislar ishga tushirilmoqda..."
dc up -d

# --- 7. Sog'liq tekshiruvi ------------------------------------------------------
log "Sog'liq tekshiruvi (har biri ~5s, 60 urinishgacha)..."
ok=0
for _ in $(seq 1 60); do
  if dc exec -T zammad-railsserver curl -sf -o /dev/null http://127.0.0.1:3000/api/v1/signshow 2>/dev/null; then ok=1; break; fi
  sleep 5
done
[ "$ok" -eq 1 ] || die "Rails /api/v1/signshow javob bermadi. 'docker compose -p $HS_PROJECT logs zammad-railsserver' ni ko'ring."
if command -v curl >/dev/null 2>&1; then
  code="$(curl -s -o /dev/null -w '%{http_code}' "http://localhost:$PORT/" || true)"
  log "nginx http://localhost:$PORT/ -> HTTP $code"
fi
tickets="$(dc exec -T zammad-postgresql sh -c 'PGPASSWORD="$ZAMMAD_DB_PASS" psql --no-password -h 127.0.0.1 -U "$ZAMMAD_DB_USER" -d "$ZAMMAD_DB" -Atc "SELECT count(*) FROM tickets"' | tr -d '\r' || true)"
log "DB tekshiruvi: tickets jadvalida $tickets ta yozuv."
dc ps
log "TIKLASH TUGADI. Brauzerda kirib natijani qo'lda tasdiqlang (docs/backup-restore.md, 'Tekshirish')."
