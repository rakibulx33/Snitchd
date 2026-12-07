#!/usr/bin/env bash
# M5 web dashboard tests: auth key, Host check, token secrecy, settings validation, and live/history/kill APIs.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FX="$ROOT/tests/fixtures"

pass=0
fail=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL %s\n  expected: %s\n  actual:   %s\n' "$name" "$expected" "$actual"
  fi
}

assert_has() {
  local name="$1" haystack="$2" needle="$3"
  case "$haystack" in
    *"$needle"*) pass=$((pass + 1)) ;;
    *)
      fail=$((fail + 1))
      printf 'FAIL %s\n  expected substring: %s\n  actual:\n%s\n' "$name" "$needle" "$haystack"
      ;;
  esac
}

assert_not_has() {
  local name="$1" haystack="$2" needle="$3"
  case "$haystack" in
    *"$needle"*)
      fail=$((fail + 1))
      printf 'FAIL %s\n  unexpected substring found: %s\n' "$name" "$needle"
      ;;
    *) pass=$((pass + 1)) ;;
  esac
}

TMP_TEST="$(mktemp -d)"
WEB_PID=""
cleanup() {
  if [ -n "$WEB_PID" ] && kill -0 "$WEB_PID" 2>/dev/null; then
    kill -TERM "$WEB_PID" 2>/dev/null || true
    wait "$WEB_PID" 2>/dev/null || true
  fi
  rm -rf "$TMP_TEST"
}
trap cleanup EXIT

# Prepare state CSVs
STATE_TMP="$TMP_TEST/state"
mkdir -p "$STATE_TMP/cooldown"
cat > "$STATE_TMP/memory.csv" <<'EOF'
timestamp,total_kb,used_kb,avail_kb,avail_pct,swap_used_kb,swap_used_pct,top_pid,top_comm,top_rss_kb
2026-12-07T10:00:00,1000000,400000,600000,60.0,100000,20.0,100,chrome,512000
EOF
cat > "$STATE_TMP/cpu.csv" <<'EOF'
timestamp,cpu_pct,load1,load5,load15,ctxt_per_sec,top_pid,top_comm,top_cpu_pct
2026-12-07T10:00:00,25.5,0.84,0.71,0.66,1200,100,chrome,12.0
EOF
cat > "$STATE_TMP/procs.csv" <<'EOF'
timestamp,total,running,sleeping,disk_wait,stopped,zombie
2026-12-07T10:00:00,4,1,3,0,0,0
EOF
cat > "$STATE_TMP/events.csv" <<'EOF'
timestamp,rule,severity,pid,comm,detail,notified
2026-12-07T10:00:00,cpu_high,medium,-,system,CPU 95% > 90%,1
EOF

# Start real server with real bin/snitchd on basic fixture
LOG1="$TMP_TEST/web1.log"
SNITCHD_PROC="$FX/basic" \
SNITCHD_STATE="$STATE_TMP" \
SNITCHD_DRY_RUN=1 \
SNITCHD_WEB_NO_BROWSER=1 \
python3 "$ROOT/lib/web.py" --port 0 --no-browser --secs 0.01 > "$LOG1" 2>&1 &
WEB_PID=$!

URL1=""
for _ in $(seq 1 40); do
  if grep -q 'http://127.0.0.1:' "$LOG1" 2>/dev/null; then
    URL1=$(awk '/http:\/\/127\.0\.0\.1:/ { print $NF; exit }' "$LOG1")
    break
  fi
  sleep 0.1
done

assert_has "web server prints localhost URL" "$URL1" "http://127.0.0.1:"
assert_has "web server URL includes random key" "$URL1" "?key="

# Run security and functional HTTP checks using Python urllib (no extra tools required)
PY_TEST_OUT=$(python3 - "$URL1" "$ROOT/lib/web.html" <<'PYEOF'
import json, sys, urllib.error, urllib.parse, urllib.request

url = sys.argv[1]
html_path = sys.argv[2]
parsed = urllib.parse.urlparse(url)
base = f"{parsed.scheme}://{parsed.netloc}"
key = urllib.parse.parse_qs(parsed.query)["key"][0]

def req(path, headers=None, method="GET", body=None):
    r = urllib.request.Request(base + path, method=method, data=body)
    for k, v in (headers or {}).items():
        r.add_header(k, v)
    try:
        with urllib.request.urlopen(r, timeout=5) as resp:
            return resp.status, resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", errors="replace")

# 1. Index page with key
st, body = req(f"/?key={key}")
print(f"index_status={st}")
print(f"index_has_title={'SNITCHD' in body}")
print("index_has_brand_logo=" + str('id="brandLogo"' in body))
# both images (favicon and logo) must really decode to SVG, not only exist as text
import base64, re, xml.dom.minidom
icons = re.findall(r'"data:image/svg\+xml;base64,([^"]*)"', body)
try:
    ok = len(icons) == 2 and all(xml.dom.minidom.parseString(base64.b64decode(i, validate=True)) for i in icons)
except Exception:
    ok = False
print(f"index_images_decode={ok}")

# 2. Live API with key header
st, body = req("/api/live", headers={"X-Snitchd-Key": key})
live = json.loads(body)
print(f"live_status={st}")
print(f"live_avail={live.get('mem', {}).get('avail_pct')}")

# 3. Missing key refused (403)
st, _ = req("/api/live")
print(f"nokey_status={st}")

# 4. Wrong key refused (403)
st, _ = req("/api/live", headers={"X-Snitchd-Key": "wrong-key"})
print(f"badkey_status={st}")

# 5. Wrong Host header refused (403)
st, _ = req("/api/live", headers={"X-Snitchd-Key": key, "Host": "evil.example.com:8080"})
print(f"badhost_status={st}")

# 6. localhost:<port> Host header accepted (200)
port = parsed.port
st, _ = req("/api/control", headers={"X-Snitchd-Key": key, "Host": f"localhost:{port}"})
print(f"localhost_status={st}")

# 7. History API returns CSV data
st, body = req("/api/history", headers={"X-Snitchd-Key": key})
hist = json.loads(body)
print(f"hist_status={st}")
print(f"hist_mem_len={len(hist.get('memory', []))}")
print(f"hist_ev_rule={hist.get('events', [{}])[0].get('rule')}")

# 8. Tree API
st, body = req("/api/tree", headers={"X-Snitchd-Key": key})
tree = json.loads(body)
print(f"tree_status={st}")
print(f"tree_has_systemd={'systemd' in tree.get('tree', '')}")

# 9. Kill PID 1 refused via snitchd kill
st, body = req("/api/kill", method="POST", headers={"X-Snitchd-Key": key, "Content-Type": "application/json"}, body=b'{"pid":"1"}')
kres = json.loads(body)
print(f"kill1_ok={kres.get('ok')}")
print(f"kill1_msg={'refusing to kill pid 1' in kres.get('message', '')}")

# 10. Report dry-run via control API
st, body = req("/api/control/report", method="POST", headers={"X-Snitchd-Key": key, "Content-Type": "application/json"}, body=b'{"dry_run":true}')
rres = json.loads(body)
print(f"report_status={st}")
print(f"report_ok={rres.get('ok')}")

# 11. web.html never uses innerHTML on untrusted text
with open(html_path, "r", encoding="utf-8") as fh:
    html_src = fh.read()
print(f"no_innerhtml={'innerHTML' not in html_src}")
print(f"has_midnight_theme={'--bg:#070711' in html_src or '--bg: #070711' in html_src}")
print(f"has_sidebar={'class=\"sidebar\"' in html_src}")
print(f"has_cpu_process_art={'class=\"hero-art\"' in html_src and 'cpu-chip-visual' in html_src}")
print(f"sidebar_tabs_sync={'x.dataset.tab === activeTab' in html_src}")
PYEOF
)

assert_has "GET / returns 200" "$PY_TEST_OUT" "index_status=200"
assert_has "GET / renders SNITCHD UI" "$PY_TEST_OUT" "index_has_title=True"
assert_has "GET / renders official SNITCHD logo" "$PY_TEST_OUT" "index_has_brand_logo=True"
assert_has "GET / logo and favicon decode as images" "$PY_TEST_OUT" "index_images_decode=True"
assert_has "GET /api/live returns 200" "$PY_TEST_OUT" "live_status=200"
assert_has "GET /api/live returns fixture avail_pct" "$PY_TEST_OUT" "live_avail=60.0"
assert_has "GET /api/live without key returns 403" "$PY_TEST_OUT" "nokey_status=403"
assert_has "GET /api/live with bad key returns 403" "$PY_TEST_OUT" "badkey_status=403"
assert_has "GET /api/live with bad Host returns 403" "$PY_TEST_OUT" "badhost_status=403"
assert_has "GET /api/control accepts localhost Host" "$PY_TEST_OUT" "localhost_status=200"
assert_has "GET /api/history returns 200" "$PY_TEST_OUT" "hist_status=200"
assert_has "GET /api/history returns memory row" "$PY_TEST_OUT" "hist_mem_len=1"
assert_has "GET /api/history returns event row" "$PY_TEST_OUT" "hist_ev_rule=cpu_high"
assert_has "GET /api/tree returns 200" "$PY_TEST_OUT" "tree_status=200"
assert_has "GET /api/tree contains systemd" "$PY_TEST_OUT" "tree_has_systemd=True"
assert_has "POST /api/kill PID 1 refused" "$PY_TEST_OUT" "kill1_ok=False"
assert_has "POST /api/kill PID 1 explains why" "$PY_TEST_OUT" "kill1_msg=True"
assert_has "POST /api/control/report dry-run succeeds" "$PY_TEST_OUT" "report_ok=True"
assert_has "web.html avoids innerHTML" "$PY_TEST_OUT" "no_innerhtml=True"
assert_has "web.html uses Midnight Purple palette" "$PY_TEST_OUT" "has_midnight_theme=True"
assert_has "web.html renders navigation sidebar" "$PY_TEST_OUT" "has_sidebar=True"
assert_has "web.html renders CPU process artwork" "$PY_TEST_OUT" "has_cpu_process_art=True"
assert_has "sidebar and main tabs share active state" "$PY_TEST_OUT" "sidebar_tabs_sync=True"

kill -TERM "$WEB_PID" 2>/dev/null || true
wait "$WEB_PID" 2>/dev/null || true
WEB_PID=""

# --- Test 2: Real snitchd config get/set + token secrecy + bad setting refusal ---
CONF_FILE="$TMP_TEST/snitchd.conf"
cat > "$CONF_FILE" <<'EOF'
CPU_MAX_PCT=90
TELEGRAM_BOT_TOKEN="123456:SUPER_SECRET_TOKEN_XYZ"
TELEGRAM_CHAT_ID="12345"
EOF
chmod 600 "$CONF_FILE"

LOG2="$TMP_TEST/web2.log"
SNITCHD_PROC="$FX/basic" \
SNITCHD_STATE="$STATE_TMP" \
SNITCHD_CONFIG="$CONF_FILE" \
SNITCHD_WEB_NO_BROWSER=1 \
python3 "$ROOT/lib/web.py" --port 0 --no-browser --secs 0.01 > "$LOG2" 2>&1 &
WEB_PID=$!

URL2=""
for _ in $(seq 1 40); do
  if grep -q 'http://127.0.0.1:' "$LOG2" 2>/dev/null; then
    URL2=$(awk '/http:\/\/127\.0\.0\.1:/ { print $NF; exit }' "$LOG2")
    break
  fi
  sleep 0.1
done

PY_SET_OUT=$(python3 - "$URL2" "$CONF_FILE" <<'PYEOF'
import json, sys, urllib.error, urllib.parse, urllib.request

url, conf_path = sys.argv[1], sys.argv[2]
parsed = urllib.parse.urlparse(url)
base = f"{parsed.scheme}://{parsed.netloc}"
key = urllib.parse.parse_qs(parsed.query)["key"][0]

def req(path, method="GET", body=None):
    r = urllib.request.Request(base + path, method=method, data=body)
    r.add_header("X-Snitchd-Key", key)
    if body is not None:
        r.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(r, timeout=5) as resp:
            return resp.status, resp.read().decode("utf-8", errors="replace")
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode("utf-8", errors="replace")

st, body = req("/api/settings")
data = json.loads(body)
print(f"settings_status={st}")
print(f"settings_supported={data.get('supported')}")
print(f"token_set={data.get('token_set')}")
print(f"token_leaked={'SUPER_SECRET_TOKEN_XYZ' in body}")

with open(conf_path, "r", encoding="utf-8") as fh:
    before = fh.read()

st_bad, body_bad = req("/api/settings", method="POST", body=json.dumps({"key": "CPU_MAX_PCT", "value": "not_a_number"}).encode())
with open(conf_path, "r", encoding="utf-8") as fh:
    after_bad = fh.read()
print(f"bad_set_status={st_bad}")
print(f"conf_unchanged_on_bad={before == after_bad}")

st_unk, _ = req("/api/settings", method="POST", body=json.dumps({"key": "EVIL_KEY", "value": "1"}).encode())
print(f"unknown_key_status={st_unk}")

st_ok, _ = req("/api/settings", method="POST", body=json.dumps({"key": "CPU_MAX_PCT", "value": "85"}).encode())
with open(conf_path, "r", encoding="utf-8") as fh:
    after_ok = fh.read()
print(f"good_set_status={st_ok}")
print(f"good_set_saved={'CPU_MAX_PCT=\"85\"' in after_ok or 'CPU_MAX_PCT=85' in after_ok}")
PYEOF
)

assert_has "GET /api/settings returns 200" "$PY_SET_OUT" "settings_status=200"
assert_has "GET /api/settings marks supported" "$PY_SET_OUT" "settings_supported=True"
assert_has "GET /api/settings reports token_set=True" "$PY_SET_OUT" "token_set=True"
assert_has "GET /api/settings never leaks token" "$PY_SET_OUT" "token_leaked=False"
assert_has "POST /api/settings refuses bad value (400)" "$PY_SET_OUT" "bad_set_status=400"
assert_has "POST /api/settings leaves config unchanged on bad value" "$PY_SET_OUT" "conf_unchanged_on_bad=True"
assert_has "POST /api/settings refuses unknown key (400)" "$PY_SET_OUT" "unknown_key_status=400"
assert_has "POST /api/settings saves valid value (200)" "$PY_SET_OUT" "good_set_status=200"
assert_has "POST /api/settings writes CPU_MAX_PCT=85" "$PY_SET_OUT" "good_set_saved=True"

printf 'web tests: %d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
