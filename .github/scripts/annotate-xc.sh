#!/bin/bash
# Turns xcodebuild / swift test logs into GitHub annotations: a run's log needs a login, its annotations do not.
# GitHub keeps 10 error annotations a step, so the ten name failures, not a log's first ten error lines (CI run
# 40886265725 named 3 failing cases, seven of its ten lines from one case's sixteen; the same classes on iOS 26.5
# fail 7 cases on a Mac and give exactly those ten). First one line for each failed test case, in the order the log
# meets them (its first failure line, which says where and why: for a case that ran past its time allowance, the line
# that says so; a case with none, lost in a crash or a hang or only listed under "Failing tests:", by the line that
# names it), then the lines that fail the run outside any case
# (compile errors, xcodebuild's own, the reasons under "Testing failed:", SwiftPM's line for a crashed test process),
# then the cases' other failure lines while room is left. Notices are counted apart from errors: one per test log says
# how many tests ran, failed (with their failure lines) and were skipped, and up to three more name the failed cases
# with their counts of failure lines (about 35 names fit; the last notice says how many more there are).
# A swift test log is read as SwiftPM wrote it: SwiftPM passes the test process's output on through its standard
# output, which is buffered and goes out a whole buffer at a time (its size the descriptor's st_blksize: 16384 bytes
# into a pipe, as in CI's 2>&1 | tee, 4096 into a file), while its build lines and the line it writes for a crashed
# test process go to standard error at once (its closing "Note: Some test targets reported failures:" goes out on
# standard output, after the rest of the test output). So when that process crashes, SwiftPM's "error: Process
# '<xctest> <bundle>' exited with unexpected signal code N" lands after the last whole buffer of the test output and
# before the rest, and in a 2>&1 log that line can start inside another, whose rest is the next line (SwiftPM 6.4.2:
# "Test Case '-[M.C testB_pa" then its line, and on the next "sses]' passed (0.000 seconds).").
# The polled waits of FPUITests (WaitDiagnostics.swift) print `FPWATCH` lines when a wait went 5 s or more without a
# poll: a head line for each capture of the main thread's stack (at 5, 15 and 30 s of one silence) saying where the
# poll loop stood (`in ok()`: its condition was awaiting, as a page read, and the main thread may have been free;
# `between polls`: the main thread did not come back to the loop), the capture's frames, and a `back after` line once
# the wait polls again. Passing runs print them too, so one more notice (title "poll silences") says how many silences
# the log holds, the longest three with their case, wait and place, and the longest one's first frames, in 1500
# characters at most; it never counts as a failure. WaitDiagnosticsTests' silences are made on purpose and left out.
# Usage: annotate-xc.sh [--silences] LOG...  (a missing log is skipped; always exits 0; --silences prints that notice
# alone, for a run that passed)
# Test: bash .github/scripts/annotate-xc-test.sh
mode=all
if [ "$1" = "--silences" ]; then mode=silences; shift; fi
logs=()
for f in "$@"; do [ -f "$f" ] && [ -r "$f" ] && logs+=("$f"); done
[ ${#logs[@]} -gt 0 ] || exit 0

# awk prints "kind<US>title<US>text" lines (kind E = error, N = notice, W = the silences' notice); the loop below
# formats them.
read -r -d '' pick <<'AWK'
# A case's key is Class.method, whichever way the log names it: -[Module.Class method], Module.Class/method(),
# Class.method() (with anything after it).
function key(s,   n, p, sp) {
  if (s ~ /^-\[/) {
    sub(/^-\[/, "", s); sub(/\].*$/, "", s)
    sp = index(s, " "); if (sp) s = substr(s, 1, sp - 1) "." substr(s, sp + 1)
  } else sub(/[ \t(].*$/, "", s)
  gsub(/\//, ".", s)
  n = split(s, p, ".")
  return n >= 2 ? p[n - 1] "." p[n] : s
}
function mark(k) { if (!(k in seen)) { seen[k] = 1; order[++nc] = k; cfile[k] = file } }
# Evidence that a case failed: its failed line, xcodebuild's list, a start with no end, a failure line naming it.
function failed(k, t) { mark(k); hard[k] = 1; if (!(k in named)) named[k] = t }
# A failure line of a case; one met inside a case without naming it (a fatal error) counts once the case fails.
function issue(k, t, definite) {
  mark(k); if (definite) hard[k] = 1
  if (!(k in first)) first[k] = t
  nis[k]++; line[++nl] = t; lcase[nl] = k
}
function lost(k) {
  if (k == "") return
  gone[k] = 1
  failed(k, "Test Case '" sname[k] "' started and never finished (a crash, a hang or the end of the log)")
}
function ran(k) { if (!(k in st)) { st[k] = 1; nran[file]++ } }
function run(t) { if (!(t in rseen)) { rseen[t] = 1; rl[++nr] = t } }
# Where SwiftPM's crash line starts in s (its last "error: Process '", which runs to the end of s), or 0.
function spm(s,   i, p) {
  p = 0
  while ((i = index(substr(s, p + 1), "error: Process '")) > 0) p += i
  return (p && substr(s, p) ~ /^error: Process '[^']*' exited with unexpected signal code [0-9]+$/) ? p : 0
}
function out(kind, title, text) { print kind US title US text }
function watch(   id, rest, k, sk, n, f, t, m, at) {
  id = $2; rest = substr($0, length("FPWATCH " id " ") + 1)
  n = split(id, f, "."); sk = file " " f[1] "." f[2] "." f[3]; k = (n >= 4) ? f[4] + 0 : 0
  if (rest ~ /^silent [0-9.]+ s( [^|]*)? \| /) {
    m = split(rest, f, " [|] ")
    # WaitDiagnosticsTests holds its main thread and its condition on purpose: not evidence, so not in the notice.
    if (key(f[2]) ~ /^WaitDiagnosticsTests\./) return
    if (!(sk in slen)) { sorder[++ns] = sk; slen[sk] = 0 }
    ncap++; t = substr(rest, 8) + 0; if (t > slen[sk]) slen[sk] = t
    at = f[1]; sub(/^silent [0-9.]+ s ?/, "", at)
    if (!(sk in sfirst) || k < sfirst[sk]) {
      sfirst[sk] = k; splace[sk] = at
      scase[sk] = key(f[2]); swait[sk] = f[3]; sfrom[sk] = f[4]; sub(/^from /, "", sfrom[sk]); sub(/ into the wait$/, "", sfrom[sk])
    } else if (at != "" && at != splace[sk] && index(splace[sk], ", then " at) == 0) splace[sk] = splace[sk] ", then " at
    return
  }
  if (!(sk in slen)) return
  if (n == 3) {
    if (match(rest, /^back after [0-9.]+ s/)) { t = substr(rest, 12) + 0; if (t > slen[sk]) slen[sk] = t }
    return
  }
  if (k != sfirst[sk]) return
  if (rest ~ /^#[0-9]+ /) { t = rest; sub(/ 0x[0-9a-fA-F]+ /, " ", t); if (length(t) > 160) t = substr(t, 1, 157) "..."; sfr[sk] = sfr[sk] (sfr[sk] == "" ? "" : " | ") t }
  else sfr[sk] = rest
}
# The silences' notice: how many, the longest three (case, wait, place, length), the longest one's first capture's
# frames. A silence counts the time the wait's condition awaited (`in ok()`), not only the main thread's.
function silences(   i, j, m, b, top, msg, rest, nfr, fr, add) {
  if (!ns) return
  for (i = 1; i <= ns; i++) used2[i] = 0
  for (j = 1; j <= 3 && j <= ns; j++) {
    b = 0; for (i = 1; i <= ns; i++) if (!used2[i] && (!b || slen[sorder[i]] > slen[sorder[b]])) b = i
    used2[b] = 1; top[j] = sorder[b]; m = j
  }
  msg = pl(ns, "silence") " of 5 s or more between two polls of a wait (" pl(ncap + 0, "capture") \
    "; \"in ok()\" is time the wait's condition awaited, as a page read); the longest: " sdesc(top[1])
  rest = ""
  for (j = 2; j <= m; j++) rest = rest (j == 2 ? "; then: " : "; ") sdesc(top[j])
  nfr = sfr[top[1]] == "" ? 0 : split(sfr[top[1]], fr, " [|] ")
  if (!nfr) { nfr = 1; fr[1] = "no frames" }
  add = "; its first capture:"
  for (i = 1; i <= nfr; i++) {
    if (length(msg) + length(add) + length(fr[i]) + 3 + length(rest) > 1500) break
    msg = msg add " " fr[i]; add = " |"
  }
  out("W", "poll silences", msg rest)
}
function sdesc(sk) {
  return sprintf("%.1f s", slen[sk]) (splace[sk] == "" ? "" : " " splace[sk]) " in " scase[sk] " " swait[sk] ", from " \
    sfrom[sk] " into it"
}
function pl(n, word) { return n " " word (n == 1 ? "" : "s") }

BEGIN { US = sprintf("%c", 31); limit = 10 }
FNR == 1 {
  lost(cur); cur = ""; sect = ""; held = ""
  file = FILENAME; sub(/.*\//, "", file); fname[++nf] = file
}
{ gsub(/\r/, "") }
# SwiftPM's crash line is the run's wherever it lands, and a line it split is read whole.
held != "" { $0 = held $0; held = "" }
{ p = spm($0); if (p) { run(substr($0, p)); held = substr($0, 1, p - 1); next } }
/^Failing tests:[ \t]*$/ { sect = "listed"; tlog[file] = 1; next }
/^Testing failed:[ \t]*$/ { sect = "reasons"; tlog[file] = 1; next }
sect != "" && /^[ \t]+[^ \t]/ {
  t = $0; sub(/^[ \t]+/, "", t); sub(/[ \t]+$/, "", t)
  if (sect == "reasons") run("Testing failed: " t)
  else if (t !~ /:$/) failed(key(t), "Failing tests: " t)
  next
}
{ sect = "" }
/^Test Suite '/ || /^\*\* TEST / { tlog[file] = 1 }
# The waits' watchdog (WaitDiagnostics.swift): "FPWATCH P.W.S.K silent 5.1 s between polls | case | wait "words" line N |
# from 0.3 s into the wait | capture K of 3 at most", then "FPWATCH P.W.S.K #i 0x... frame" (or "capture failed: ..."), and
# "FPWATCH P.W.S back after 6.21 s". P.W.S (process, wait, silence) is one silence; none of these is a failure line.
/^FPWATCH [0-9]+\.[0-9]+\.[0-9]+[ .]/ { watch(); next }
/^Test Case '-\[[^]]+\]' / {
  match($0, /^Test Case '-\[[^]]+\]' /)
  name = substr($0, 12, RLENGTH - 13); k = key(name); rest = substr($0, RLENGTH + 1)
  tlog[file] = 1; ran(k)
  if (rest ~ /^started/) { if (cur != k) lost(cur); cur = k; sname[k] = name; next }
  # A case past its time allowance (xcodebuild -test-timeouts-enabled): this line is why it failed, whatever follows.
  # It names the case and moves nothing: xcodebuild then ends the test process (89 s later on the Mac) and restarts it
  # for the cases after this one, so a case still running then never finished and the restart line counts for it, as
  # for a crash; one whose passed line came first (a lone case's log) leaves the restart line to the run.
  if (rest ~ /^exceeded execution time allowance/) { sname[k] = name; issue(k, $0, 1); next }
  if (rest ~ /^failed/) failed(k, $0)
  else if (rest ~ /^skipped/) nskip[file]++
  if (cur == k) cur = ""
  next
}
# A failure line that names no case counts for the case running: a crash's fatal error (xcodebuild prints it twice,
# the second with a timestamp) and xcodebuild's "Restarting after unexpected exit, crash, or test timeout; summary will
# include totals from previous launches." after it (Xcode 27.2's names no case: a real crash on iOS 26.5).
/(^|: )error: |xcodebuild: error|Fatal error|unexpected exit/ {
  if (match($0, /error: -\[[^]]+\]/)) issue(key(substr($0, RSTART + 7, RLENGTH - 7)), $0, 1)
  else if (cur != "") issue(cur, $0, 0)
  else run($0)
}
END {
  lost(cur)
  silences()
  if (mode == "silences") exit
  n = 0
  for (i = 1; i <= nc; i++) {
    k = order[i]; if (!(k in hard)) continue
    fc[++nfc] = k; fcases[cfile[k]]++; flines[cfile[k]] += nis[k]; if (k in gone) ngone[cfile[k]]++
    if (n < limit) { t = (k in first) ? first[k] : named[k]; out("E", "", t); used[t] = 1; n++ }
  }
  for (i = 1; i <= nr && n < limit; i++) if (!(rl[i] in used)) { out("E", "", rl[i]); used[rl[i]] = 1; n++ }
  for (i = 1; i <= nl && n < limit; i++) {
    t = line[i]; if (!(lcase[i] in hard) || (t in used)) continue
    out("E", "", t); used[t] = 1; n++
  }
  for (i = 1; i <= nf; i++) {
    f = fname[i]; if (!(f in tlog)) continue
    if (nran[f] + fcases[f] == 0) { out("N", "test counts", f ": no test ran"); continue }
    msg = f ": " pl(nran[f] + 0, "test") " ran, " (fcases[f] + 0) " failed (" pl(flines[f] + 0, "failure line") "), "
    msg = msg (nskip[f] + 0) " skipped"
    if (ngone[f]) msg = msg ", " ngone[f] " never finished"
    out("N", "test counts", msg)
  }
  if (!nfc) exit
  msg = pl(nfc, "failed test case") ", failure lines in brackets: "; sep = ""; notes = 0
  for (i = 1; i <= nfc; i++) {
    k = fc[i]
    item = k ((k in gone) ? " (never finished)" : (nis[k] ? " (" nis[k] ")" : ""))
    if (sep != "" && length(msg) + length(item) > 840) {
      if (++notes == 3) { msg = msg ", and " (nfc - i + 1) " more (the log names them)"; break }
      out("N", "failed test cases", msg); msg = "(more) "; sep = ""
    }
    msg = msg sep item; sep = ", "
  }
  out("N", "failed test cases", msg)
}
AWK

awk -v mode="$mode" "$pick" "${logs[@]}" | while IFS=$'\037' read -r kind title text; do
  # An error line keeps 1500 characters: a wait of FPUITests that runs out adds a bracket of numbers to its words
  # (WaitDiagnostics.swift; test08's under CI's bounds was 750 characters, about 1400 at the most each part can take).
  case $kind in E|W) text=${text:0:1500} ;; *) text=${text:0:900} ;; esac
  text=${text//%/%25}
  case $kind in
    E) printf '::error::%s\n' "$text" ;;
    N|W) printf '::notice title=%s::%s\n' "$title" "$text" ;;
  esac
done
exit 0
