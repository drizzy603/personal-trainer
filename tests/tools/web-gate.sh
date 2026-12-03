#!/bin/bash
# The web gate (tests/README.md, The gates): the whole web suite in its five modes (classic, STORE=shadow,
# FP_SHELL_INERT=1, both together, FP_SHELL_INERT=60) and in UTC, two runs at a time, then golden (tests/golden/check.sh);
# then gate-read.py compares the modes spec by spec (the five: the same cases with the same results; UTC: the same
# counts) and the tree at the end with the tree at the start (an edit while it runs voids the gate). A mode whose run
# failed with a pmset Sleep event in its window (a closed lid sleeps the Mac whatever caffeinate holds) is named "cut by
# a sleep (the lid closed?)" and run once more (its first log kept as web-<mode>.cut.log); that run decides.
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
rm -f "$GATE_OUT"/web-*.log "$GATE_OUT"/web-*.rc "$GATE_OUT"/web-*.at "$GATE_OUT/golden.log" "$GATE_OUT/tree-start.txt" "$GATE_OUT/tree-end.txt"
SHA=$(git rev-parse --short HEAD)
gate_log "web gate on $SHA ($(git status --porcelain --untracked-files=no | wc -l | tr -d ' ') changed), page $(cat build.txt)"
gate_awake
gate_read_back tests/node_modules

# tree_state: HEAD, the changed files, a hash of every change to a tracked file (an edit to a file already changed at
# the start) and the untracked files with a hash of each (a new file): what an edit while the gate runs changes.
tree_state() {
  git rev-parse HEAD
  git status --porcelain --untracked-files=no
  echo "diff $(git diff HEAD --binary | shasum | cut -d' ' -f1)"
  git ls-files -o --exclude-standard -z | xargs -0 shasum 2>/dev/null
}
tree_state > "$GATE_OUT/tree-start.txt"

# mode_vars <mode>: that mode's VAR=value words.
mode_vars() {
  case "$1" in
    shadow) echo STORE=shadow ;;
    inert1) echo FP_SHELL_INERT=1 ;;
    shadow-inert1) echo STORE=shadow FP_SHELL_INERT=1 ;;
    inert60) echo FP_SHELL_INERT=60 ;;
    utc) echo TZ=UTC ;;
  esac
}

# run_mode <mode>: the whole suite in that mode, its exit code beside its log and its window (epoch seconds) in .at.
run_mode() {
  local mode="$1" t0=$SECONDS r log start
  log="$GATE_OUT/web-$mode.log"
  start=$(date +%s)
  env -u STORE -u FP_SHELL_INERT -u SHARD $(mode_vars "$mode") ./tests/run.sh > "$log" 2>&1
  r=$?
  echo "$start $(date +%s)" > "$GATE_OUT/web-$mode.at"
  echo "$r" > "$GATE_OUT/web-$mode.rc"
  gate_log "$mode: exit $r in $(( (SECONDS - t0) / 60 )) min, PASS $(LC_ALL=C grep -c '^  PASS ' "$log" || true) FAIL $(LC_ALL=C grep -c '^  FAIL ' "$log" || true)"
}

# Each pair is waited for by its own PIDs: a bare `wait` would also wait for gate_awake's caffeinate, which ends only
# when this script does.
run_mode classic & p1=$!
run_mode shadow & p2=$!
wait "$p1" "$p2"
run_mode inert1 & p1=$!
run_mode shadow-inert1 & p2=$!
wait "$p1" "$p2"
run_mode inert60 & p1=$!
run_mode utc & p2=$!
wait "$p1" "$p2"

# The modes a sleep cut (a nonzero exit with a Sleep event in the run's own window) run once more, two at a time.
cut=()
for mode in classic shadow inert1 shadow-inert1 inert60 utc; do
  [ "$(cat "$GATE_OUT/web-$mode.rc" 2>/dev/null)" = 0 ] && continue
  [ -f "$GATE_OUT/web-$mode.at" ] || continue
  read -r w0 w1 < "$GATE_OUT/web-$mode.at"
  if ev=$(gate_slept "$w0" "$w1"); then
    gate_log "$mode: cut by a sleep (the lid closed?), run again: $ev"
    mv "$GATE_OUT/web-$mode.log" "$GATE_OUT/web-$mode.cut.log"
    cut+=("$mode")
  fi
done
k=0
while [ $k -lt ${#cut[@]} ]; do
  run_mode "${cut[$k]}" & p1=$!
  if [ $((k + 1)) -lt ${#cut[@]} ]; then
    run_mode "${cut[$((k + 1))]}" & p2=$!
    wait "$p1" "$p2"
  else
    wait "$p1"
  fi
  k=$((k + 2))
done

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
