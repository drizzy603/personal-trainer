#!/bin/bash
# The web gate (tests/README.md, The gates): the whole web suite in its five modes (classic, STORE=shadow,
# FP_SHELL_INERT=1, both together, FP_SHELL_INERT=60) and in UTC, two runs at a time, then golden (tests/golden/check.sh);
# then gate-read.py compares the modes spec by spec (the five: the same cases with the same results; UTC: the same
# counts) and the tree at the end with the tree at the start (an edit while it runs voids the gate).
#
#   tests/tools/web-gate.sh
#   GATE_OUT=<dir>    the output folder (default ~/Library/Caches/FPKit/<checkout>/gates/web)
#
# No lock (no simulator); the Mac is kept awake. Last line WEB GATE PASS on <sha> (exit 0: golden passed and the modes
# agree) or WEB GATE FAIL on <sha> (exit 1).
set -u
cd "$(dirname "$0")/../.." || exit 2
. tests/tools/gate-lib.sh

gate_init web
rm -f "$GATE_OUT"/web-*.log "$GATE_OUT"/web-*.rc "$GATE_OUT/golden.log" "$GATE_OUT/tree-start.txt" "$GATE_OUT/tree-end.txt"
SHA=$(git rev-parse --short HEAD)
gate_log "web gate on $SHA ($(git status --porcelain --untracked-files=no | wc -l | tr -d ' ') changed), page $(cat build.txt)"
gate_awake
gate_read_back tests/node_modules

tree_state() { git rev-parse HEAD; git status --porcelain --untracked-files=no; }
tree_state > "$GATE_OUT/tree-start.txt"

# run_mode <mode> [VAR=value...]: the whole suite in that mode, its exit code beside its log.
run_mode() {
  local mode="$1" t0=$SECONDS r log
  shift
  log="$GATE_OUT/web-$mode.log"
  env -u STORE -u FP_SHELL_INERT -u SHARD "$@" ./tests/run.sh > "$log" 2>&1
  r=$?
  echo "$r" > "$GATE_OUT/web-$mode.rc"
  gate_log "$mode: exit $r in $(( (SECONDS - t0) / 60 )) min, PASS $(LC_ALL=C grep -c '^  PASS ' "$log" || true) FAIL $(LC_ALL=C grep -c '^  FAIL ' "$log" || true)"
}

run_mode classic &
run_mode shadow STORE=shadow &
wait
run_mode inert1 FP_SHELL_INERT=1 &
run_mode shadow-inert1 STORE=shadow FP_SHELL_INERT=1 &
wait
run_mode inert60 FP_SHELL_INERT=60 &
run_mode utc TZ=UTC &
wait

./tests/golden/check.sh > "$GATE_OUT/golden.log" 2>&1
golden=$?
gate_log "golden: exit $golden"

tree_state > "$GATE_OUT/tree-end.txt"
gate_read modes "$GATE_OUT" > "$GATE_OUT/modes.txt" 2>&1
modes=$?
tee -a "$GATE_LOG" < "$GATE_OUT/modes.txt"

if [ $golden -eq 0 ] && [ $modes -eq 0 ]; then gate_log "WEB GATE PASS on $SHA"; exit 0; fi
gate_log "WEB GATE FAIL on $SHA"
exit 1
