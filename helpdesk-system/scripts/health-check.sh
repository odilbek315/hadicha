#!/usr/bin/env bash
# Zammad helpdesk holatini tekshirish. Ishlatish: bash scripts/health-check.sh
# Chiqish kodi: 0 = hammasi yaxshi, 1 = kamida bitta tekshiruv muvaffaqiyatsiz.
set -u
cd "$(dirname "$0")/.." || exit 1

PROJECT="${COMPOSE_PROJECT_NAME:-helpdesk}"
PORT="${NGINX_EXPOSE_PORT:-}"
if [ -z "$PORT" ] && [ -f .env ]; then PORT=$(grep -E '^NGINX_EXPOSE_PORT=' .env | cut -d= -f2); fi
PORT="${PORT:-8080}"
DC="docker compose -p $PROJECT"
FAIL=0
ok()   { echo "[OK]   $*"; }
bad()  { echo "[FAIL] $*"; FAIL=1; }

# 1) Konteynerlar holati
echo "== Konteynerlar =="
for svc in $($DC config --services); do
  cid=$($DC ps -a -q "$svc" 2>/dev/null | head -1)
  if [ -z "$cid" ]; then bad "$svc: konteyner yo'q"; continue; fi
  state=$(docker inspect -f '{{.State.Status}}' "$cid")
  health=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$cid")
  exitc=$(docker inspect -f '{{.State.ExitCode}}' "$cid")
  if [ "$svc" = "zammad-init" ]; then
    if [ "$state" = "exited" ] && [ "$exitc" = "0" ]; then ok "$svc: exited(0) (bir martalik, normal)"; else bad "$svc: $state exit=$exitc"; fi
  elif [ "$state" = "running" ] && { [ "$health" = "healthy" ] || [ "$health" = "none" ]; }; then
    ok "$svc: running health=$health"
  else
    bad "$svc: state=$state health=$health"
  fi
done

# 2) Web HTTP 200
echo "== Web =="
code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 15 "http://127.0.0.1:$PORT/")
if [ "$code" = "200" ]; then ok "HTTP 200 http://127.0.0.1:$PORT/"; else bad "HTTP $code http://127.0.0.1:$PORT/"; fi

# 3) Elasticsearch klaster holati
echo "== Elasticsearch =="
es=$($DC exec -T zammad-elasticsearch curl -sf http://127.0.0.1:9200/_cluster/health 2>/dev/null)
st=$(echo "$es" | sed -n 's/.*"status":"\([a-z]*\)".*/\1/p')
if [ "$st" = "green" ] || [ "$st" = "yellow" ]; then ok "cluster status=$st"; else bad "cluster status='${st:-unknown}'"; fi

# 4) Redis
echo "== Redis =="
r=$($DC exec -T zammad-redis redis-cli ping 2>/dev/null | tr -d '\r')
if [ "$r" = "PONG" ]; then ok "redis PING -> PONG"; else bad "redis ping: '$r'"; fi

# 5) PostgreSQL
echo "== PostgreSQL =="
if $DC exec -T zammad-postgresql sh -c 'pg_isready -h 127.0.0.1 -q && PGPASSWORD="$ZAMMAD_DB_PASS" psql -h 127.0.0.1 -U "$ZAMMAD_DB_USER" -d "$ZAMMAD_DB" -tAc "SELECT 1"' >/dev/null 2>&1; then
  ok "postgres tayyor, zammad roli ulana oladi"
else
  bad "postgres tayyor emas"
fi

# 6) Hostga ochilgan portlar: faqat nginx
echo "== Ochiq portlar =="
published=$(docker ps --filter "label=com.docker.compose.project=$PROJECT" --format '{{.Names}} {{.Ports}}' | grep -E '0\.0\.0\.0:|127\.0\.0\.1:|\[::\]:' || true)
echo "${published:-<none>}"
leak=$(echo "$published" | grep -Ei 'postgres|redis|elasticsearch|memcached|railsserver|websocket|scheduler' || true)
if [ -z "$leak" ]; then ok "PG/Redis/ES/memcached hostga ochilmagan"; else bad "ochiq port topildi: $leak"; fi
for p in 5432 6379 9200 11211; do
  if (exec 3<>/dev/tcp/127.0.0.1/$p) 2>/dev/null; then echo "[WARN] 127.0.0.1:$p ochiq (boshqa host servisi bo'lishi mumkin; helpdesk konteyneri emas, yuqoridagi docker tekshiruvi asosiy)"; else ok "127.0.0.1:$p yopiq"; fi
done

echo
if [ "$FAIL" = "0" ]; then echo "NATIJA: HAMMASI YAXSHI"; else echo "NATIJA: MUAMMOLAR BOR"; fi
exit $FAIL
