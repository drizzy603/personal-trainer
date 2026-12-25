#!/bin/bash
# The FPKit gate (tests/README.md, The gates): CI's three fast steps (ios-build.yml's fpkit-ios job: the CI scripts' own
# tests, the WebKit warm-up lint, the split's check), then FPKit built for testing once and the whole suite run on iOS
# 26.5, 27.0, 27.2 and 27.3 (the nearest to the owner's phone, on 27.4 in December), one runtime at a time, under CI's
# allowances and TEST_RUNNER_CI=true.
#
#   tests/tools/fpkit-gate.sh [--dry-run]
#   RUNTIMES="27.2"   the runtimes to run (MAJOR.MINOR words; default "26.5 27.0 27.2 27.3"; "none": the fast steps only)
#   ONLY="-only-testing:FPUITests/ShellBridgeTabsTests"   extra xcodebuild words for each test run (a rerun of a part)
#   GATE_OUT=<dir>    the output folder (default ~/Library/Caches/FPKit/<checkout>/gates/fpkit)
#
# --dry-run picks the phones and prints what it would run, touching nothing. The run holds sim.lock and the Mac awake,
# shuts every simulator down and waits for the load to settle before each runtime. A runtime that fails with a pmset
# Sleep event in its test run's window (a closed lid sleeps the Mac whatever caffeinate holds) is named "cut by a sleep
# (the lid closed?)" and run once more into test-<rt>.rerun.log, which decides it. Last line FPKIT GATE PASS on <sha>
# (exit 0) or FPKIT GATE FAIL on <sha> (exit 1: a step failed or a runtime was NOT RUN); exit 2: a usage error.
set -u
cd "$(dirname "$0")/../.." || exit 2
. tests/tools/gate-lib.sh

DRY=0
case "${1:-}" in
  --dry-run) DRY=1 ;;
  '') ;;
  *) echo "usage: tests/tools/fpkit-gate.sh [--dry-run]" >&2; exit 2 ;;
esac
RUNTIMES=${RUNTIMES:-26.5 27.0 27.2 27.3}
rts=()
for rt in $RUNTIMES; do
  case "$rt" in
    none) ;;
    *)
      if ! printf '%s' "$rt" | LC_ALL=C grep -Eq '^[0-9]+\.[0-9]+$'; then
        echo "fpkit-gate: RUNTIMES takes MAJOR.MINOR words or none, not '$rt'" >&2; exit 2
      fi
      rts+=("$rt") ;;
  esac
done
only=()
read -r -a only <<< "${ONLY:-}"

gate_init fpkit
DD="$FP_LOCKS_ROOT/$(fp_tree_name)/dd-fpkit"
SHA=$(git rev-parse --short HEAD)
gate_log "fpkit gate on $SHA ($(git status --porcelain | wc -l | tr -d ' ') changed), runtimes $RUNTIMES"

# Each runtime's phone: "<udid> <name>", or the needs: line.
udids=(); names=(); needs=()
for rt in ${rts[@]+"${rts[@]}"}; do
  line=$(gate_read sim "$rt" 'iPhone 17 Pro'); r=$?
  if [ $r -eq 0 ]; then
    udids+=("${line%% *}"); names+=("${line#* }"); needs+=("")
    gate_log "iOS $rt: ${line#* } ($(printf '%s' "$line" | cut -d' ' -f1))"
  else
    udids+=(""); names+=(""); needs+=("${line:-needs: (gate-read.py said nothing, exit $r)}")
  fi
done

FAST=()
for t in .github/scripts/*-test.sh; do FAST+=("$t"); done
TEST_ARGS=(-scheme FPKit-Package -derivedDataPath "$DD" -parallel-testing-enabled NO -test-timeouts-enabled YES
  -default-test-execution-time-allowance 900 -maximum-test-execution-time-allowance 1200)

if [ $DRY = 1 ]; then
  for t in ${FAST[@]+"${FAST[@]}"}; do gate_log "would run: bash $t"; done
  gate_log "would run: bash .github/scripts/fpkit-lint.sh"
  gate_log "would run: bash .github/scripts/fpkit-parts.sh check"
  notrun=0
  if [ ${#rts[@]} -gt 0 ]; then
    gate_log "would run: (in ios/App/FPKit) xcodebuild -scheme FPKit-Package -destination 'generic/platform=iOS Simulator' -derivedDataPath \"$DD\" build-for-testing"
    i=0
    for rt in "${rts[@]}"; do
      if [ -n "${needs[$i]}" ]; then
        gate_log "iOS $rt: NOT RUN, ${needs[$i]}"; notrun=1
      else
        gate_log "would run: settle (every simulator shut down, the load under $GATE_LOAD_MAX)"
        gate_log "would run: boot ${udids[$i]} (${names[$i]}), then (in ios/App/FPKit) TEST_RUNNER_CI=true xcodebuild ${TEST_ARGS[*]} -destination \"id=${udids[$i]}\"${only[*]+ ${only[*]}} test-without-building > test-$rt.log"
      fi
      i=$((i + 1))
    done
  fi
  exit $notrun
fi

simlock fpkit-gate
trap 'gate_resolved_put_back; fp_unlock_all' EXIT
gate_awake
gate_resolved_keep
gate_read_back

FAIL=0
# step <name> <log file> <command...>: one fast step; a failure fails the gate and the later steps still run.
step() {
  local name="$1" log="$2" r
  shift 2
  "$@" > "$log" 2>&1
  r=$?
  if [ $r -eq 0 ]; then gate_log "$name: PASS"
  else gate_log "$name: FAIL (exit $r): $(tail -n 1 "$log")"; FAIL=1; fi
  return $r
}
for t in ${FAST[@]+"${FAST[@]}"}; do
  step "$(basename "$t")" "$GATE_OUT/$(basename "$t" .sh).log" bash "$t"
done
step fpkit-lint.sh "$GATE_OUT/fpkit-lint.log" bash .github/scripts/fpkit-lint.sh
step "fpkit-parts.sh check" "$GATE_OUT/fpkit-parts-check.log" bash .github/scripts/fpkit-parts.sh check

built=0
if [ ${#rts[@]} -gt 0 ]; then
  t0=$SECONDS
  if step build "$GATE_OUT/build.log" bash -c 'cd ios/App/FPKit && exec xcodebuild -scheme FPKit-Package -destination "generic/platform=iOS Simulator" -derivedDataPath "$1" build-for-testing' build "$DD"; then
    built=1
  fi
  gate_log "build took $(( (SECONDS - t0) / 60 )) min"
fi

# busy <udid>: another xcodebuild names that simulator (another tool's test run on it).
busy() { /bin/ps -axo command | LC_ALL=C grep xcodebuild | LC_ALL=C grep -v grep | LC_ALL=C grep -qF "$1"; }

# test_rt <log>: boots U, runs the suite on it into <log> and shuts it down: r its exit, m its minutes, T_START and
# T_END its window (epoch seconds), p, f and a the log's passed, failed and past-the-allowance counts.
test_rt() {
  local t1=$SECONDS
  xcrun simctl boot "$U" > /dev/null 2>&1
  xcrun simctl bootstatus "$U" -b > /dev/null 2>&1
  T_START=$(date +%s)
  ( cd ios/App/FPKit && TEST_RUNNER_CI=true xcodebuild "${TEST_ARGS[@]}" -destination "id=$U" ${only[@]+"${only[@]}"} test-without-building ) > "$1" 2>&1
  r=$?
  T_END=$(date +%s)
  m=$(( (SECONDS - t1) / 60 ))
  xcrun simctl shutdown "$U" > /dev/null 2>&1
  p=$(LC_ALL=C grep -cE "Test Case '.*' passed" "$1" || true)
  f=$(LC_ALL=C grep -cE "Test Case '.*' failed" "$1" || true)
  a=$(LC_ALL=C grep -c 'exceeded execution time allowance' "$1" || true)
}
rt_passed() { [ $r -eq 0 ] && [ "$f" = 0 ] && [ "$a" = 0 ] && [ "$p" -gt 0 ]; }

i=0
for rt in ${rts[@]+"${rts[@]}"}; do
  U=${udids[$i]}; NAME=${names[$i]}; NEED=${needs[$i]}; i=$((i + 1))
  if [ -n "$NEED" ]; then gate_log "iOS $rt: NOT RUN, $NEED"; FAIL=1; continue; fi
  if [ $built != 1 ]; then gate_log "iOS $rt: NOT RUN, build failed"; FAIL=1; continue; fi
  gate_read_back
  gate_settle
  if busy "$U"; then
    gate_log "iOS $rt: another xcodebuild names $U: waiting"
    while busy "$U"; do /bin/sleep 30; done
  fi
  gate_log "iOS $rt: testing on $U ($NAME) at load $(gate_load1)${ONLY:+, $ONLY}"
  test_rt "$GATE_OUT/test-$rt.log"
  # A failed run with a Sleep event in its window (a closed lid sleeps the Mac whatever caffeinate holds) runs once more.
  if ! rt_passed && ev=$(gate_slept "$T_START" "$T_END"); then
    gate_log "iOS $rt: cut by a sleep (the lid closed?), run again: $ev"
    gate_settle
    test_rt "$GATE_OUT/test-$rt.rerun.log"
  fi
  if rt_passed; then
    gate_log "iOS $rt: PASS, $p passed, 0 failed, 0 past the allowance, $m min on $NAME"
  else
    gate_log "iOS $rt: FAIL (exit $r), $p passed, $f failed, $a past the allowance, $m min on $NAME"
    FAIL=1
  fi
done

gate_resolved_put_back
if [ $FAIL = 0 ]; then gate_log "FPKIT GATE PASS on $SHA"; exit 0; fi
gate_log "FPKIT GATE FAIL on $SHA"
exit 1
