#!/bin/bash
# The simulator gate (tests/README.md, The gates): the native tools' twelve steps, one simulator set at a time.
#
#   tests/tools/sim-gate.sh [--dry-run | --self-test]
#   STEPS="chat272t"  the steps to run (default all twelve; they run in the order below whatever order STEPS names them)
#   GATE_OUT=<dir>    the output folder (default ~/Library/Caches/FPKit/<checkout>/gates/sim)
#
#   token                step (its log: <step>.log)            command
#   shell                native-shell                          ./tests/native-shell.sh --root both
#   probe265, probe270   probe-26.5, probe-27.0                python3 tests/tools/probe-selftest.py (the selftest app)
#   native               test-native                           ./test-native.sh
#   glass265, glass270   glass-26.5, glass-27.0                python3 tests/tools/tab-glass.py (the native app)
#   chat270t, chat270c,  chat-27.0-tabs, chat-27.0-classic,    the native app installed, then python3
#   chat272t, chat265t   chat-27.2-tabs, chat-26.5-tabs          tests/tools/native-chat.py --only live,combos,typing
#   chat265c             chat-26.5-classic                     the same with --only live,typing
#   store                native-store                          ./tests/native-store.sh --downgrade (last: its [boot]
#                                                                bound is load-sensitive)
#
# Native Settings (build 65) is in five of them: shell runs its drills (shellscen/d_settings.py, the set-* scenarios) and
# the base scenarios read About through it, the probe steps prove its three steps, native shoots its pages, glass reads
# the Settings item over its list, and chat270t, chat272t and chat265t draw it in every combo. Native Progress (build 66) is in the
# first four the same way: its drills (shellscen/e_progress.py, the prg-* scenarios), its probe steps, its pages
# (progress-routes.py, inside native) and the Progress item over its screens.
#
# The phones are gate-read.py sim's (an iPhone 17 Pro of that runtime that no watch is paired with). The selftest app
# (FP_BUILD_SIGN=local tests/tools/fp-build.sh selftest) is built once before the first probe step, the native app
# (tests/tools/fp-build.sh native) once before the first glass or chat step; a failed build or a missing phone fails
# only the steps that need it. The run holds sim.lock and the Mac awake; before each step every simulator is shut down
# and the load allowed to settle. A closed lid sleeps the Mac whatever caffeinate holds: a step that fails with a
# pmset Sleep event in its window is named "cut by a sleep (the lid closed?)" and run once more (that run decides), a
# step that passes with one gets a line saying so. --dry-run picks the phones and prints what it would run, touching
# nothing (exit 0). Last line SIM GATE PASS on <sha>: <p> of <n> steps passed; <k> cut by a sleep (exit 0), or the same
# with FAIL (exit 1); exit 2: a usage error. --self-test runs the step rules on stub steps (no simulator).
set -u
cd "$(dirname "$0")/../.." || exit 2
. tests/tools/gate-lib.sh

ALL_STEPS="shell probe265 probe270 native glass265 glass270 chat270t chat270c chat272t chat265t chat265c store"
MODE=run
case "${1:-}" in
  --dry-run) MODE=dry ;;
  --self-test) MODE=self ;;
  '') ;;
  *) echo "usage: tests/tools/sim-gate.sh [--dry-run | --self-test]" >&2; exit 2 ;;
esac
if [ $# -gt 1 ]; then echo "usage: tests/tools/sim-gate.sh [--dry-run | --self-test]" >&2; exit 2; fi

GATE_N=0; GATE_P=0; GATE_CUT=0

# gate_step NAME COMMAND...: one step. Settles, reads the tree back, runs COMMAND into NAME.log; a failure with a
# Sleep event in its window is run once more into NAME.rerun.log (that exit decides), a pass with one is said.
gate_step() {
  local name="$1" t0=$SECONDS start end r log ev m
  shift
  GATE_N=$((GATE_N + 1))
  gate_settle
  gate_read_back
  log="$GATE_OUT/$name.log"
  start=$(date +%s)
  "$@" > "$log" 2>&1
  r=$?
  end=$(date +%s)
  ev=$(gate_slept "$start" "$end") || ev=''
  if [ $r -ne 0 ] && [ -n "$ev" ]; then
    gate_log "$name: cut by a sleep (the lid closed?), run again: $ev"
    GATE_CUT=$((GATE_CUT + 1))
    gate_settle
    gate_read_back
    log="$GATE_OUT/$name.rerun.log"
    start=$(date +%s)
    "$@" > "$log" 2>&1
    r=$?
    end=$(date +%s)
    ev=$(gate_slept "$start" "$end") || ev=''
  fi
  m=$(( (SECONDS - t0) / 60 ))
  if [ $r -eq 0 ]; then
    GATE_P=$((GATE_P + 1))
    gate_log "$name: PASS in $m min"
    if [ -n "$ev" ]; then gate_log "$name: slept during the step and passed: $ev"; fi
  else
    gate_log "$name: FAIL (exit $r) in $m min: $(tail -n 1 "$log")"
  fi
  return $r
}

# gate_notrun NAME WHY: a step that cannot run (a missing phone, a failed build) fails; the later steps still run.
gate_notrun() {
  GATE_N=$((GATE_N + 1))
  gate_log "$1: NOT RUN, $2"
}

# gate_summary: the last line; returns 0 when every step passed, else 1.
gate_summary() {
  if [ "$GATE_P" -eq "$GATE_N" ]; then
    gate_log "SIM GATE PASS on $SHA: $GATE_P of $GATE_N steps passed; $GATE_CUT cut by a sleep"
    return 0
  fi
  gate_log "SIM GATE FAIL on $SHA: $GATE_P of $GATE_N steps passed; $GATE_CUT cut by a sleep"
  return 1
}

# Each runtime's phone (U<rt>), or the needs: line (NEED<rt>): picked by the run.
U265=''; U270=''; U272=''; NEED265=''; NEED270=''; NEED272=''

# step_of TOKEN: its step's NAME, runtime RT, ROOT and SCENARIOS (the chat steps), phone P and NEED.
step_of() {
  RT=''; ROOT=''; SCENARIOS=''
  case "$1" in
    shell) NAME=native-shell ;;
    probe265) NAME=probe-26.5; RT=26.5 ;;
    probe270) NAME=probe-27.0; RT=27.0 ;;
    native) NAME=test-native ;;
    glass265) NAME=glass-26.5; RT=26.5 ;;
    glass270) NAME=glass-27.0; RT=27.0 ;;
    chat270t) NAME=chat-27.0-tabs; RT=27.0; ROOT=tabs; SCENARIOS=live,combos,typing ;;
    chat270c) NAME=chat-27.0-classic; RT=27.0; ROOT=classic; SCENARIOS=live,combos,typing ;;
    chat272t) NAME=chat-27.2-tabs; RT=27.2; ROOT=tabs; SCENARIOS=live,combos,typing ;;
    chat265t) NAME=chat-26.5-tabs; RT=26.5; ROOT=tabs; SCENARIOS=live,combos,typing ;;
    chat265c) NAME=chat-26.5-classic; RT=26.5; ROOT=classic; SCENARIOS=live,typing ;;
    store) NAME=native-store ;;
  esac
  case "$RT" in
    26.5) P=$U265; NEED=$NEED265 ;;
    27.0) P=$U270; NEED=$NEED270 ;;
    27.2) P=$U272; NEED=$NEED272 ;;
    *) P=''; NEED='' ;;
  esac
}

# ---------------------------------------------------------------------------------------------------------------------
# --self-test: gate_step and gate_summary on stub steps, over a made-up pmset log.

self_test() {
  local dir bad=0 i k want got cuts=()
  dir=$(mktemp -d "${TMPDIR:-/tmp}/sim-gate-self.XXXXXX") || return 1
  GATE_OUT=$dir
  GATE_LOG=$dir/run.log
  GATE_PMSET_LOG=$dir/pmset.log
  export GATE_PMSET_LOG
  gate_settle() { :; }
  gate_read_back() { :; }
  SHA=$(git rev-parse --short HEAD)

  # A stub "sleeps" by writing a Sleep event into the log (date -v words date it elsewhere) and counts its runs.
  sleep_line() {
    printf '%s Sleep               \tEntering Sleep state due to '\''Clamshell Sleep'\''\n' \
      "$(date ${1+"$1"} '+%Y-%m-%d %H:%M:%S %z')" >> "$GATE_PMSET_LOG"
  }
  stub() {
    local n
    n=$(( $(cat "$dir/$1.runs" 2>/dev/null || echo 0) + 1 ))
    echo "$n" > "$dir/$1.runs"
    echo "stub $1, run $n"
    case "$1.$n" in
      pass1.*) return 0 ;;
      pass2.1) sleep_line; return 1 ;;
      pass2.*) : > "$GATE_PMSET_LOG"; return 0 ;;   # the rerun's window holds no event
      pass3.*) printf '%s Assertions          \tPID 501(caffeinate) Released PreventUserIdleSystemSleep "caffeinate command-line tool" 00:00:10\n' \
                 "$(date '+%Y-%m-%d %H:%M:%S %z')" >> "$GATE_PMSET_LOG"; return 1 ;;
      pass4.*) sleep_line; return 1 ;;
      pass5.*) sleep_line -v-1H; return 1 ;;
      pass6.*) sleep_line; return 0 ;;
    esac
    return 3
  }
  runs() { cat "$dir/$1.runs" 2>/dev/null || echo 0; }
  lines() { sed 's/^[0-9][0-9]:[0-9][0-9]:[0-9][0-9] //' "$dir/out$1"; }
  fail() { echo "FAIL: $1"; bad=$((bad + 1)); }

  for i in 1 2 3 4 5 6; do
    : > "$GATE_PMSET_LOG"
    k=$GATE_CUT
    gate_step "pass$i" stub "pass$i" > "$dir/out$i"
    cuts[$i]=$((GATE_CUT - k))
  done
  [ "$(runs pass1)" = 1 ] && [ "$(lines 1)" = 'pass1: PASS in 0 min' ] \
    || fail "1, a step that exits 0: $(runs pass1) runs, $(lines 1)"
  [ "$(runs pass2)" = 2 ] && lines 2 | LC_ALL=C grep -q '^pass2: cut by a sleep (the lid closed?), run again: ' \
    && [ "$(lines 2 | tail -n 1)" = 'pass2: PASS in 0 min' ] && [ "${cuts[2]}" = 1 ] \
    || fail "2, a step cut by a sleep, then passing: $(runs pass2) runs, $(lines 2)"
  [ "$(runs pass3)" = 1 ] && [ "${cuts[3]}" = 0 ] && lines 3 | LC_ALL=C grep -q '^pass3: FAIL (exit 1) in 0 min: ' \
    && ! lines 3 | LC_ALL=C grep -q 'cut by a sleep' \
    || fail "3, an assertion naming a sleep is no sleep: $(runs pass3) runs, $(lines 3)"
  [ "$(runs pass4)" = 2 ] && [ "${cuts[4]}" = 1 ] && [ "$(lines 4 | LC_ALL=C grep -c 'cut by a sleep')" = 1 ] \
    && lines 4 | tail -n 1 | LC_ALL=C grep -q '^pass4: FAIL (exit 1) in 0 min: ' \
    || fail "4, a step cut by a sleep twice: $(runs pass4) runs, $(lines 4)"
  [ "$(runs pass5)" = 1 ] && [ "${cuts[5]}" = 0 ] && lines 5 | LC_ALL=C grep -q '^pass5: FAIL (exit 1) in 0 min: ' \
    && ! lines 5 | LC_ALL=C grep -q 'cut by a sleep' \
    || fail "5, a sleep an hour before the step: $(runs pass5) runs, $(lines 5)"
  want="pass6: PASS in 0 min
pass6: slept during the step and passed: $(cat "$GATE_PMSET_LOG")"
  [ "$(runs pass6)" = 1 ] && [ "${cuts[6]}" = 0 ] && [ "$(lines 6)" = "$want" ] \
    || fail "6, a step that slept and passed: $(runs pass6) runs, $(lines 6)"
  gate_summary > "$dir/out7"
  k=$?
  got=$(lines 7)
  [ $k = 1 ] && [ "$got" = "SIM GATE FAIL on $SHA: 3 of 6 steps passed; 2 cut by a sleep" ] \
    || fail "7, the summary: exit $k, $got"

  # The combos hold what no suite in a browser can: the page's words under Larger Text (iOS up to 26 and iOS 27 differ),
  # the strip behind the clock, the bar over the native screens. So they run on the tab root of every iOS here, after
  # live, on whose messages they judge the chat (alone on an empty chat they fail at every launch of it).
  got=''; k=0
  for i in $ALL_STEPS; do
    step_of "$i"
    case "$NAME" in chat-*-tabs) k=$((k + 1)) ;; *) continue ;; esac
    case "$SCENARIOS" in live,combos,*) ;; *) got="$got $NAME runs $SCENARIOS;" ;; esac
  done
  [ $k -gt 0 ] && [ -z "$got" ] || fail "8, the combos after live on the tab root of every iOS: $k chat steps on it,$got"

  rm -rf "$dir"
  if [ $bad -eq 0 ]; then echo "sim-gate self-test: 8 cases, every one as expected"; return 0; fi
  echo "sim-gate self-test: 8 cases, $bad failed"
  return 1
}

if [ $MODE = self ]; then
  self_test
  exit $?
fi

# ---------------------------------------------------------------------------------------------------------------------
# The run.

for t in ${STEPS:-$ALL_STEPS}; do
  case " $ALL_STEPS " in
    *" $t "*) ;;
    *) echo "sim-gate: no step '$t' (the steps: $ALL_STEPS)" >&2; exit 2 ;;
  esac
done
SEL=''
for t in $ALL_STEPS; do
  case " ${STEPS:-$ALL_STEPS} " in *" $t "*) SEL="${SEL:+$SEL }$t" ;; esac
done
if [ -z "$SEL" ]; then echo "sim-gate: STEPS names no step (the steps: $ALL_STEPS)" >&2; exit 2; fi
want() { case " $SEL " in *" $1 "*) return 0 ;; esac; return 1; }

gate_init sim
SHA=$(git rev-parse --short HEAD)
gate_log "sim gate ($SEL) on $SHA, $(git status --porcelain | wc -l | tr -d ' ') changed, page $(cat build.txt)"

pick() {
  local line r
  line=$(gate_read sim "$1" 'iPhone 17 Pro'); r=$?
  PICK_U=''; PICK_NEED=''
  if [ $r -eq 0 ]; then
    PICK_U=${line%% *}
    gate_log "iOS $1: ${line#* } ($PICK_U)"
  else
    PICK_NEED=${line:-needs: (gate-read.py said nothing, exit $r)}
  fi
}
if want probe265 || want glass265 || want chat265t || want chat265c; then pick 26.5; U265=$PICK_U; NEED265=$PICK_NEED; fi
if want probe270 || want glass270 || want chat270t || want chat270c; then pick 27.0; U270=$PICK_U; NEED270=$PICK_NEED; fi
if want chat272t; then pick 27.2; U272=$PICK_U; NEED272=$PICK_NEED; fi

# chat_run PHONE APP ROOT SCENARIOS OUT: the native app installed on the phone, then native-chat.py on it.
chat_run() {
  xcrun simctl boot "$1"
  xcrun simctl bootstatus "$1" -b > /dev/null
  xcrun simctl install "$1" "$2" || return 1
  python3 tests/tools/native-chat.py --phone "$1" --out "$5" --root "$3" --only "$4"
}

if [ $MODE = dry ]; then
  for t in $SEL; do
    step_of "$t"
    if [ -n "$NEED" ]; then gate_log "$NAME: NOT RUN, $NEED"; continue; fi
    case "$t" in
      shell) gate_log "would run: $NAME: ./tests/native-shell.sh --root both" ;;
      probe*) gate_log "would run: $NAME: python3 tests/tools/probe-selftest.py --phone $P --app <selftest app> --out \"$GATE_OUT/$NAME\"" ;;
      native) gate_log "would run: $NAME: ./test-native.sh" ;;
      glass*) gate_log "would run: $NAME: python3 tests/tools/tab-glass.py --phone $P --app <native app> --out \"$GATE_OUT/$NAME\"" ;;
      chat*) gate_log "would run: $NAME: xcrun simctl boot $P; xcrun simctl bootstatus $P -b; xcrun simctl install $P <native app>; python3 tests/tools/native-chat.py --phone $P --out \"$GATE_OUT/$NAME\" --root $ROOT --only $SCENARIOS" ;;
      store) gate_log "would run: $NAME: ./tests/native-store.sh --downgrade" ;;
    esac
  done
  exit 0
fi

simlock sim-gate
trap 'gate_resolved_put_back; fp_unlock_all' EXIT
gate_awake
gate_resolved_keep

# build_app KIND: the app of tests/tools/fp-build.sh KIND (selftest: signed locally) into BUILT_APP; 1 when it failed.
build_app() {
  local dd r t0=$SECONDS log="$GATE_OUT/build-$1.log"
  gate_settle
  gate_read_back
  if [ "$1" = selftest ]; then
    dd=$(FP_BUILD_SIGN=local tests/tools/fp-build.sh selftest 2> "$log"); r=$?
  else
    dd=$(tests/tools/fp-build.sh "$1" 2> "$log"); r=$?
  fi
  BUILT_APP="$dd/Build/Products/Debug-iphonesimulator/App.app"
  if [ $r -eq 0 ] && [ -n "$dd" ] && [ -d "$BUILT_APP" ]; then
    gate_log "$1 build: $dd in $(( (SECONDS - t0) / 60 )) min"
    return 0
  fi
  gate_log "$1 build: FAILED (exit $r): $(tail -n 1 "$log")"
  BUILT_APP=''
  return 1
}
SELFTEST_APP=''; SELFTEST_BUILT=''
NATIVE_APP=''; NATIVE_BUILT=''

for t in $SEL; do
  step_of "$t"
  if [ -n "$NEED" ]; then gate_notrun "$NAME" "$NEED"; continue; fi
  case "$t" in
    probe*)
      if [ -z "$SELFTEST_BUILT" ]; then
        if build_app selftest; then SELFTEST_BUILT=ok; SELFTEST_APP=$BUILT_APP; else SELFTEST_BUILT=failed; fi
      fi
      if [ "$SELFTEST_BUILT" != ok ]; then gate_notrun "$NAME" "build failed"; continue; fi ;;
    glass*|chat*)
      if [ -z "$NATIVE_BUILT" ]; then
        if build_app native; then NATIVE_BUILT=ok; NATIVE_APP=$BUILT_APP; else NATIVE_BUILT=failed; fi
      fi
      if [ "$NATIVE_BUILT" != ok ]; then gate_notrun "$NAME" "build failed"; continue; fi ;;
  esac
  case "$t" in
    shell) gate_step "$NAME" ./tests/native-shell.sh --root both ;;
    probe*) gate_step "$NAME" python3 tests/tools/probe-selftest.py --phone "$P" --app "$SELFTEST_APP" --out "$GATE_OUT/$NAME" ;;
    native) gate_step "$NAME" ./test-native.sh ;;
    glass*) gate_step "$NAME" python3 tests/tools/tab-glass.py --phone "$P" --app "$NATIVE_APP" --out "$GATE_OUT/$NAME" ;;
    chat*) gate_step "$NAME" chat_run "$P" "$NATIVE_APP" "$ROOT" "$SCENARIOS" "$GATE_OUT/$NAME" ;;
    store) gate_step "$NAME" ./tests/native-store.sh --downgrade ;;
  esac
done

xcrun simctl shutdown all > /dev/null 2>&1
gate_resolved_put_back
gate_summary
exit $?
