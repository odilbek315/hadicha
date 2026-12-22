#!/usr/bin/env bash
# =============================================================================
# render-autowizard.sh - turn config/autowizard.json (template with __PLACEHOLDERS__)
# into a real Zammad autowizard document, taking values from the environment / .env.
#
# Zammad's autowizard does NOT expand environment variables itself, so the secret
# (admin password) is injected here and never stored in the repository.
#
#   ./scripts/render-autowizard.sh              # print compact JSON to stdout
#   ./scripts/render-autowizard.sh --write-env  # put AUTOWIZARD_JSON='...' into .env
#                                               # (replaces an existing AUTOWIZARD_JSON line)
#
# docker-compose.yml forwards AUTOWIZARD_JSON (must be BASE64, see below) and AUTOWIZARD_RELATIVE_PATH to the containers; zammad-init decodes it (first install only) and writes it to auto_wizard.json (
# auto_wizard.json (https://docs.zammad.org/en/latest/appendix/environment-variables.html ,
# variable AUTOWIZARD_JSON). Alternative: AUTOWIZARD_RELATIVE_PATH = path of a mounted file
# relative to the Zammad root (AutoWizard.file_location in zammad/lib/auto_wizard.rb).
#
# Autowizard format reference (no page in docs.zammad.org; official example file):
#   https://github.com/zammad/zammad/blob/stable/contrib/auto_wizard_example.json
# Run it by opening  <url>/#getting_started/auto_wizard[/<TOKEN>]  in a browser (only works while the
# system is not yet configured). If ZAMMAD_AUTOWIZARD_TOKEN is empty the "Token" key is removed.
#
# Required: ZAMMAD_ADMIN_EMAIL, ZAMMAD_ADMIN_PASSWORD. Optional (defaults in brackets):
#   ZAMMAD_ADMIN_FIRSTNAME [Admin]  ZAMMAD_ADMIN_LASTNAME [User]  ZAMMAD_ORG_NAME [Demo Organization]
#   ZAMMAD_PRODUCT_NAME [Helpdesk]   ZAMMAD_HTTP_TYPE [http]      ZAMMAD_FQDN [localhost:8080]
#   ZAMMAD_AUTOWIZARD_TOKEN []       ZAMMAD_PW_* (see config/zammad.env.example)
# =============================================================================
set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT_DIR=$(dirname "$SCRIPT_DIR")
TEMPLATE="$ROOT_DIR/config/autowizard.json"
ENV_FILE="$ROOT_DIR/.env"

load_env_file() {
  local f=$1 line key val
  [ -f "$f" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case $line in '' | '#'*) continue ;; esac
    [[ $line == *=* ]] || continue
    key=${line%%=*}; val=${line#*=}; key=${key#export }
    [[ $key =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    if [[ $val == \"*\" && ${#val} -ge 2 ]]; then val=${val:1:${#val}-2}; fi
    if [[ $val == \'*\' && ${#val} -ge 2 ]]; then val=${val:1:${#val}-2}; fi
    if [ -z "${!key+x}" ]; then export "$key=$val"; fi
  done <"$f"
}
load_env_file "$ROOT_DIR/config/zammad.env"
load_env_file "$ENV_FILE"

command -v jq >/dev/null 2>&1 || { echo "ERROR: jq is required." >&2; exit 2; }
: "${ZAMMAD_ADMIN_EMAIL:?set ZAMMAD_ADMIN_EMAIL in .env}"
: "${ZAMMAD_ADMIN_PASSWORD:?set ZAMMAD_ADMIN_PASSWORD in .env}"

# Single quotes would break the AUTOWIZARD_JSON='...' line in .env.
case "$ZAMMAD_ADMIN_PASSWORD$ZAMMAD_ADMIN_EMAIL" in
  *\'*) echo "ERROR: values must not contain a single quote (') when written to .env." >&2; exit 2 ;;
esac

# Native Windows jq.exe cannot open MSYS paths such as /c/...; convert when cygpath exists.
TEMPLATE_ARG=$TEMPLATE
command -v cygpath >/dev/null 2>&1 && TEMPLATE_ARG=$(cygpath -m "$TEMPLATE")

rendered=$(jq -c \
  --arg email "$ZAMMAD_ADMIN_EMAIL" \
  --arg pass "$ZAMMAD_ADMIN_PASSWORD" \
  --arg first "${ZAMMAD_ADMIN_FIRSTNAME:-Admin}" \
  --arg last "${ZAMMAD_ADMIN_LASTNAME:-User}" \
  --arg org "${ZAMMAD_ORG_NAME:-Demo Organization}" \
  --arg product "${ZAMMAD_PRODUCT_NAME:-Helpdesk}" \
  --arg http "${ZAMMAD_HTTP_TYPE:-http}" \
  --arg fqdn "${ZAMMAD_FQDN:-localhost:8080}" \
  --arg token "${ZAMMAD_AUTOWIZARD_TOKEN:-}" \
  --arg pwmin "${ZAMMAD_PW_MIN_SIZE:-10}" \
  --arg pw2l "${ZAMMAD_PW_2LOWER_2UPPER:-true}" \
  --arg pwdig "${ZAMMAD_PW_NEED_DIGIT:-true}" \
  --arg pwspec "${ZAMMAD_PW_NEED_SPECIAL:-true}" \
  --arg pwfail "${ZAMMAD_PW_MAX_LOGIN_FAILED:-5}" '
  {
    "__ZAMMAD_ADMIN_EMAIL__": $email, "__ZAMMAD_ADMIN_PASSWORD__": $pass,
    "__ZAMMAD_ADMIN_FIRSTNAME__": $first, "__ZAMMAD_ADMIN_LASTNAME__": $last,
    "__ZAMMAD_ORG_NAME__": $org, "__ZAMMAD_PRODUCT_NAME__": $product,
    "__ZAMMAD_HTTP_TYPE__": $http, "__ZAMMAD_FQDN__": $fqdn,
    "__ZAMMAD_AUTOWIZARD_TOKEN__": $token
  } as $map
  | walk(if type == "string" and $map[.] != null then $map[.] else . end)
  | (.Settings[] | select(.name == "password_min_size") | .value) = ($pwmin | tonumber)
  | (.Settings[] | select(.name == "password_max_login_failed") | .value) = ($pwfail | tonumber)
  | (.Settings[] | select(.name == "password_min_2_lower_2_upper_characters") | .value) = ($pw2l == "true")
  | (.Settings[] | select(.name == "password_need_digit") | .value) = ($pwdig == "true")
  | (.Settings[] | select(.name == "password_need_special_character") | .value) = ($pwspec == "true")
  | if $token == "" then del(.Token) else . end
' "$TEMPLATE_ARG") || { echo "ERROR: rendering failed (check numeric ZAMMAD_PW_* values)." >&2; exit 1; }

# The official image (bin/docker-entrypoint, zammad-init) does `base64 -d <<< "$AUTOWIZARD_JSON"`,
# so AUTOWIZARD_JSON must be BASE64 (verified live on Zammad 7.3.1), not raw JSON.
b64=$(printf '%s' "$rendered" | base64 | tr -d '
')

case "${1:-}" in
  --write-env)
    tmp=$(mktemp)
    if [ -f "$ENV_FILE" ]; then grep -v -e '^AUTOWIZARD_JSON=' -e '^AUTOWIZARD_RELATIVE_PATH=' "$ENV_FILE" >"$tmp" || true; fi
    # storage/ is the only directory shared between zammad-init and zammad-railsserver (volume zammad-storage)
    printf 'AUTOWIZARD_RELATIVE_PATH=storage/auto_wizard.json
AUTOWIZARD_JSON=%s
' "$b64" >>"$tmp"
    cat "$tmp" >"$ENV_FILE"; rm -f "$tmp"
    echo "AUTOWIZARD_JSON (base64) written to $ENV_FILE (git-ignored; it contains the admin password)." >&2
    echo "NOTE: zammad-init only saves it on the FIRST install (empty database). On a running, not yet configured system: ./scripts/render-autowizard.sh | docker compose exec -T zammad-railsserver sh -c 'cat > storage/auto_wizard.json'" >&2
    echo "Then open: ${ZAMMAD_HTTP_TYPE:-http}://${ZAMMAD_FQDN:-localhost:8080}/#getting_started/auto_wizard${ZAMMAD_AUTOWIZARD_TOKEN:+/$ZAMMAD_AUTOWIZARD_TOKEN}" >&2
    ;;
  --base64) printf '%s
' "$b64" ;;
  *) printf '%s
' "$rendered" ;;
esac
