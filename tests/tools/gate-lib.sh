#!/bin/bash
# The gates' shared library (tests/tools/fpkit-gate.sh, web-gate.sh, sim-gate.sh; tests/README.md, The gates). Source
# it from a gate script run at the repo's root, after `set -u`:
#
#   . tests/tools/gate-lib.sh
#   gate_init fpkit               # GATE_OUT (default ~/Library/Caches/FPKit/<checkout>/gates/fpkit), GATE_LOG
#   gate_log "a line"             # HH:MM:SS a line, on stdout and appended to GATE_LOG
#   gate_read sim 27.2 'iPhone 17 Pro'   # tests/tools/gate-read.py (a function: the repo's path holds a space)
#
# It sources simlock.sh (fp_tree_name, simlock, FP_LOCKS_ROOT). gate_settle shuts every simulator down: call it only
# while this run holds sim.lock (simlock).

GATE_LIB_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$GATE_LIB_DIR/simlock.sh"

GATE_LOAD_MAX=${GATE_LOAD_MAX:-8}          # gate_settle waits while the 1-minute load is this or more
GATE_SETTLE_MAX=${GATE_SETTLE_MAX:-900}    # ...for at most this many seconds
GATE_RESOLVED=ios/App/App.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
GATE_RESOLVED_CLEAN=0

# gate_read ARGS...: the gates' reader (sim, modes, slept, --self-test).
gate_read() { python3 "$GATE_LIB_DIR/gate-read.py" "$@"; }

# gate_init NAME: the gate's output folder (GATE_OUT overrides it) and its run log.
gate_init() {
  GATE_OUT=${GATE_OUT:-$FP_LOCKS_ROOT/$(fp_tree_name)/gates/$1}
  mkdir -p "$GATE_OUT" || { echo "gate: cannot make $GATE_OUT" >&2; exit 2; }
  GATE_LOG=$GATE_OUT/run.log
}

# gate_log TEXT...: one line, timed, on stdout and in the run log.
gate_log() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$*" | tee -a "$GATE_LOG"; }

# gate_read_back [DIR...]: reads once every file git names and every file under each DIR (links followed), so iCloud
# brings back what it evicted (a simulator's test process cannot open an evicted file: EDEADLK).
gate_read_back() {
  local list="$GATE_OUT/read-back.list" d n
  { git ls-files -z; for d in "$@"; do find -L "$d" -type f -print0 2>/dev/null; done; } > "$list"
  xargs -0 cat < "$list" > /dev/null 2>&1
  n=$(tr -cd '\0' < "$list" | wc -c | tr -d ' ')
  rm -f "$list"
  gate_log "read back $n files"
}

# gate_awake: the Mac stays awake (display, idle, disk, system) while this script runs.
gate_awake() { caffeinate -dims -w $$ & }

# gate_load1: the 1-minute load, as an integer.
gate_load1() { sysctl -n vm.loadavg | awk '{print int($2)}'; }

# gate_settle: every simulator shut down, then a wait while the load is GATE_LOAD_MAX or more, at most GATE_SETTLE_MAX
# seconds (one simulator set at a time on a 16 GB Mac). Only under a held sim.lock.
gate_settle() {
  local waited=0 load
  xcrun simctl shutdown all > /dev/null 2>&1
  load=$(gate_load1)
  while [ "$load" -ge "$GATE_LOAD_MAX" ]; do
    if [ "$waited" -ge "$GATE_SETTLE_MAX" ]; then
      gate_log "NOT SETTLED: load $load after $((GATE_SETTLE_MAX / 60)) minutes, starting anyway"
      return 0
    fi
    /bin/sleep 20
    waited=$((waited + 20))
    load=$(gate_load1)
  done
  gate_log "settled: every simulator shut down, load $load"
}

# gate_slept FROM TO: the window (epoch seconds) held a Sleep event in pmset's log (gate-read.py slept; a closed lid
# sleeps the Mac whatever caffeinate holds): prints its first event line and returns 0, else prints nothing, returns 1.
gate_slept() {
  local out
  out=$(gate_read slept "$1" "$2" 2>/dev/null) || return 1
  case "$out" in
    'slept 0'|'') return 1 ;;
  esac
  printf '%s\n' "$out" | sed -n '2p'
  return 0
}

# gate_resolved_keep / gate_resolved_put_back: an xcodebuild rewrites Package.resolved (its originHash follows the
# checkout's path); it is checked out again at the end only when it was unchanged at the start.
gate_resolved_keep() {
  if git diff --quiet -- "$GATE_RESOLVED" 2>/dev/null; then GATE_RESOLVED_CLEAN=1; else GATE_RESOLVED_CLEAN=0; fi
}
gate_resolved_put_back() {
  if [ "$GATE_RESOLVED_CLEAN" = 1 ] && ! git diff --quiet -- "$GATE_RESOLVED" 2>/dev/null; then
    git checkout -q -- "$GATE_RESOLVED"
  fi
  return 0
}
