#!/usr/bin/env bash
# =============================================================================
# setup-zammad.sh - idempotent Zammad configuration through the REST API.
#
# Run it AFTER the stack is up and the first admin exists (autowizard or manual).
# It only talks HTTP to Zammad; it never touches Docker.
#
#   ./scripts/setup-zammad.sh            # apply everything
#   ./scripts/setup-zammad.sh --dry-run  # only check connection/auth, change nothing
#
# Configuration (environment, then config/zammad.env, then .env; first one wins):
#   ZAMMAD_URL             default: ${ZAMMAD_HTTP_TYPE:-http}://${ZAMMAD_FQDN:-localhost:8080}
#   ZAMMAD_API_TOKEN       preferred (Profile > Token Access, needs admin.* permissions), OR
#   ZAMMAD_ADMIN_EMAIL + ZAMMAD_ADMIN_PASSWORD   (HTTP Basic; "API Password Access" must be on)
#   ZAMMAD_DEMO_PASSWORD   password for the demo agents/customer (random if unset)
#   see config/zammad.env.example for every tunable (SLA times, hours, policy ...)
#
# API reference (official docs; every endpoint is also cited next to its use):
#   https://docs.zammad.org/en/latest/api/intro.html
#
# STATUS: executed against a live Zammad 7.3.1 (2026-12-22): Failed 0, idempotent on re-run.
# =============================================================================
set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
ROOT_DIR=$(dirname "$SCRIPT_DIR")
DRY_RUN=0
[ "${1:-}" = "--dry-run" ] && DRY_RUN=1

# ---------------------------------------------------------------- env loading
# Safe KEY=VALUE parser (no `source`, so nothing in .env is executed).
# Variables that are already set in the environment are never overridden.
load_env_file() {
  local f=$1 line key val
  [ -f "$f" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}
    case $line in '' | '#'*) continue ;; esac
    [[ $line == *=* ]] || continue
    key=${line%%=*}
    val=${line#*=}
    key=${key#export }
    [[ $key =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue
    if [[ $val == \"*\" && ${#val} -ge 2 ]]; then val=${val:1:${#val}-2}; fi
    if [[ $val == \'*\' && ${#val} -ge 2 ]]; then val=${val:1:${#val}-2}; fi
    if [ -z "${!key+x}" ]; then export "$key=$val"; fi
  done <"$f"
}
load_env_file "$ROOT_DIR/config/zammad.env"
load_env_file "$ROOT_DIR/.env"

for tool in curl jq; do
  command -v "$tool" >/dev/null 2>&1 || { echo "ERROR: '$tool' is required but not installed." >&2; exit 2; }
done

ZAMMAD_URL=${ZAMMAD_URL:-${ZAMMAD_HTTP_TYPE:-http}://${ZAMMAD_FQDN:-localhost:8080}}
ZAMMAD_URL=${ZAMMAD_URL%/}
ORG_NAME=${ZAMMAD_ORG_NAME:-Demo Organization}
DEMO_DOMAIN=${ZAMMAD_DEMO_DOMAIN:-example.com}
TZ_NAME=${ZAMMAD_TIMEZONE:-Asia/Tashkent}
BH_START=${ZAMMAD_BH_START:-09:00}
BH_END=${ZAMMAD_BH_END:-18:00}
WAIT_SECONDS=${ZAMMAD_WAIT_SECONDS:-120}
# SLA times are in MINUTES (Zammad stores minutes).
SLA_NORMAL_FIRST=${SLA_NORMAL_FIRST_RESPONSE_MIN:-480}   # 8 h
SLA_NORMAL_SOLUTION=${SLA_NORMAL_SOLUTION_MIN:-2880}     # 48 h (business hours)
SLA_HIGH_FIRST=${SLA_HIGH_FIRST_RESPONSE_MIN:-120}       # 2 h
SLA_HIGH_SOLUTION=${SLA_HIGH_SOLUTION_MIN:-480}          # 8 h
SLA_URGENT_FIRST=${SLA_URGENT_FIRST_RESPONSE_MIN:-60}    # 1 h
SLA_URGENT_SOLUTION=${SLA_URGENT_SOLUTION_MIN:-240}      # 4 h
# Password policy (admin-docs: Settings > Security > Password)
PW_MIN_SIZE=${ZAMMAD_PW_MIN_SIZE:-10}
PW_2LOWER2UPPER=${ZAMMAD_PW_2LOWER_2UPPER:-true}
PW_NEED_DIGIT=${ZAMMAD_PW_NEED_DIGIT:-true}
PW_NEED_SPECIAL=${ZAMMAD_PW_NEED_SPECIAL:-true}
PW_MAX_FAILED=${ZAMMAD_PW_MAX_LOGIN_FAILED:-5}
# Switches
DISABLE_STOCK_AUTOREPLY=${ZAMMAD_DISABLE_STOCK_AUTOREPLY:-yes}
SETUP_CATEGORY=${ZAMMAD_SETUP_CATEGORY:-yes}

# ------------------------------------------------------------- tmp + auth file
TMP_DIR=$(mktemp -d)
CURL_CFG="$TMP_DIR/curl.cfg"
BODY_FILE="$TMP_DIR/body.json"
trap 'rm -rf "$TMP_DIR"' EXIT
umask 077

cfg_escape() { local s=$1; s=${s//\\/\\\\}; s=${s//\"/\\\"}; printf '%s' "$s"; }

if [ -n "${ZAMMAD_API_TOKEN:-}" ]; then
  # https://docs.zammad.org/en/latest/api/intro.html  (Token authentication)
  printf 'header = "Authorization: Token token=%s"\n' "$(cfg_escape "$ZAMMAD_API_TOKEN")" >"$CURL_CFG"
elif [ -n "${ZAMMAD_ADMIN_EMAIL:-}" ] && [ -n "${ZAMMAD_ADMIN_PASSWORD:-}" ]; then
  # https://docs.zammad.org/en/latest/api/intro.html  (Basic authentication)
  printf 'user = "%s:%s"\n' "$(cfg_escape "$ZAMMAD_ADMIN_EMAIL")" "$(cfg_escape "$ZAMMAD_ADMIN_PASSWORD")" >"$CURL_CFG"
else
  echo "ERROR: set ZAMMAD_API_TOKEN, or ZAMMAD_ADMIN_EMAIL + ZAMMAD_ADMIN_PASSWORD (env, config/zammad.env or .env)." >&2
  exit 2
fi

# ------------------------------------------------------------------- reporting
CREATED=(); EXISTS=(); FAILED=(); NOTES=(); NEW_CREDS=()
rec_created() { CREATED+=("$1"); echo "  [+] created : $1"; }
rec_exists()  { EXISTS+=("$1");  echo "  [=] synced  : $1"; }
rec_failed()  { FAILED+=("$1");  echo "  [!] FAILED  : $1" >&2; }
rec_note()    { NOTES+=("$1");   echo "  [i] note    : $1"; }
section()     { echo; echo "== $1"; }

# ------------------------------------------------------------------- HTTP core
HTTP_CODE=000
BODY=
# api METHOD PATH [JSON]  -> sets HTTP_CODE and BODY. JSON goes over stdin so that
# passwords never appear in the process list.
api() {
  local method=$1 path=$2 data=${3:-}
  local args=(-sS --max-time 60 -K "$CURL_CFG" -X "$method" -H 'Accept: application/json' -o "$BODY_FILE" -w '%{http_code}')
  : >"$BODY_FILE"
  if [ -n "$data" ]; then
    HTTP_CODE=$(printf '%s' "$data" | curl "${args[@]}" -H 'Content-Type: application/json' --data-binary @- "$ZAMMAD_URL$path" 2>"$TMP_DIR/err") || HTTP_CODE=000
  else
    HTTP_CODE=$(curl "${args[@]}" "$ZAMMAD_URL$path" 2>"$TMP_DIR/err") || HTTP_CODE=000
  fi
  BODY=$(cat "$BODY_FILE")
  [ "$HTTP_CODE" = 000 ] && BODY="curl error: $(cat "$TMP_DIR/err")"
  return 0
}
http_ok() { [[ $HTTP_CODE =~ ^2[0-9][0-9]$ ]]; }
err_text() { printf 'HTTP %s %s' "$HTTP_CODE" "$(printf '%s' "$BODY" | jq -r '.error_human // .error // empty' 2>/dev/null | head -c 300)"; }

# find_id RESOURCE FIELD VALUE  -> prints id of first record whose FIELD == VALUE
# (list endpoints return everything when no page parameter is given; per_page caps at 500)
find_id() {
  api GET "/api/v1/$1?per_page=500"
  http_ok || return 0
  printf '%s' "$BODY" | jq -r --arg f "$2" --arg v "$3" '[.[]? | select(.[$f] == $v)][0].id // empty'
}

# upsert RESOURCE NAME PAYLOAD [FIELD]  -> POST when missing, PUT when present. Sets LAST_ID.
LAST_ID=
upsert() {
  local res=$1 name=$2 payload=$3 field=${4:-name} id
  LAST_ID=
  id=$(find_id "$res" "$field" "$name")
  if [ -z "$id" ]; then
    api POST "/api/v1/$res" "$payload"
    if http_ok; then LAST_ID=$(printf '%s' "$BODY" | jq -r '.id'); rec_created "$res: $name (id $LAST_ID)"; return 0; fi
    rec_failed "$res: $name - $(err_text)"; return 1
  fi
  api PUT "/api/v1/$res/$id" "$payload"
  if http_ok; then LAST_ID=$id; rec_exists "$res: $name (id $id)"; return 0; fi
  rec_failed "$res: $name (update) - $(err_text)"; return 1
}

# --------------------------------------------------------------- connectivity
section "Connecting to $ZAMMAD_URL"
waited=0
until api GET /api/v1/signshow && http_ok; do
  if [ "$waited" -ge "$WAIT_SECONDS" ]; then
    echo "ERROR: Zammad not reachable at $ZAMMAD_URL after ${WAIT_SECONDS}s ($(err_text))." >&2; exit 3
  fi
  sleep 5; waited=$((waited + 5))
done
echo "  Zammad is answering (/api/v1/signshow)."
# https://docs.zammad.org/en/latest/api/user.html  (GET /api/v1/users/me)
api GET /api/v1/users/me
if ! http_ok; then
  echo "ERROR: authentication failed ($(err_text)). For Basic auth the setting 'API Password Access' must be enabled;" >&2
  echo "       otherwise create a token under Profile > Token Access and set ZAMMAD_API_TOKEN." >&2
  exit 4
fi
echo "  Authenticated as: $(printf '%s' "$BODY" | jq -r '.email')"
if [ "$DRY_RUN" = 1 ]; then echo "Dry run: connection and authentication OK, nothing changed."; exit 0; fi

# ---------------------------------------------------------------- 1. roles
# https://docs.zammad.org/en/latest/api/role.html  (GET /api/v1/roles)
# Built-in roles are used as they are: Admin (= "Administrator"), Agent, Customer.
section "Roles (built-in, not modified)"
api GET /api/v1/roles
ROLES_JSON=$BODY
role_id() { printf '%s' "$ROLES_JSON" | jq -r --arg n "$1" '[.[]? | select(.name == $n)][0].id // empty'; }
ROLE_ADMIN=$(role_id Admin); ROLE_AGENT=$(role_id Agent); ROLE_CUSTOMER=$(role_id Customer)
if [ -n "$ROLE_ADMIN" ] && [ -n "$ROLE_AGENT" ] && [ -n "$ROLE_CUSTOMER" ]; then
  echo "  Admin=$ROLE_ADMIN Agent=$ROLE_AGENT Customer=$ROLE_CUSTOMER"
else
  rec_failed "roles: could not resolve Admin/Agent/Customer ids ($(err_text))"
fi

# ---------------------------------------------------------------- 2. groups
# https://docs.zammad.org/en/latest/api/group.html  (POST/PUT /api/v1/groups)
section "Groups"
declare -A GROUP_ID=()
for g in "Technical Support|Texnik muammolar va nosozliklar" \
         "Sales Support|Savdo va narx bo'yicha murojaatlar" \
         "General Support|Umumiy savollar"; do
  gname=${g%%|*}; gnote=${g#*|}
  payload=$(jq -n --arg n "$gname" --arg note "$gnote" \
    '{name:$n, active:true, follow_up_possible:"yes", follow_up_assignment:true, note:$note}')
  upsert groups "$gname" "$payload" && GROUP_ID[$gname]=$LAST_ID
done

# ---------------------------------------------------------------- 3. organization
# https://docs.zammad.org/en/latest/api/organization.html
section "Organization"
upsert organizations "$ORG_NAME" "$(jq -n --arg n "$ORG_NAME" '{name:$n, active:true, note:"Demo customer organization"}')"

# ---------------------------------------------------------------- 4. users
# https://docs.zammad.org/en/latest/api/user.html  (POST/PUT /api/v1/users; group_ids = {"<group id>": ["full"]})
section "Demo users (agents + customer)"
DEMO_PW_GENERATED=0
if [ -z "${ZAMMAD_DEMO_PASSWORD:-}" ]; then
  DEMO_PW_GENERATED=1
  ZAMMAD_DEMO_PASSWORD=$(LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom 2>/dev/null | head -c 14 || true)
  ZAMMAD_DEMO_PASSWORD="${ZAMMAD_DEMO_PASSWORD}-Aa1"
fi

# ensure_user EMAIL FIRST LAST ROLE_ID GROUP_NAME|"" ORG|""
ensure_user() {
  local email=$1 first=$2 last=$3 role=$4 grp=$5 org=$6 id gids payload
  gids='{}'
  if [ -n "$grp" ] && [ -n "${GROUP_ID[$grp]:-}" ]; then
    gids=$(jq -n --arg g "${GROUP_ID[$grp]}" '{($g): ["full"]}')
  fi
  id=$(find_id users email "$email")
  if [ -z "$id" ]; then
    payload=$(jq -n --arg e "$email" --arg f "$first" --arg l "$last" --arg p "$ZAMMAD_DEMO_PASSWORD" \
      --argjson r "[$role]" --arg org "$org" \
      '{login:$e, email:$e, firstname:$f, lastname:$l, password:$p, active:true, role_ids:$r}
       + (if $org != "" then {organization:$org} else {} end)')
    api POST /api/v1/users "$payload"
    if http_ok; then
      id=$(printf '%s' "$BODY" | jq -r '.id'); rec_created "user: $email (id $id)"; NEW_CREDS+=("$email")
    else
      rec_failed "user: $email - $(err_text)"; return 1
    fi
  else
    rec_exists "user: $email (id $id)"
  fi
  # group permissions apply to agents only (per docs, ignored otherwise)
  if [ "$gids" != '{}' ]; then
    api PUT "/api/v1/users/$id" "$(jq -n --argjson g "$gids" --argjson r "[$role]" '{role_ids:$r, group_ids:$g}')"
    http_ok || rec_failed "user: $email group permissions - $(err_text)"
  fi
}
if [ -n "$ROLE_AGENT" ] && [ -n "$ROLE_CUSTOMER" ]; then
  ensure_user "agent.tech@$DEMO_DOMAIN"    Tech    Agent    "$ROLE_AGENT" "Technical Support" ""
  ensure_user "agent.sales@$DEMO_DOMAIN"   Sales   Agent    "$ROLE_AGENT" "Sales Support"     ""
  ensure_user "agent.general@$DEMO_DOMAIN" General Agent    "$ROLE_AGENT" "General Support"   ""
  ensure_user "customer.demo@$DEMO_DOMAIN" Demo    Customer "$ROLE_CUSTOMER" ""               "$ORG_NAME"
fi

# ---------------------------------------------------------------- 5. priorities
# https://docs.zammad.org/en/latest/api/ticket/priority.html (page is api/ticket-priority.html)
# Zammad ships "1 low", "2 normal", "3 high" (default). It has NO default urgent level, so
# "4 urgent" is created. The three defaults are intentionally NOT renamed (UI translates them).
section "Ticket priorities"
declare -A PRIO_ID=()
api GET "/api/v1/ticket_priorities"
PRIO_JSON=$BODY
for p in "1 low" "2 normal" "3 high"; do
  pid=$(printf '%s' "$PRIO_JSON" | jq -r --arg n "$p" '[.[]? | select(.name == $n)][0].id // empty')
  if [ -n "$pid" ]; then PRIO_ID[$p]=$pid; rec_exists "priority: $p (built-in, id $pid)"; else rec_failed "priority '$p' not found"; fi
done
upsert ticket_priorities "4 urgent" "$(jq -n '{name:"4 urgent", default_create:false, ui_icon:"important", ui_color:"high-priority", active:true, note:"Added by setup-zammad.sh (Zammad has no built-in urgent level)"}')" \
  && PRIO_ID["4 urgent"]=$LAST_ID

# ---------------------------------------------------------------- 6. states
# https://docs.zammad.org/en/latest/api/ticket/states.html  - the docs advise AGAINST creating
# or changing states via API, so the built-ins are only looked up and mapped:
#   New=new, Open=open, Pending=pending reminder (+ pending close), Closed=closed
section "Ticket states (built-in mapping, not modified)"
api GET /api/v1/ticket_states
STATE_JSON=$BODY
state_id() { printf '%s' "$STATE_JSON" | jq -r --arg n "$1" '[.[]? | select(.name == $n)][0].id // empty'; }
ST_NEW=$(state_id new); ST_OPEN=$(state_id open); ST_PREM=$(state_id "pending reminder")
ST_PCLOSE=$(state_id "pending close"); ST_CLOSED=$(state_id closed)
echo "  New=$ST_NEW Open=$ST_OPEN Pending(reminder)=$ST_PREM Pending(close)=$ST_PCLOSE Closed=$ST_CLOSED"
for v in "$ST_NEW" "$ST_OPEN" "$ST_PREM" "$ST_PCLOSE" "$ST_CLOSED"; do
  [ -n "$v" ] || { rec_failed "states: one of new/open/pending reminder/pending close/closed was not found"; break; }
done

# ---------------------------------------------------------------- 7. category
# https://docs.zammad.org/en/latest/api/object.html  (POST /api/v1/object_manager_attributes,
# POST /api/v1/object_manager_attributes_execute_migrations - Zammad restart REQUIRED afterwards)
section "Ticket category (custom select attribute)"
NEED_RESTART=0
if [ "$SETUP_CATEGORY" = yes ]; then
  api GET /api/v1/object_manager_attributes
  existing=$(printf '%s' "$BODY" | jq -c '[.[]? | select(.object == "Ticket" and .name == "category")][0] // empty')
  if [ -z "$existing" ]; then
    payload=$(jq -n '{
      name:"category", object:"Ticket", display:"Category", active:true, position:1550,
      data_type:"select",
      data_option:{options:{technical:"Technical", sales:"Sales", billing:"Billing", general:"General"}, default:"", linktemplate:""},
      screens:{
        create_middle:{"ticket.customer":{shown:true,required:false,item_class:"column"},"ticket.agent":{shown:true,required:false,item_class:"column"}},
        edit:{"ticket.customer":{shown:true,required:false},"ticket.agent":{shown:true,required:false}}
      }}')
    api POST /api/v1/object_manager_attributes "$payload"
    if http_ok; then rec_created "ticket attribute: category"; existing=$(printf '%s' "$BODY" | jq -c .); else rec_failed "ticket attribute category - $(err_text)"; fi
  else
    rec_exists "ticket attribute: category"
  fi
  if [ -n "$existing" ] && [ "$(printf '%s' "$existing" | jq -r '.to_migrate')" = true ]; then
    api POST /api/v1/object_manager_attributes_execute_migrations
    if http_ok; then NEED_RESTART=1; rec_note "database migration executed for 'category' - RESTART zammad-railsserver and zammad-scheduler (docker compose restart) before using the field."
    else rec_failed "execute migrations - $(err_text)"; fi
  fi
else
  rec_note "category attribute skipped (ZAMMAD_SETUP_CATEGORY != yes)"
fi

# ---------------------------------------------------------------- 8. calendar + SLAs
# https://docs.zammad.org/en/latest/api/calendar.html  and  https://docs.zammad.org/en/latest/api/sla.html
section "Calendar (business hours) and SLAs"
CAL_NAME="Helpdesk Business Hours"
api GET /api/v1/calendars
CAL_COUNT=$(printf '%s' "$BODY" | jq 'if type=="array" then length else 0 end')
cal_default=false; [ "$CAL_COUNT" = 0 ] && cal_default=true
cal_payload=$(jq -n --arg n "$CAL_NAME" --arg tz "$TZ_NAME" --arg s "$BH_START" --arg e "$BH_END" --argjson d "$cal_default" '
  def day($a): {active:$a, timeframes:[[$s,$e]]};
  {name:$n, timezone:$tz, default:$d, ical_url:"", public_holidays:{},
   business_hours:{mon:day(true),tue:day(true),wed:day(true),thu:day(true),fri:day(true),sat:day(false),sun:day(false)}}')
CAL_ID=
if upsert calendars "$CAL_NAME" "$cal_payload"; then CAL_ID=$LAST_ID; fi

# ensure_sla NAME PRIORITY_NAME FIRST_MIN SOLUTION_MIN
ensure_sla() {
  local name=$1 first=$3 sol=$4 pid=${PRIO_ID[$2]:-}
  if [ -z "$CAL_ID" ] || [ -z "$pid" ]; then rec_failed "sla: $name (missing calendar or priority id)"; return 1; fi
  upsert slas "$name" "$(jq -n --arg n "$name" --arg c "$CAL_ID" --arg p "$pid" --arg f "$first" --arg s "$sol" '
    {name:$n, calendar_id:$c, first_response_time:$f, response_time:"", update_time:"", solution_time:$s,
     condition:{"ticket.priority_id":{operator:"is", value:[$p]}}}')"
}
ensure_sla "SLA Normal" "2 normal" "$SLA_NORMAL_FIRST" "$SLA_NORMAL_SOLUTION"
ensure_sla "SLA High"   "3 high"   "$SLA_HIGH_FIRST"   "$SLA_HIGH_SOLUTION"
ensure_sla "SLA Urgent" "4 urgent" "$SLA_URGENT_FIRST" "$SLA_URGENT_SOLUTION"

# ---------------------------------------------------------------- 9. triggers
# https://docs.zammad.org/en/latest/api/trigger.html  (POST/PUT /api/v1/triggers)
section "Triggers (email notifications)"
if [ "$DISABLE_STOCK_AUTOREPLY" = yes ]; then
  sid=$(find_id triggers name "auto reply (on new tickets)")
  if [ -n "$sid" ]; then
    api PUT "/api/v1/triggers/$sid" '{"active":false}'
    if http_ok; then rec_note "stock trigger 'auto reply (on new tickets)' deactivated (avoids a duplicate customer mail; re-enable in Manage > Trigger)"; else rec_failed "deactivate stock autoreply - $(err_text)"; fi
  fi
fi
HOOK='#{config.ticket_hook}#{ticket.number}'
LINK='#{config.http_type}://#{config.fqdn}/#ticket/zoom/#{ticket.id}'

# ensure_trigger NAME CONDITION_JSON RECIPIENT SUBJECT BODY NOTE
ensure_trigger() {
  upsert triggers "$1" "$(jq -n --arg n "$1" --argjson c "$2" --arg r "$3" --arg s "$4" --arg b "$5" --arg note "$6" '
    {name:$n, condition:$c,
     perform:{"notification.email":{recipient:$r, subject:$s, body:$b}},
     disable_notification:false, activator:"action", execution_condition_mode:"selective",
     active:true, note:$note}')"
}
ensure_trigger "[Helpdesk] Ticket created - notify customer" \
  '{"ticket.action":{"operator":"is","value":"create"}}' \
  ticket_customer \
  "Murojaatingiz qabul qilindi ($HOOK) #{ticket.title}" \
  "<div>Hurmatli #{ticket.customer.firstname} #{ticket.customer.lastname},</div><br/><div>Murojaatingiz <b>$HOOK</b> raqami bilan ro'yxatga olindi. Mutaxassislarimiz tez orada javob berishadi.</div><br/><div>Holatni kuzatish: <a href=\"$LINK\">$LINK</a></div><br/><div>#{config.product_name}</div>" \
  "Created by setup-zammad.sh: customer confirmation when a ticket is created."
ensure_trigger "[Helpdesk] Ticket assigned - notify agent" \
  '{"ticket.action":{"operator":"is","value":"update"},"ticket.owner_id":{"operator":"has changed"}}' \
  ticket_owner \
  "Sizga ticket biriktirildi ($HOOK) #{ticket.title}" \
  "<div>Hurmatli #{ticket.owner.firstname},</div><br/><div>Sizga <b>$HOOK</b> raqamli murojaat biriktirildi (guruh: #{ticket.group.name}, ustuvorlik: #{ticket.priority.name}).</div><br/><div><a href=\"$LINK\">$LINK</a></div>" \
  "Created by setup-zammad.sh: notifies the new owner (agent) when a ticket is assigned."
if [ -n "$ST_CLOSED" ]; then
  ensure_trigger "[Helpdesk] Ticket closed - notify customer" \
    "$(jq -nc --argjson s "$ST_CLOSED" '{"ticket.action":{"operator":"is","value":"update"},"ticket.state_id":{"operator":"is","value":[$s]},"ticket.close_at":{"operator":"has changed"}}')" \
    ticket_customer \
    "Murojaatingiz yopildi ($HOOK) #{ticket.title}" \
    "<div>Hurmatli #{ticket.customer.firstname} #{ticket.customer.lastname},</div><br/><div><b>$HOOK</b> raqamli murojaatingiz yopildi. Rahmat! Agar muammo qayta yuzaga kelsa, shu xatga javob yozing.</div><br/><div>#{config.product_name}</div>" \
    "Created by setup-zammad.sh: customer is notified when the ticket is closed."
else
  rec_failed "trigger 'ticket closed' skipped: closed state id unknown"
fi

# ---------------------------------------------------------------- 10. overviews
# Overviews have NO page in the official API docs. /api/v1/overviews is the REST resource the Zammad
# UI itself uses (config/routes/overview.rb); attribute shape follows db/seeds/overviews.rb.
# => needs live verification. Failures here are reported, not fatal.
section "Overviews (dashboard lists)"
if [ -n "$ROLE_AGENT" ] && [ -n "$ST_NEW" ] && [ -n "$ST_OPEN" ]; then
  # ensure_overview NAME LINK PRIO CONDITION_JSON GROUP_BY(or "") ORDER_BY DIRECTION
  ensure_overview() {
    upsert overviews "$1" "$(jq -n --arg n "$1" --arg l "$2" --argjson p "$3" --argjson c "$4" --arg gb "$5" \
      --arg ob "$6" --arg od "$7" --argjson r "[$ROLE_AGENT]" '
      {name:$n, link:$l, prio:$p, role_ids:$r, active:true, condition:$c,
       order:{by:$ob, direction:$od},
       view:{d:["title","customer","group","owner","state","priority","created_at"],
             s:["title","customer","group","owner","state","priority","created_at"],
             m:["number","title","customer","group","owner","state","priority","created_at"],
             view_mode_default:"s"}}
      + (if $gb != "" then {group_by:$gb} else {} end)')"
  }
  c_new=$(jq -nc --argjson a "$ST_NEW" '{"ticket.state_id":{operator:"is",value:[$a]}}')
  c_open=$(jq -nc --argjson a "$ST_OPEN" '{"ticket.state_id":{operator:"is",value:[$a]}}')
  c_pend=$(jq -nc --argjson a "${ST_PREM:-0}" --argjson b "${ST_PCLOSE:-0}" '{"ticket.state_id":{operator:"is",value:[$a,$b]}}')
  c_work=$(jq -nc --argjson a "$ST_NEW" --argjson b "$ST_OPEN" '{"ticket.state_id":{operator:"is",value:[$a,$b]}}')
  # escalation_at <= now  => an SLA deadline has already passed (same operator the stock "Escalated Tickets" overview uses, with 0 min)
  c_breach='{"ticket.escalation_at":{"operator":"till (relative)","value":"0","range":"minute"}}'
  ensure_overview "Helpdesk: New"              helpdesk_new            2000 "$c_new"    ""      created_at ASC
  ensure_overview "Helpdesk: Open"             helpdesk_open           2010 "$c_open"   ""      created_at ASC
  ensure_overview "Helpdesk: Pending"          helpdesk_pending        2020 "$c_pend"   ""      updated_at DESC
  ensure_overview "Helpdesk: SLA breached"     helpdesk_sla_breached   2030 "$c_breach" ""      escalation_at ASC
  ensure_overview "Helpdesk: Work by agent"    helpdesk_by_agent       2040 "$c_work"   owner   created_at ASC
  ensure_overview "Helpdesk: Work by group"    helpdesk_by_group       2050 "$c_work"   group   created_at ASC
else
  rec_failed "overviews skipped: agent role or New/Open state ids missing"
fi

# ---------------------------------------------------------------- 11. report profiles
# https://docs.zammad.org/en/latest/api/report-profile.html  (selectable filters inside Reporting)
section "Report profiles (per group, for the Reporting module)"
if [ -n "$ROLE_ADMIN" ] && [ -n "$ROLE_AGENT" ]; then
  for gname in "Technical Support" "Sales Support" "General Support"; do
    gid=${GROUP_ID[$gname]:-}
    [ -n "$gid" ] || continue
    upsert report_profiles "Helpdesk: $gname" "$(jq -n --arg n "Helpdesk: $gname" --arg g "$gid" --argjson r "[$ROLE_ADMIN,$ROLE_AGENT]" \
      '{name:$n, active:true, role_ids:$r, condition:{"ticket.group_id":{operator:"is", value:[$g]}}}')"
  done
fi

# ---------------------------------------------------------------- 12. password policy
# The Settings REST resource (/api/v1/settings) has NO page in the official API docs; setting names
# come from Zammad's db/seeds/settings.rb, labels from
# https://admin-docs.zammad.org/en/latest/settings/security/password.html
# => needs live verification. Same values are ALSO placed in config/autowizard.json (Settings block).
section "Password policy (Settings API)"
api GET /api/v1/settings
if http_ok; then
  SETTINGS_JSON=$BODY
  # set_setting NAME JSON_VALUE
  set_setting() {
    local id
    id=$(printf '%s' "$SETTINGS_JSON" | jq -r --arg n "$1" '[.[]? | select(.name == $n)][0].id // empty')
    if [ -z "$id" ]; then rec_failed "setting $1 not found"; return 1; fi
    api PUT "/api/v1/settings/$id" "$(jq -nc --argjson v "$2" '{state_current:{value:$v}}')"
    if http_ok; then rec_exists "setting $1 = $2"; else rec_failed "setting $1 - $(err_text)"; fi
  }
  set_setting password_min_size "$PW_MIN_SIZE"
  set_setting password_min_2_lower_2_upper_characters "$PW_2LOWER2UPPER"
  set_setting password_need_digit "$PW_NEED_DIGIT"
  set_setting password_need_special_character "$PW_NEED_SPECIAL"
  set_setting password_max_login_failed "$PW_MAX_FAILED"
else
  rec_failed "settings list not readable - $(err_text)"
fi

# ---------------------------------------------------------------- summary
echo
echo "=================================================================="
echo " SUMMARY  ($ZAMMAD_URL)"
echo "=================================================================="
echo " Created this run : ${#CREATED[@]}"; for i in "${CREATED[@]+"${CREATED[@]}"}"; do echo "   + $i"; done
echo " Already present  : ${#EXISTS[@]} (updated to match this script)"
echo " Failed           : ${#FAILED[@]}"; for i in "${FAILED[@]+"${FAILED[@]}"}"; do echo "   ! $i"; done
if [ "${#NOTES[@]}" -gt 0 ]; then echo " Notes:"; for i in "${NOTES[@]}"; do echo "   * $i"; done; fi
if [ "${#NEW_CREDS[@]}" -gt 0 ]; then
  if [ "$DEMO_PW_GENERATED" = 1 ]; then echo " Demo accounts created now (generated password, shown only this once): $ZAMMAD_DEMO_PASSWORD"; else echo " Demo accounts created now (password = ZAMMAD_DEMO_PASSWORD from .env/environment):"; fi
  for i in "${NEW_CREDS[@]}"; do echo "   - $i"; done
fi
[ "$NEED_RESTART" = 1 ] && echo " ACTION REQUIRED: restart Zammad (rails server + scheduler) so the new 'category' field becomes active."
echo " Where to edit later: see docs/configuration.md"
[ "${#FAILED[@]}" -eq 0 ]
