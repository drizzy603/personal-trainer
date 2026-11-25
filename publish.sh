#!/bin/bash
# Publish the web app: fast-forward `main` to `next` and push.
#
# GitHub Pages serves `main`, and every installed app polls build.txt there at
# launch — so this IS the over-the-air release. It is deliberately narrow and
# refuses anything surprising:
#   - must be run from `next` with a clean tree and nothing unpushed
#   - `main` must be a strict ancestor of `next` (a pure fast-forward)
#   - the Playwright suite must be green (skip with --no-tests only if it just ran), and when the shell's
#     storage facade, the mock native store or the harness changed, the store matrix too (STORE=shadow)
#   - when the page's bridge to the native shell changed since main (a change inside a top-level block of index.html
#     that names the shell's flag, plugin or intents, the page's _fp state, FP_ switches or fp- names, or the models
#     the shell reads: BRIDGE below) or the harness did, the inert modes too, each green: FP_SHELL_INERT=1 (build
#     61's flag, no native screen up), then FP_SHELL_INERT=60 (build 60's)
#   - next and the working tree must stay as they were while the suites run: what is pushed is the commit they tested
# It never force-pushes and never touches the native shell or the App Store.
#
#   ./publish.sh            # test, merge, push, confirm the live stamp
#   ./publish.sh --no-tests # skip the suites (they were just run)
set -euo pipefail
cd "$(dirname "$0")"
# Each run below names its own mode: a STORE, FP_SHELL_INERT or SHARD left in this shell would change what it runs
# (SHARD=1/2 runs half the specs and still says All suites passed).
unset STORE FP_SHELL_INERT SHARD

RED=$'\e[31m'; GRN=$'\e[32m'; DIM=$'\e[2m'; OFF=$'\e[0m'
die(){ echo "${RED}publish: $1${OFF}"; exit 1; }

# The page's bridge to the native shell, by name: FP_ (the shell's flag __FP_SHELL, the intents table _FP_INTENTS and
# every FP_ switch), FPScreens and TrovoShell, the page's state and functions (_fp, _fp.x, _fpX), the names it writes
# for the shell (html.fp-tabs, fp-hold, --fp-*, fp_tab, fp-chat-*), selectTab, the deep link's entry (_trovoOpen), the
# hand-over and device-switch keys, the models the shell reads, and build 63's typing replies (the stream seam
# _coachFetch and the three methods it and the live reply call, the live reply's builder and its model key).
BRIDGE='^[-+ ].*(FP_[A-Z]|FPScreens|TrovoShell|_fp([A-Z]|[^A-Za-z0-9_$]|$)|fp[-_]|selectTab|_trovoOpen|_coachHomeModel|_tabsModel|_coachModel|_coachMsgModel|_coachMessagesModel|coachFetch|coachCancel|coachLive|liveId|kt_coach_handover|kt_native_off)'
# True when the inert modes must run: the harness changed since main, or the bridge did. A change of index.html counts
# with the whole top-level block it sits in (git diff -W, git's default rule, as index.html has no diff attribute: from
# a line starting with a letter, _ or $, so a function, a var or a CSS rule with the comment above it, to the next), so
# a line that reaches the bridge through an alias (T=_fp.tabs, then T.seq) or a reply's fields counts as well; the
# stamp's block names none of it. When git or grep cannot tell, they run. The diff is read whole before grep sees it:
# piped into grep -q under pipefail, a long diff whose first bridge line comes early reads as no change (grep stops
# reading, git dies of SIGPIPE and the pipe's status is 141).
bridge_changed(){
  local d rc=0
  git diff --quiet origin/main "$SHA" -- tests/lib/harness.js || return 0
  d=$(git diff -W --no-color --no-ext-diff origin/main "$SHA" -- index.html) || return 0
  LC_ALL=C grep -qE "$BRIDGE" <<<"$d" || rc=$?
  [ "$rc" -ne 1 ]                                  # 0: a bridge block changed; 2: grep failed, so they run
}

[ "$(git branch --show-current)" = "next" ] || die "run this from branch next (you are on $(git branch --show-current))"
[ -z "$(git status --porcelain)" ]            || die "working tree is not clean — commit first"
git fetch origin --quiet
# The commit this run tests and publishes. A commit made on next while the suites run is never merged (see below).
SHA=$(git rev-parse next)
[ "$(git rev-list --count origin/next.."$SHA")" = "0" ] || die "next has unpushed commits — push next first"
git merge-base --is-ancestor origin/main "$SHA" || die "main has commits next does not — not a fast-forward; look before merging"

AHEAD=$(git rev-list --count origin/main.."$SHA")
[ "$AHEAD" != "0" ] || { echo "${GRN}publish: main is already level with next — nothing to do${OFF}"; exit 0; }

if [ "${1:-}" != "--no-tests" ]; then
  echo "${DIM}publish: running the suite…${OFF}"
  ./tests/run.sh >/tmp/publish-tests.log 2>&1 || { tail -20 /tmp/publish-tests.log; die "suite is red — not publishing"; }
  grep -q 'All suites passed' /tmp/publish-tests.log || die "suite did not report a pass — not publishing"
  # The store matrix is made of the facade the shell injects, the mock native store and the harness: when any of
  # them changed since main, run every spec through them as well.
  if ! git diff --quiet origin/main "$SHA" -- ios/App/FPKit/Sources/FPStore/Resources/ktstore.js tests/lib/ktstore-mock.js tests/lib/harness.js; then
    echo "${DIM}publish: the storage facade, the mock store or the harness changed — running the suite with STORE=shadow…${OFF}"
    STORE=shadow ./tests/run.sh >/tmp/publish-tests-shadow.log 2>&1 || { tail -20 /tmp/publish-tests-shadow.log; die "the store matrix (STORE=shadow) is red — not publishing"; }
    grep -q 'All suites passed' /tmp/publish-tests-shadow.log || die "the store matrix did not report a pass — not publishing"
  fi
  # The inert modes: every native boot that names no shell under build 61's flag, then build 60's, with no native
  # screen up. Per-spec results must equal the classic run's, so each must be green.
  if bridge_changed; then
    echo "${DIM}publish: the page's native bridge or the harness changed — running the suite with FP_SHELL_INERT=1…${OFF}"
    FP_SHELL_INERT=1 ./tests/run.sh >/tmp/publish-tests-inert61.log 2>&1 || { tail -20 /tmp/publish-tests-inert61.log; die "the inert run (FP_SHELL_INERT=1, build 61's flag) is red — not publishing"; }
    grep -q 'All suites passed' /tmp/publish-tests-inert61.log || die "the inert run (FP_SHELL_INERT=1) did not report a pass — not publishing"
    echo "${DIM}publish: … and with FP_SHELL_INERT=60 (build 60's flag)…${OFF}"
    FP_SHELL_INERT=60 ./tests/run.sh >/tmp/publish-tests-inert60.log 2>&1 || { tail -20 /tmp/publish-tests-inert60.log; die "the inert run (FP_SHELL_INERT=60, build 60's flag) is red — not publishing"; }
    grep -q 'All suites passed' /tmp/publish-tests-inert60.log || die "the inert run (FP_SHELL_INERT=60) did not report a pass — not publishing"
  fi
fi

# What is pushed must be what the suites tested: a commit made on next in this checkout while they ran was tested by
# no one and never pushed to origin/next, and an edit or a new file in the tree means they may have read other files.
[ "$(git branch --show-current)" = "next" ] && [ "$(git rev-parse next)" = "$SHA" ] && [ -z "$(git status --porcelain)" ] \
  || die "next or the working tree changed while the suites ran — not publishing what they did not test; run it again"

echo "${DIM}publish: fast-forwarding main by ${AHEAD} commit(s)…${OFF}"
git log --oneline origin/main.."$SHA" | sed 's/^/  /'
git checkout main --quiet
git merge "$SHA" --ff-only --quiet
git push origin main --quiet
git checkout next --quiet

STAMP=$(git show "$SHA":build.txt)
echo "${DIM}publish: waiting for GitHub Pages to serve ${STAMP}…${OFF}"
for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
  LIVE=$(curl -s https://drizzy603.github.io/personal-trainer/build.txt | head -1)
  [ "$LIVE" = "$STAMP" ] && { echo "${GRN}publish: live — build.txt serves ${LIVE}${OFF}"; exit 0; }
  sleep 10
done
echo "${RED}publish: pushed, but Pages still serves ${LIVE} after 2 min — it usually catches up within a few minutes${OFF}"
