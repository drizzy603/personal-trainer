#!/bin/bash
# PLUGIN-CALLBACK (build 63 round C, C-N4; the review's N-R4): a callback method's final answer releases its call only
# after Capacitor stored it.
#
#   tests/tools/plugin-callback/run.sh                    # the tree's ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift
#   tests/tools/plugin-callback/run.sh <plugin.swift>     # another plugin file, e.g. the one before the fix:
#   git show ac43789:ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift > /tmp/plugin-ac43789.swift
#   tests/tools/plugin-callback/run.sh /tmp/plugin-ac43789.swift      # exit 1, LEAK
#
# The plugin file is compiled as it is (never a copy edited) with main.swift against CapacitorStandIn.swift, a module
# named Capacitor that keeps CapacitorBridge.handleJSCall's order: on the bridge's serial queue, ONE block performs the
# plugin's @objc method, then reads keepAlive and saves the call (Capacitor 8.3.1, CapacitorBridge.swift 507-536). Every
# case (a refusal at once, no host, a host's error, a refusal a turn later, live answers then a final, a Stop right
# behind its fetch, and round D's two releases: a host's CancellationError at once, or after a live answer) runs under
# three timings of what the main thread does around that block, so the race happens on demand: `gap` runs main between
# the keepAlive read and the save (a final or a release there leaks), `before` between the method and the read, `none`
# as Capacitor runs it. It passes when no call is stored after its final answer, each call had one final answer after
# its live answers (a released call none: its live answers only, nothing after the release), none was rejected, and the
# host heard the calls in the page's order.
#
# Built for Mac Catalyst on this Mac (the plugin imports UIKit and WebKit) into
# ~/Library/Caches/FPKit/<checkout>/plugin-callback/<the plugin file's hash> (<checkout>: "main" or the worktree's folder
# name); nothing built lands in the tree. Before it runs it reads node_modules/@capacitor/ios: another version than
# 8.3.1, or a handleJSCall whose perform / keepAlive / saveCall order is not found, is said loudly at the start and the
# end, and a run that passed then exits 3 (the stand-in mirrors 8.3.1, so its pass says nothing of that Capacitor).
# Exit 0: passed against 8.3.1; 1: a case failed (LEAK names a call stored after its final answer); 2: bad arguments or
# a build that failed; 3: passed, but the installed Capacitor is not the one the stand-in mirrors. Not a CI step.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
REPO=$(cd "$HERE/../../.." && pwd)
MIRRORS=8.3.1
PLUGIN=${1:-$REPO/ios/App/CapApp-SPM/Sources/CapApp-SPM/TrovoShellPlugin.swift}
[ $# -le 1 ] && [ -r "$PLUGIN" ] || { echo "usage: $0 [<TrovoShellPlugin.swift>] (no readable file at ${PLUGIN})" >&2; exit 2; }

# the installed Capacitor: its version, and handleJSCall's order (perform, then the keepAlive read and the save, in one block)
CAP=${PLUGIN_CALLBACK_CAPACITOR:-$REPO/node_modules/@capacitor/ios}   # (the variable: another @capacitor/ios folder to read)
loud=""
ver=$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["version"])' "$CAP/package.json" 2>/dev/null || echo "")
if [ -z "$ver" ]; then
  loud="cannot read node_modules/@capacitor/ios/package.json: the installed Capacitor's version is unknown"
elif [ "$ver" != "$MIRRORS" ]; then
  loud="node_modules/@capacitor/ios is $ver, but CapacitorStandIn.swift mirrors $MIRRORS's handleJSCall"
fi
order=$(python3 - "$CAP/Capacitor/Capacitor/CapacitorBridge.swift" <<'EOF' 2>&1
import re, sys
try:
    src = open(sys.argv[1], encoding='utf-8').read()
except OSError as e:
    print('cannot read CapacitorBridge.swift (%s)' % e.strerror); sys.exit(0)
m = re.search(r'\n    func handleJSCall\(call: JSCall\) \{(.*?)\n    \}\n', src, re.S)
if not m:
    print('no handleJSCall(call: JSCall) in CapacitorBridge.swift'); sys.exit(0)
body, start = m.group(1), src[:m.start(1)].count('\n') + 1
steps = ['dispatchQueue.async {', 'plugin.perform(selector, with: pluginCall)', 'if pluginCall.keepAlive {', 'self?.saveCall(pluginCall)']
at, lines = 0, []
for s in steps:
    i = body.find(s, at)
    if i < 0:
        print('handleJSCall has no "%s" after the step before it' % s); sys.exit(0)
    lines.append(start + body[:i].count('\n')); at = i + len(s)
between = body[body.find(steps[1]):at]
if between.count('\n') > 3 or 'async' in between:
    print('handleJSCall does more between perform and saveCall than 8.3.1 (lines %d-%d)' % (lines[1], lines[3])); sys.exit(0)
print('ok %d %d %d %d' % tuple(lines))
EOF
)
case "$order" in
  ok\ *) set -- $order; orderline="handleJSCall: one block on dispatchQueue (line $2), perform (line $3), keepAlive read (line $4), saveCall (line $5)" ;;
  *) loud="${loud:+$loud; }$order"; orderline="" ;;
esac
banner() {
  [ -n "$loud" ] || return 0
  echo "################################################################################"
  echo "## PLUGIN-CALLBACK WARNING: $loud."
  echo "## The stand-in's order may no longer be Capacitor's: re-read CapacitorBridge.handleJSCall and"
  echo "## update tests/tools/plugin-callback/CapacitorStandIn.swift (and its comment) before trusting a pass."
  echo "################################################################################"
}
banner
echo "plugin-callback: Capacitor ${ver:-unknown} (the stand-in mirrors $MIRRORS)${orderline:+; $orderline}"

# the build: outside the tree, one folder per plugin file
. "$REPO/tests/tools/simlock.sh"
tree=$(cd "$REPO" && fp_tree_name)
hash=$(shasum -a 256 "$PLUGIN" | cut -c1-12)
OUT="$HOME/Library/Caches/FPKit/$tree/plugin-callback/$hash"
mkdir -p "$OUT" || { echo "cannot make $OUT" >&2; exit 2; }
cp "$PLUGIN" "$OUT/TrovoShellPlugin.swift"
echo "plugin-callback: the plugin $PLUGIN (sha256 $hash), built in $OUT"
T=$(uname -m)-apple-ios17.0-macabi
SDK=$(xcrun --sdk macosx --show-sdk-path)
FW="$SDK/System/iOSSupport/System/Library/Frameworks"
build() {
  xcrun swiftc -target "$T" -sdk "$SDK" -swift-version 5 -parse-as-library -emit-library -emit-module -module-name Capacitor \
    -module-cache-path "$OUT/mc" -F "$FW" -o "$OUT/libCapacitor.dylib" -emit-module-path "$OUT/Capacitor.swiftmodule" \
    -Xlinker -install_name -Xlinker @rpath/libCapacitor.dylib "$HERE/CapacitorStandIn.swift" &&
  xcrun swiftc -target "$T" -sdk "$SDK" -swift-version 5 -module-cache-path "$OUT/mc" -F "$FW" -I "$OUT" -L "$OUT" -lCapacitor \
    -Xlinker -rpath -Xlinker @executable_path -o "$OUT/harness" "$OUT/TrovoShellPlugin.swift" "$HERE/main.swift"
}
if ! build > "$OUT/build.log" 2>&1; then
  grep -E 'error:' "$OUT/build.log" | head -20
  echo "plugin-callback: the build failed ($OUT/build.log)"
  exit 2
fi
"$OUT/harness"
r=$?
banner
if [ $r -eq 0 ] && [ -n "$loud" ]; then
  echo "plugin-callback: passed against the stand-in, but it mirrors Capacitor $MIRRORS, not the one installed: exit 3"
  exit 3
fi
exit $r
