#!/usr/bin/env bash
# Umumiy yordamchi funksiyalar: backup.sh va restore.sh tomonidan `source` qilinadi.
# (Shared helpers for backup.sh / restore.sh. Not meant to be executed directly.)

# Git Bash (MSYS) docker.exe ga berilgan "/opt/zammad" kabi yo'llarni buzmasligi uchun.
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL='*'

HS_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HS_PROJECT_DIR="$(cd "$HS_LIB_DIR/../.." && pwd)"   # helpdesk-system/

log()  { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
warn() { printf '[%s] OGOHLANTIRISH: %s\n' "$(date +%H:%M:%S)" "$*" >&2; }
die()  { printf '[%s] XATO: %s\n' "$(date +%H:%M:%S)" "$*" >&2; exit 1; }

# env_get KEY [DEFAULT]
# Qiymat tartibi: jarayon muhiti > helpdesk-system/.env > DEFAULT.
# .env fayli `source` QILINMAYDI (qiymatlarda bo'shliq/maxsus belgilar bo'lishi mumkin).
env_get() {
  local key=$1 def=${2-} val=""
  if [ -n "${!key+x}" ] && [ -n "${!key}" ]; then
    printf '%s' "${!key}"
    return 0
  fi
  if [ -f "${HELPDESK_ENV_FILE:-$HS_PROJECT_DIR/.env}" ]; then
    val=$(tr -d '\r' < "${HELPDESK_ENV_FILE:-$HS_PROJECT_DIR/.env}" \
      | grep -E "^[[:space:]]*${key}=" | tail -n1 \
      | sed -E "s/^[[:space:]]*${key}=//; s/[[:space:]]+#.*\$//; s/^\"(.*)\"\$/\1/; s/^'(.*)'\$/\1/") || true
  fi
  if [ -n "$val" ]; then printf '%s' "$val"; else printf '%s' "$def"; fi
}

# hs_init: compose loyiha nomini aniqlaydi va katalogga o'tadi. Argumentlar tahlilidan
# KEYIN chaqiring (nisbiy yo'llar avval mutlaqga aylantirilgan bo'lishi kerak).
hs_init() {
  command -v docker >/dev/null 2>&1 || die "docker topilmadi (PATH)."
  docker compose version >/dev/null 2>&1 || die "'docker compose' (v2) topilmadi."
  # HELPDESK_ENV_FILE=/yo'l/test.env  -> docker compose ham, skript ham shu faylni ishlatadi
  # (test muhiti uchun alohida .env; asosiy .env ga tegilmaydi).
  if [ -n "${HELPDESK_ENV_FILE:-}" ]; then
    [ -f "$HELPDESK_ENV_FILE" ] || die "HELPDESK_ENV_FILE topilmadi: $HELPDESK_ENV_FILE"
    if command -v cygpath >/dev/null 2>&1; then COMPOSE_ENV_FILES="$(cygpath -m "$HELPDESK_ENV_FILE")"; else COMPOSE_ENV_FILES="$HELPDESK_ENV_FILE"; fi
    export COMPOSE_ENV_FILES
  fi
  HS_PROJECT="$(env_get COMPOSE_PROJECT_NAME helpdesk)"
  cd "$HS_PROJECT_DIR" || die "katalogga o'tib bo'lmadi: $HS_PROJECT_DIR"
}

# dc ...: `docker compose -p <loyiha> ...` (cwd = helpdesk-system, shuning uchun .env/compose fayllari topiladi)
dc() { docker compose -p "$HS_PROJECT" "$@"; }

# service_running SERVICE -> 0 agar konteyner ishlayotgan bo'lsa
service_running() {
  dc ps --status running --services 2>/dev/null | tr -d '\r' | grep -qx "$1"
}

sha256_make() { # sha256_make FILE...  (joriy katalogda)
  if command -v sha256sum >/dev/null 2>&1; then sha256sum "$@"; else shasum -a 256 "$@"; fi
}
sha256_check() { # sha256_check SUMFILE (joriy katalogda)
  if command -v sha256sum >/dev/null 2>&1; then sha256sum -c "$1"; else shasum -a 256 -c "$1"; fi
}

# Zaxira katalogi nomi: UTC vaqt, masalan 20260101T030000Z
# shellcheck disable=SC2034
BACKUP_NAME_RE='^[0-9]{8}T[0-9]{6}Z$'
