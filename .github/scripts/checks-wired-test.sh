#!/bin/bash
# Checks that the checks once run only by hand are wired into CI: launch-safety.py and stream-fixtures.py --check in
# the Tool checks workflow (.github/workflows/tools.yml: one Linux job, triggered on every path either reads), and
# plugin-callback/run.sh in the iOS build workflow's build job (the one job with Xcode and npm ci), its folder among that
# workflow's paths. Reads both workflows with the image's own Ruby, as fpkit-parts.sh does. Exit 0 = every check
# passed, 1 = one failed.
# Usage: bash .github/scripts/checks-wired-test.sh [REPO]   (REPO: the checkout to read, the one this file is in by
#                                                           default)
set -u
here=$(cd "$(dirname "$0")" && pwd)
repo=${1:-$(cd "$here/../.." && pwd)}
tools=$repo/.github/workflows/tools.yml
ios=$repo/.github/workflows/ios-build.yml
checks=0
failures=0

err=$(mktemp) || exit 2
trap 'rm -f "$err"' EXIT

ok() { checks=$((checks + 1)); }
bad() { checks=$((checks + 1)); failures=$((failures + 1)); echo "FAIL: $1"; }

# results FILE WHICH: one line per check of that workflow, in order, "ok" or the failure (Ruby's own errors go to
# $err). WHICH: tools (four checks) or ios (three). YAML 1.1 reads the key `on` as true, so the triggers are
# w[true] || w["on"].
results() {
  ruby -ryaml -e '
    which = ARGV[1]
    n = which == "tools" ? 4 : 3
    begin
      w = YAML.safe_load(File.read(ARGV[0]), aliases: true)
    rescue Exception => e
      n.times { puts "does not parse (#{e.message.lines.first.to_s.strip})" }
      exit 0
    end
    w = {} unless w.is_a?(Hash)
    on = w[true] || w["on"]
    on = {} unless on.is_a?(Hash)
    paths = lambda do |ev|
      e = on[ev]
      e.is_a?(Hash) && e["paths"].is_a?(Array) ? e["paths"] : nil
    end
    need = lambda do |ev, want|
      have = paths.call(ev)
      next "no #{ev}.paths" unless have
      missing = want - have
      missing.empty? ? "ok" : "#{ev}.paths lacks #{missing.join(", ")}"
    end
    jobs = w["jobs"].is_a?(Hash) ? w["jobs"] : {}
    runs = lambda do |job|
      steps = job.is_a?(Hash) && job["steps"].is_a?(Array) ? job["steps"] : []
      steps.map { |s| s.is_a?(Hash) ? s : {} }
    end
    if which == "tools"
      want = ["python3 tests/tools/launch-safety.py", "python3 ios/App/FPKit/Tools/stream-fixtures.py --check"]
      linux = jobs.values.select { |j| j.is_a?(Hash) && j["runs-on"] == "ubuntu-latest" }
      hit = linux.any? do |j|
        lines = runs.call(j).map { |s| s["run"].to_s.lines.map(&:strip) }.flatten
        want.all? { |l| lines.include?(l) }
      end
      puts(hit ? "ok" : (linux.empty? ? "no job on ubuntu-latest" :
        "no ubuntu-latest job runs both \"#{want.join("\" and \"")}\""))
      ten = ["tests/tools/**", "tests/*.sh", "test-native.sh", "screenshots/*.py", "screenshots/*.sh",
             "ios/App/App/AppDelegate.swift", "ios/App/FPKit/Sources/FPHost/StoreAttach.swift",
             "ios/App/FPKit/Tools/**", "ios/App/FPKit/Tests/FPCoreTests/Fixtures/stream/**",
             ".github/workflows/tools.yml"]
      puts need.call("push", ten)
      puts need.call("pull_request", ten)
      br = on["push"].is_a?(Hash) ? on["push"]["branches"] : nil
      puts(br == ["main", "next"] ? "ok" : "push.branches is #{br.inspect}, not [main, next]")
    else
      steps = runs.call(jobs["build"])
      at = steps.index { |s| s["run"].to_s.strip == "tests/tools/plugin-callback/run.sh" }
      after = ["Install npm deps", "Select the Xcode the app ships with"]
      if at.nil?
        puts "no jobs.build step runs tests/tools/plugin-callback/run.sh"
      else
        late = after.reject { |name| i = steps.index { |s| s["name"] == name }; i && i < at }
        puts(late.empty? ? "ok" : "the plugin-callback step is not after #{late.join(" and ")}")
      end
      puts need.call("push", ["tests/tools/plugin-callback/**"])
      puts need.call("pull_request", ["tests/tools/plugin-callback/**"])
    end' "$1" "$2" 2> "$err"
}

# judge NAME COUNT OUT: COUNT checks from OUT's lines, each "ok" or what failed; a line missing is Ruby's first error.
judge() {
  local name=$1 i line why
  why="no answer from ruby: $(LC_ALL=C grep -v '^Ignoring ' "$err" | head -1)"
  i=1
  while [ "$i" -le "$2" ]; do
    line=$(printf '%s\n' "$3" | sed -n "${i}p")
    if [ "$line" = ok ]; then ok; else bad "$name: ${line:-$why}"; fi
    i=$((i + 1))
  done
}

# 1-4: the Tool checks workflow.
if [ -f "$tools" ]; then
  judge tools.yml 4 "$(results "$tools" tools)"
else
  bad "tools.yml: no such workflow"
  bad "tools.yml: no push.paths (no such workflow)"
  bad "tools.yml: no pull_request.paths (no such workflow)"
  bad "tools.yml: no push.branches (no such workflow)"
fi

# 5-7: the iOS build workflow.
if [ -f "$ios" ]; then
  judge ios-build.yml 3 "$(results "$ios" ios)"
else
  bad "ios-build.yml: no such workflow"
  bad "ios-build.yml: no push.paths (no such workflow)"
  bad "ios-build.yml: no pull_request.paths (no such workflow)"
fi

echo "checks-wired-test: $checks checks, $failures failed"
[ "$failures" -eq 0 ]
