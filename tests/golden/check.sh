#!/bin/bash
# The coach's golden checks (plan tasks C2 and C3; build 61's P6); exit 1 on any drift.
#
#   tests/golden/check.sh              the coach's HTML, the page-built models, and FPCore decoding them
#   SKIP_SWIFT=1 tests/golden/check.sh the page's checks only (no Swift toolchain)
#
# 1. coach-html.js: md(), the %% blocks, PLAN CHANGES, pills, whole chats, and the Coach hub and connect
#    screen draw what the page drew before they were rebuilt on models (coach-html.json).
# 2. dump-coach.js --check: the coach models the page builds now equal FPCore's fixtures
#    (ios/App/FPKit/Tests/FPCoreTests/Fixtures/coach); `node tests/golden/dump-coach.js` rewrites them.
# 3. dump-coach-home.js --check: the Coach home and tab bar models equal Fixtures/{coachHome,tabs}'s
#    page-built files (`node tests/golden/dump-coach-home.js` rewrites them), and the chat built under the
#    tabs shell equals Fixtures/coach (one CoachModel whichever host draws it).
# 4. dump-meta-row.js --check: the Coach hub's meta row as the page lays it out (the label's lines, the avatar
#    tile's width) equals Fixtures/layout/meta-row.json, which CoachHomeViewTests (FPUITests, on a simulator) holds
#    the native row to; `node tests/golden/dump-meta-row.js` (on a Mac) rewrites it. Byte for byte on darwin only:
#    the lines and tiles come from the text's glyph advances, so elsewhere (CI's Linux, where spec 126 runs the same
#    check) it holds what no text rasterizer decides, the cases, the row's computed styles and its boxes, the row's
#    flex items among them.
# 5. dump-settings.js --check: the native Settings models the page builds in the states of its FILES equal Fixtures/settings
#    (`node tests/golden/dump-settings.js` rewrites them; kinds.json there is written by hand).
# 6. dump-progress.js --check: the native Progress screens and pages the page builds in the states of tests/lib/progress-states.js
#    equal Fixtures/progress (`node tests/golden/dump-progress.js` rewrites them; typed/ there is written by hand).
# 7. dump-log.js --check: the native Log's models, pages and forms the page builds in the states of tests/lib/log-states.js
#    equal Fixtures/log (`node tests/golden/dump-log.js` rewrites them; typed/ there is written by hand).
# 8. dump-workout.js --check: the native workouts the page builds in the states of tests/lib/workout-states.js equal
#    Fixtures/workout (`node tests/golden/dump-workout.js` rewrites them; typed/ there is written by hand).
# 9. dump-programme.js --check: what the page answers about the programme (every week, one exercise, a list to choose from, a
#    filed workout) equals Fixtures/programme (`node tests/golden/dump-programme.js` rewrites them).
# 10. swift test: CoachModelTests, BlocksTests, CoachHomeModelTests, TabsModelTests and SettingsModelTests decode every
#    fixture with FPCore.
set -e
cd "$(dirname "$0")/../.."
if [ ! -d tests/node_modules/playwright ]; then (cd tests && npm install --no-fund --no-audit); fi
node tests/golden/coach-html.js
node tests/golden/dump-coach.js --check
node tests/golden/dump-coach-home.js --check
node tests/golden/dump-meta-row.js --check
node tests/golden/dump-settings.js --check
node tests/golden/dump-progress.js --check
node tests/golden/dump-log.js --check
node tests/golden/dump-workout.js --check
node tests/golden/dump-programme.js --check
if [ "${SKIP_SWIFT:-}" = "1" ] || ! command -v swift >/dev/null 2>&1; then echo "swift: skipped"; exit 0; fi
flags=()
# Inside iCloud Drive SwiftPM cannot sign the test bundle unless .build lives outside it (FPKit README).
case "$PWD" in
  *"/Documents/"*|*"Mobile Documents"*) [ -L ios/App/FPKit/.build ] || flags+=(--disable-get-task-allow-entitlement) ;;
esac
swift test --package-path ios/App/FPKit --filter 'CoachModelTests|BlocksTests|CoachHomeModelTests|TabsModelTests|SettingsModelTests' ${flags[@]+"${flags[@]}"}
echo "golden: the coach's HTML, the page's models and FPCore agree"
