#!/usr/bin/env bash
# Zammad (Docker Compose) zaxira nusxasi: PostgreSQL dump + fayllar (storage) + SHA-256 + manifest.
# Jonli stek bilan faqat o'qish rejimida ishlaydi (hech narsa to'xtatilmaydi/o'chirilmaydi).
# Istalgan joydan ishga tushirish mumkin:  bash helpdesk-system/scripts/backup.sh
set -Eeuo pipefail
umask 077

# shellcheck source=lib/common.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"

usage() {
  cat <<'USAGE'
Foydalanish: backup.sh [variantlar]

  --dir PATH      Zaxira ildiz katalogi (standart: <helpdesk-system>/backups,
                  yoki .env/muhitdagi HELPDESK_BACKUP_DIR).
  --keep N        Faqat eng yangi N ta zaxirani saqlash (eskilari o'chiriladi).
                  0 = o'chirmaslik. Standart: HELPDESK_BACKUP_KEEP yoki 7.
  --official      Qo'shimcha: Zammad'ning rasmiy zammad-backup mexanizmini ham bir marta
                  ishga tushirib (BACKUP_ONCE=true), natijani official/ ichiga nusxalash.
  --dry-run       Faqat reja ko'rsatiladi, hech narsa yozilmaydi.
  -h, --help      Shu yordam.

Muhit: COMPOSE_PROJECT_NAME (standart: helpdesk), .env faylidan o'qiladi.
Natija: <dir>/<YYYYMMDDTHHMMSSZ>/{db.dump,storage.tar.gz,manifest.txt,SHA256SUMS}
USAGE
}

KEEP_ARG="" DIR_ARG="" OFFICIAL=0 DRYRUN=0
while [ $# -gt 0 ]; do
  case "$1" in
    --dir)      [ $# -ge 2 ] || die "--dir qiymat talab qiladi"; DIR_ARG=$2; shift 2 ;;
    --keep)     [ $# -ge 2 ] || die "--keep qiymat talab qiladi"; KEEP_ARG=$2; shift 2 ;;
    --official) OFFICIAL=1; shift ;;
    --dry-run)  DRYRUN=1; shift ;;
    -h|--help)  usage; exit 0 ;;
    *)          usage >&2; die "noma'lum argument: $1" ;;
  esac
done

# Nisbiy --dir ni cwd ga nisbatan mutlaqga aylantiramiz (hs_init cwd ni o'zgartiradi).
if [ -n "$DIR_ARG" ]; then
  mkdir -p "$DIR_ARG" 2>/dev/null || true
  DIR_ARG="$(cd "$DIR_ARG" 2>/dev/null && pwd)" || die "--dir mavjud emas/ochilmaydi"
fi
hs_init

BACKUP_ROOT="${DIR_ARG:-$(env_get HELPDESK_BACKUP_DIR "$HS_PROJECT_DIR/backups")}"
KEEP="${KEEP_ARG:-$(env_get HELPDESK_BACKUP_KEEP 7)}"
[[ "$KEEP" =~ ^[0-9]+$ ]] || die "--keep butun son bo'lishi kerak (berilgan: '$KEEP')"

TS="$(date -u +%Y%m%dT%H%M%SZ)"
DEST="$BACKUP_ROOT/$TS"
TMP="$BACKUP_ROOT/.partial-$TS"

log "Loyiha: $HS_PROJECT | maqsad: $DEST | saqlash: ${KEEP} ta (0=cheksiz) | rasmiy zaxira: $OFFICIAL"

if [ "$DRYRUN" -eq 1 ]; then
  cat <<PLAN
[dry-run] Bajariladigan qadamlar:
  1. pg_dump -Fc (zammad-postgresql ichida) -> $DEST/db.dump
  2. tar.gz  (/opt/zammad/storage, zammad-storage volume, faqat o'qish) -> $DEST/storage.tar.gz
  3. (ixtiyoriy --official) BACKUP_ONCE=true zammad-backup -> $DEST/official/
  4. manifest.txt + SHA256SUMS, butunlik tekshiruvi (gzip -t, tar -t, pg_restore --list)
  5. Retention: eng yangi $KEEP ta zaxira qoladi (0 = o'chirmaslik)
Hech narsa yozilmadi.
PLAN
  exit 0
fi

# --- Oldindan tekshiruv -------------------------------------------------------
service_running zammad-postgresql \
  || die "zammad-postgresql ishlamayapti (loyiha '$HS_PROJECT'). Avval stekni ishga tushiring."

mkdir -p "$BACKUP_ROOT"
chmod 700 "$BACKUP_ROOT" 2>/dev/null || true
mkdir -m 700 "$TMP"
cleanup() {
  local rc=$?
  if [ -d "$TMP" ]; then rm -rf -- "$TMP"; fi
  if [ "$rc" -ne 0 ]; then warn "zaxira muvaffaqiyatsiz (kod $rc); to'liqsiz fayllar o'chirildi."; fi
}
trap cleanup EXIT

# --- 1. PostgreSQL dump (custom format) ----------------------------------------
log "1/4 PostgreSQL dump (pg_dump -Fc)..."
dc exec -T zammad-postgresql sh -c \
  'PGPASSWORD="$ZAMMAD_DB_PASS" exec pg_dump --no-password -h 127.0.0.1 -U "$ZAMMAD_DB_USER" -d "$ZAMMAD_DB" -Fc --no-owner --no-privileges' \
  > "$TMP/db.dump"
[ -s "$TMP/db.dump" ] || die "db.dump bo'sh."

# --- 2. Fayllar (attachments / storage) ----------------------------------------
log "2/4 Fayllar arxivi (/opt/zammad/storage)..."
dc run --rm --no-deps -T --entrypoint tar zammad-backup -C /opt/zammad -czf - storage \
  > "$TMP/storage.tar.gz"
[ -s "$TMP/storage.tar.gz" ] || die "storage.tar.gz bo'sh."

# --- 3. (ixtiyoriy) Zammad'ning rasmiy zaxirasi ---------------------------------
if [ "$OFFICIAL" -eq 1 ]; then
  log "3/4 Rasmiy zammad-backup (BACKUP_ONCE=true)..."
  dc run --rm --no-deps -T --env BACKUP_ONCE=true zammad-backup >&2
  mkdir -m 700 "$TMP/official"
  for pat in '_zammad_db\.psql\.gz$' '_zammad_files\.tar\.gz$'; do
    name="$(dc run --rm --no-deps -T --entrypoint sh zammad-backup -c \
      "ls -1t /var/tmp/zammad | grep -v '^latest_' | grep -E '$pat' | head -n1" | tr -d '\r')"
    [ -n "$name" ] || die "rasmiy zaxira fayli topilmadi ($pat)."
    dc run --rm --no-deps -T --entrypoint cat zammad-backup "/var/tmp/zammad/$name" > "$TMP/official/$name"
  done
else
  log "3/4 Rasmiy zaxira o'tkazib yuborildi (--official berilmagan)."
fi

# --- 4. Butunlikni tekshirish, manifest, checksum -------------------------------
log "4/4 Tekshiruv, manifest va SHA-256..."
gzip -t "$TMP/storage.tar.gz" || die "storage.tar.gz buzilgan (gzip)."
tar -tzf "$TMP/storage.tar.gz" >/dev/null || die "storage.tar.gz o'qilmadi (tar)."
dc exec -T zammad-postgresql pg_restore --list < "$TMP/db.dump" >/dev/null \
  || die "db.dump yaroqsiz (pg_restore --list)."

img() {
  local cid
  cid="$(dc ps -q "$1" 2>/dev/null | head -n1 | tr -d '\r')"
  if [ -n "$cid" ]; then docker inspect --format '{{.Config.Image}}' "$cid" 2>/dev/null || echo unknown; else echo unknown; fi
}
size() { wc -c < "$1" | tr -d ' '; }
{
  echo "format_version=1"
  echo "created_utc=$TS"
  echo "project=$HS_PROJECT"
  echo "host=$(hostname 2>/dev/null || echo unknown)"
  echo "zammad_image=$(img zammad-railsserver)"
  echo "postgres_image=$(img zammad-postgresql)"
  echo "db_dump_format=pg_dump -Fc --no-owner --no-privileges"
  echo "db_dump_bytes=$(size "$TMP/db.dump")"
  echo "storage_archive_bytes=$(size "$TMP/storage.tar.gz")"
  echo "official_included=$OFFICIAL"
  echo "created_by=scripts/backup.sh"
} > "$TMP/manifest.txt"

(
  cd "$TMP"
  files=(db.dump storage.tar.gz manifest.txt)
  if [ -d official ]; then for f in official/*; do files+=("$f"); done; fi
  sha256_make "${files[@]}" > SHA256SUMS
  sha256_check SHA256SUMS >/dev/null
)

chmod 600 "$TMP"/* "$TMP"/official/* 2>/dev/null || true
chmod 700 "$TMP/official" 2>/dev/null || true
mv -- "$TMP" "$DEST"
chmod 700 "$DEST"
printf '%s\n' "$TS" > "$BACKUP_ROOT/LATEST"
chmod 600 "$BACKUP_ROOT/LATEST" 2>/dev/null || true
log "Tayyor: $DEST"

# --- Retention ------------------------------------------------------------------
if [ "$KEEP" -gt 0 ]; then
  mapfile -t all < <(find "$BACKUP_ROOT" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null \
    | grep -E "$BACKUP_NAME_RE" | sort -r)
  idx=0
  for d in "${all[@]}"; do
    idx=$((idx + 1))
    if [ "$idx" -gt "$KEEP" ] && [ -f "$BACKUP_ROOT/$d/SHA256SUMS" ]; then
      log "Retention: eski zaxira o'chirilmoqda: $d"
      rm -rf -- "${BACKUP_ROOT:?}/$d"
    fi
  done
fi
log "OK. Tiklash:  scripts/restore.sh \"$DEST\" --dry-run"
