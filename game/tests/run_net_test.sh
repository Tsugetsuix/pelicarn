#!/usr/bin/env bash
# Runs the co-op test: one host and N clients (default 1) as separate headless
# Godot processes on this machine, then prints every output.
#   tests/run_net_test.sh [clients] [port]
# Set GODOT to the Godot binary (default: godot on PATH).
set -u
CLIENTS="${1:-1}"
PORT="${2:-24600}"
GODOT="${GODOT:-godot}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
BASE="${NET_TEST_DATA:-/tmp/pelicarn-net-test}"
LOGS="$BASE/logs"
mkdir -p "$LOGS"
rm -f "$LOGS"/*.log
run() { # name, args...
	local name="$1"; shift
	mkdir -p "$BASE/$name"
	rm -f "$BASE/$name/godot/app_userdata/Pelicarn/"*.json
	XDG_DATA_HOME="$BASE/$name" timeout 300 "$GODOT" --headless --path "$HERE" --script res://tests/net_test.gd -- "$@" > "$LOGS/$name.log" 2>&1
}
run host role=host clients="$CLIENTS" port="$PORT" &
PIDS=($!)
sleep 2
for i in $(seq 1 "$CLIENTS"); do
	run "client$i" role=client index="$i" clients="$CLIENTS" port="$PORT" &
	PIDS+=($!)
done
STATUS=0
for pid in "${PIDS[@]}"; do
	wait "$pid" || STATUS=1
done
TOTAL=0
for f in "$LOGS/host.log" $(ls "$LOGS"/client*.log 2>/dev/null); do
	echo "===== $(basename "$f" .log) ====="
	grep -vE "^(Godot Engine|$)" "$f"
	N=$(grep -E "^FAILURES " "$f" | tail -1 | awk '{print $2}')
	if [ -z "$N" ]; then N=1; echo "(no FAILURES line: crashed or timed out)"; fi
	TOTAL=$((TOTAL + N))
done
echo "===== TOTAL FAILURES $TOTAL ====="
[ "$TOTAL" -eq 0 ] && [ "$STATUS" -eq 0 ]
