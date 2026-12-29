// Shared Playwright harness for the Fitness Programmer JS regression suites.
//
// Serves the repo root over local HTTP (the OTA loader is capacitor:-only, so
// it stays dormant), seeds localStorage from seed-dump.json before the page
// scripts run, and — when opts.native is set — installs a mock Capacitor
// bridge so the watch/widget code paths run as they would inside the shell.
//
// Store matrix (plan task S4): with opts.store = 'shadow', or STORE=shadow in
// the environment (./tests/run.sh passes it through), every document starts
// as it does in a build 60 shell: the flag window.__ktStore, a JS reference of
// the native store answering the KT1 prompt channel (lib/ktstore-mock.js), and
// the shipped facade itself (ios/App/FPKit/Sources/FPStore/Resources/ktstore.js),
// all before the seed and the page's own scripts. app.close() then checks for
// drift: the store, WebKit and what the page reads must hold the same values.
//
// Shell contracts (plan task C3): opts.shell, or FP_SHELL_INERT=1 for every
// native boot that names none, runs the page under a shell's flag
// window.__FP_SHELL and a TrovoShell mock (see shellMock at the end of this
// file). The two are independent and combine: STORE=shadow FP_SHELL_INERT=1
// is build 60 with no native screen up (the native copy in shadow under the
// flag and TrovoShell), and opts.store with opts.shell does the same for one
// boot. The store's scripts go first (everything after writes through the
// facade), the shell's last, after the native mock and opts.init. A spec that
// sets window.__FP_SHELL or a TrovoShell itself in opts.init names
// shell: 'none', so FP_SHELL_INERT=1 never paints the inert flag over its own.
//
// Build 61 (plan task P1): seven shell variants (build 60's none, inert and coach byte for byte; 61's
// inert61, coach61, tabs and tabsWeb, contract 2.1's strings verbatim), SHELL_METHODS {60, 61} (the
// TrovoShell methods each binary registers), FP_SHELL_INERT=1 (inert61) or =60 (build 60's inert), a mock
// that models the shell's scene (it outlives the document in sessionStorage: the negotiation with the
// dependency rule, the fallback, the funnel, the bar, sheets, setSwitch, status), MOCK_RULES (the mock's
// rules as one self-contained function, run by the page's mock and exported to Node), BASE_PAGE() (the
// page before the tabs half, 91708ae), and the boot options html, clock, shellMethods and pageErrors.
// A boot under a 61 flag fails at close() on any page error unless it passes pageErrors: 'allow'. A spec
// marked `// fp-spec: self-shelled` in its first five lines must name the shell on every native boot.
//
// Build 63 (typing replies, lane P5): three more variants, coach63 and tabs63 (61's coach61 and tabs with features:
// ['stream'] and shell '63') and off63 (63's binary with the stream off: coach61's screens, shell '63', no features),
// SHELL_METHODS['63'] (61's 14 and coachFetch, coachCancel, coachLive) for any flag that lists features or names a
// shell of 63 or later, and the mock's coachFetch, a callback method exactly as Capacitor's (see shellMock). Every
// call is recorded with the key redacted and its options checked against intents.json's messages[].args; under a 63
// flag close() fails on an option that does not fit them or on a callback that threw. FP_SHELL_INERT=1 stays inert61
// (61 and 62 phones run a 63 page by OTA before they install 63) and =60 stays build 60's.
//
// Build 65 (native Settings): two more variants, tabs65 (tabs63 with the piece settings and the row kinds its binary
// draws, shell '65') and tabs65web (the same binary with settings off by the policy file). SHELL_METHODS['65'] is 63's:
// the piece added intents, no message. is61 and is63 are true for both, so their checks at close() hold there too.
//
// Build 66 (native Progress): two more, tabs66 (tabs65 with the piece progress and the block kinds its binary draws,
// shell '66') and tabs66web (the same binary with progress off by the policy file). No message was added.
// Build 67 (native Log): two more, tabs67 (tabs66 with the piece log, its block kinds and form fields, shell '67') and
// tabs67web (the same binary with log off by the policy file). No message was added.
// Build 68 (the native workout): two more, tabs68 (tabs67 with the piece workout, shell '68') and tabs68web (the same
// binary with workout off by the policy file). No message was added. The workout is a layer over Log, not a tab.
//
// Usage in a spec:
//   const { boot, assert, run } = require('../lib/harness');
//   run('my suite', async () => {
//     const app = await boot();
//     try { ... } finally { await app.close(); }
//   });

const http = require('http');
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');
const { chromium } = require('playwright');

const ROOT = path.resolve(__dirname, '..', '..');
const SEED = JSON.parse(fs.readFileSync(path.join(__dirname, '..', 'seed-dump.json'), 'utf8'));
const FACADE = path.join(ROOT, 'ios', 'App', 'FPKit', 'Sources', 'FPStore', 'Resources', 'ktstore.js');
const MOCK = path.join(__dirname, 'ktstore-mock.js');

// 'shadow', or null for the classic run (no shell, no facade).
function storeMode(opts) {
  const m = opts.store !== undefined ? opts.store : (process.env.STORE || '');
  if (!m || m === 'classic') return null;
  if (m !== 'shadow') throw new Error('unknown store mode "' + m + '" (shadow, or nothing for the classic run)');
  return m;
}
let storeScripts = null;
const storeReport = { pages: 0, skipped: 0, writes: 0, fallbacks: 0, drift: 0 };
function loadStoreScripts() {
  if (!storeScripts) {
    storeScripts = { mock: fs.readFileSync(MOCK, 'utf8'), facade: fs.readFileSync(FACADE, 'utf8') };
    process.on('exit', () => {
      console.log('  store: shadow · ' + storeReport.pages + ' page(s) checked, ' + storeReport.skipped + ' without the facade · ' +
        storeReport.writes + ' write(s) mirrored, ' + storeReport.fallbacks + ' fallback(s) · ' + storeReport.drift + ' drift');
    });
  }
  return storeScripts;
}
// store == WebKit == page reads, at browser close (async posts delivered first; a gap the facade noted is
// left to the next document start, which adopts it).
async function storeCheck(page) {
  let r = null;
  for (let t = 0; t < 5; t++) {
    try { r = await page.evaluate(() => (window.__ktMock ? window.__ktMock.check() : null)); } catch (e) { return; }   // the page is gone
    if (!r || r.ok) break;
    await new Promise((z) => setTimeout(z, 100));
  }
  if (!r) return;
  storeReport.pages++;
  if (r.skipped) storeReport.skipped++;
  storeReport.writes += r.writes || 0;
  storeReport.fallbacks += r.fallbacks || 0;
  if (!r.ok) {
    storeReport.drift++;
    console.error('  FAIL  store drift: ' + r.bad.slice(0, 6).join(' | ') + (r.bad.length > 6 ? ' (+' + (r.bad.length - 6) + ' more)' : ''));
    process.exitCode = 1;
  }
}

const MIME = {
  '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json',
  '.png': 'image/png', '.svg': 'image/svg+xml', '.ico': 'image/x-icon',
};

// html: another page text served as /index.html for this boot (opts.html), or null for the repo's own.
function startServer(html) {
  return new Promise((resolve) => {
    const srv = http.createServer((req, res) => {
      let p = decodeURIComponent(req.url.split('?')[0]);
      if (p === '/') p = '/index.html';
      if (html !== null && p === '/index.html') {
        res.writeHead(200, { 'Content-Type': 'text/html' }); res.end(html); return;
      }
      const file = path.join(ROOT, p);
      if (!file.startsWith(ROOT) || !fs.existsSync(file) || fs.statSync(file).isDirectory()) {
        res.writeHead(404); res.end(); return;
      }
      res.writeHead(200, { 'Content-Type': MIME[path.extname(file)] || 'application/octet-stream' });
      fs.createReadStream(file).pipe(res);
    });
    srv.listen(0, '127.0.0.1', () => resolve(srv));
  });
}

// opts.seed        — extra/override localStorage keys (values must be strings)
// opts.native      — mock Capacitor so isNativeIOS() is true
// opts.watchPending — array of JSON strings TrovoWatch.getPendingSessions returns
// opts.page        — extra browser.newPage options (viewport, hasTouch, isMobile, deviceScaleFactor…)
// opts.init        — a script (string or function) that runs before the page's own scripts
// opts.store       — 'shadow': the build 60 shell's storage (flag, mock native store, shipped facade);
//                    'classic' or false: none, whatever STORE says. Default: process.env.STORE.
// opts.storeCheck  — false skips the drift check at close (a spec that leaves a difference on purpose)
// opts.shell       — the shell contract: 'none', 'inert', 'coach', 'inert61', 'coach61', 'tabs', 'tabsWeb', 'coach63',
//                    'tabs63', 'off63', 'tabs65', 'tabs65web', 'tabs66', 'tabs66web', 'tabs67', 'tabs67web', 'tabs68', 'tabs68web', 'tabs69', 'tabs69web' or a flag object (SHELLS, shellFlag below). Default for a native boot:
//                    FP_SHELL_INERT=1 'inert61', FP_SHELL_INERT=60 'inert', else 'none'. Combines with opts.store.
// opts.shellMethods — the TrovoShell methods the mock registers (default SHELL_METHODS['63'] for a flag that lists
//                    features or names a shell of 63 or later, SHELL_METHODS['61'] for one whose binary names tabs,
//                    else SHELL_METHODS['60']): a 60 TrovoShell under a 61 flag, say, or 61's under a 63 flag.
// opts.shellArgs   — 'allow': a boot under a 63 flag closes even when a call's options broke intents.json's args or a
//                    callback threw (by default close() throws).
// opts.html        — another page text served as /index.html for this boot: a string, or a function of the page's
//                    own text (an OTA switch such as FP_TABS=false, a page whose main script throws, BASE_PAGE()).
// opts.clock       — {time}: Playwright's clock installed before the page loads (page.clock.runFor / fastForward).
// opts.pageErrors  — 'allow': a boot under a 61 flag closes even when the page threw (by default close() throws).
async function boot(opts = {}) {
  if (opts.native && (opts.shell === undefined || opts.shell === null) && selfShelled()) {
    throw new Error('this spec is marked fp-spec: self-shelled, so every native boot names its shell (opts.shell)');
  }
  const store = storeMode(opts);
  const shell = shellFlag(opts);   // the shell contract this boot runs under (opts.shell, FP_SHELL_INERT): see shellMock
  const html = opts.html === undefined || opts.html === null ? null
    : String(typeof opts.html === 'function' ? opts.html(fs.readFileSync(path.join(ROOT, 'index.html'), 'utf8')) : opts.html);
  const srv = await startServer(html);
  const port = srv.address().port;
  const browser = await chromium.launch();
  const page = await browser.newPage(Object.assign({ viewport: { width: 390, height: 844 } }, opts.page || {}));
  const errors = [];
  page.on('pageerror', (e) => errors.push(String(e)));

  // Nothing leaves the machine: only the local server answers.
  await page.route('**/*', (route) => {
    if (route.request().url().includes('127.0.0.1')) return route.continue();
    return route.abort();
  });

  // The store's document-start scripts come first, as StoreAttach injects them: everything after (the seed,
  // opts.init, the shell mock, the page) reads and writes localStorage through the facade.
  if (store) {
    const s = loadStoreScripts();
    await page.addInitScript({ content: s.mock });
    await page.addInitScript({ content: s.facade });
    await page.addInitScript({ content: 'window.__ktMock && window.__ktMock._afterFacade();' });
  }

  const seed = Object.assign({}, SEED, opts.seed || {});
  await page.addInitScript(({ seed, native, watchPending }) => {
    // A store spec can stop the re-seed at each load (__ktMock.device({seed:false})): a real relaunch keeps WebKit.
    if (!window.__ktSkipSeed) for (const k of Object.keys(seed)) localStorage.setItem(k, seed[k]);
    if (!native) return;
    window.__mock = { updateContext: [], pending: watchPending || [], listeners: [] };
    const resolved = (v) => () => Promise.resolve(v);
    window.Capacitor = {
      isNativePlatform: () => true,
      getPlatform: () => 'ios',
      Plugins: {
        TrovoWatch: {
          updateContext: (a) => { window.__mock.updateContext.push(a); return Promise.resolve({ sent: true }); },
          getPendingSessions: () => Promise.resolve({ sessions: window.__mock.pending }),
          clearPendingSessions: () => { window.__mock.pending = []; return Promise.resolve({}); },
          isPaired: resolved({ paired: true, installed: true }),
          addListener: (name, fn) => { window.__mock.listeners.push({ name, fn }); return { remove() {} }; },
        },
        TrovoWidget: { updateSummary: resolved({}) },
        TrovoShare: {},
        Haptics: { impact: resolved({}), notification: resolved({}) },
        LocalNotifications: {
          requestPermissions: resolved({ display: 'denied' }),
          checkPermissions: resolved({ display: 'denied' }),
          schedule: resolved({}), cancel: resolved({}),
          getPending: resolved({ notifications: [] }),
        },
        // TrovoHealth deliberately absent — every call site guards for it.
      },
    };
  }, { seed, native: !!opts.native, watchPending: opts.watchPending || [] });
  if (opts.init) await page.addInitScript(opts.init);
  if (shell) {
    const methods = opts.shellMethods || SHELL_METHODS[is69(shell) ? '69' : is68(shell) ? '68' : is67(shell) ? '67' : is66(shell) ? '66' : is65(shell) ? '65' : is63(shell) ? '63' : is61(shell) ? '61' : '60'];
    await page.addInitScript(shellMock, { flag: shell, methods, rules: MOCK_RULES.toString(), args: messageArgs(), timeouts: intentTimeouts() });
  }
  if (opts.clock) await page.clock.install(opts.clock.time !== undefined ? { time: opts.clock.time } : {});

  await page.goto(`http://127.0.0.1:${port}/index.html`, { waitUntil: 'load' });
  await page.waitForFunction(() => typeof window.render === 'function', { timeout: 10000 });

  return {
    page, errors, store, shell,
    // A relaunch of the page in the same browser (sessionStorage, and so the store, survive it).
    reload: async () => {
      await page.reload({ waitUntil: 'load' });
      await page.waitForFunction(() => typeof window.render === 'function', { timeout: 10000 });
    },
    close: async () => {
      let argFaults = null;
      try {
        if (store && opts.storeCheck !== false) await storeCheck(page);
        if (is63(shell) && opts.shellArgs !== 'allow') {
          // every document's (the mock keeps them in the scene's sessionStorage, so a reload's are counted too)
          try { argFaults = await page.evaluate(() => { try { return JSON.parse(sessionStorage.getItem('__fpShellFaults') || 'null'); } catch (e) { return null; } }); } catch (e) { argFaults = null; }
        }
      } finally { await browser.close(); srv.close(); }
      // Under a 63 flag a call whose options do not fit intents.json's args (what the shell would refuse) or a callback
      // that threw (Capacitor swallows it, so nothing else would say) fails the boot.
      if (argFaults && ((argFaults.bad || []).length || (argFaults.cb || []).length)) {
        throw new Error('under a build 63 flag: ' + JSON.stringify(argFaults) + ' (pass shellArgs: \'allow\' if expected)');
      }
      // Under a 61 flag a page error fails the boot: an error thrown only there could stop a 61 phone's boot before
      // the OTA confirm, and the one-strike breaker would reject the staged page for good (kt_ota_rejected).
      if (is61(shell) && opts.pageErrors !== 'allow' && errors.length) {
        throw new Error('page error(s) under a build 61 flag (pass pageErrors: \'allow\' if expected): ' + errors.join(' | '));
      }
    },
  };
}

function assert(cond, msg) {
  if (!cond) throw new Error('ASSERT: ' + msg);
}

// Runs the suite body and reports pass/fail with a non-zero exit on failure.
function run(name, fn) {
  fn().then(
    () => { console.log('  PASS  ' + name); },
    (e) => { console.error('  FAIL  ' + name + ' — ' + (e && e.message || e)); process.exitCode = 1; }
  );
}


// Shell contracts (plan tasks C3 and P1). opts.shell names the one a boot runs under, one variant per contract an
// installable shell speaks:
//   'none'     no flag and no TrovoShell: every shell up to 59, the PWA, the browser (the default);
//   'inert'    build 60's flag with no native screen on: window.__FP_SHELL {v:1, screens:[], binary:['coach']}
//              and the mock (its status says the policy file keeps the chat off, as the published one did until
//              3836ede, 2026-10-13: Settings > About says so);
//   'coach'    build 60: contract v1 with the native Coach chat;
//   'inert61'  build 61, classic root, nothing native;
//   'coach61'  build 61, classic root with build 60's overlay chat;
//   'tabs'     build 61, tab root, everything on (the native bar and the native Coach tab);
//   'tabsWeb'  build 61, tab root with the native Coach tab off (the bar only);
//   'coach63'  build 63, classic root with the overlay chat and typing replies (coach61 + features ['stream']);
//   'tabs63'   build 63, tab root, everything on and typing replies (tabs + features ['stream']);
//   'off63'    build 63's binary with typing replies off (the policy file, a stream verdict, no transport): coach61's
//              screens under shell '63' and no features, TrovoShell with 63's methods;
//   'tabs65'   build 65, tab root, everything on: tabs63 and the native Settings (its flag's settings.kinds names the
//              row kinds the binary draws);
//   'tabs65web' build 65's binary with native Settings off (the policy file): tabs63's screens under shell '65';
//   'tabs66'   build 66, tab root, everything on: tabs65 and the native Progress (its flag's progress.kinds names the
//              block kinds the binary draws);
//   'tabs66web' build 66's binary with native Progress off (the policy file): tabs65's screens under shell '66';
//   'tabs67'   build 67, tab root, everything on: tabs66 and the native Log (its flag's log.kinds and log.fields name
//              the block kinds and the form fields the binary draws);
//   'tabs67web' build 67's binary with native Log off (the policy file): tabs66's screens under shell '67';
//   'tabs68'   build 68, tab root, everything on: tabs67 and the native workout;
//   'tabs68web' build 68's binary with the native workout off (the policy file): tabs67's screens under shell '68';
//   'tabs69'   build 69, tab root, everything on: tabs68 and the native programme;
//   'tabs69web' build 69's binary with the native programme off (the policy file): tabs68's screens under shell '69';
//   or a flag object {v, min, shell, screens, binary?, tabs?, features?, settings?, progress?, log?}.
// The four 61 flags are JSON.parse of contract 2.1's canonical strings, kept verbatim (FPCore's ContractTests hold
// the same strings). FP_SHELL_INERT=1 (tests/run.sh passes it) runs every native boot that names no shell as
// 'inert61', FP_SHELL_INERT=60 as build 60's 'inert'.
// The mock TrovoShell answers hello the way FPCore's Negotiation does (61: with the dependency rule and the fallback,
// MOCK_RULES) and records every call in window.__fpShell (calls, of(name), models()); a spec calls the page as the
// shell does through window.FPScreens.call(name, args) (__fpShell.call). Its status (Settings > About) is
// window.__fpShellStatus when a spec sets one, else FPCore ScreenStatus's shape for the flag: each binary screen on
// when the flag has it, else off by the policy file (61 adds 10.5's fields); reset turns a screen of
// __fpShellStatus back on for the next launch.
const CANONICAL_61 = {
  tabs: '{"binary":["coach","coachHome","tabs"],"min":1,"screens":["coach","coachHome","tabs"],"shell":"61","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  tabsWeb: '{"binary":["coach","coachHome","tabs"],"min":1,"screens":["tabs"],"shell":"61","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  coach61: '{"binary":["coach","coachHome","tabs"],"min":1,"screens":["coach"],"shell":"61","v":1}',
  inert61: '{"binary":["coach","coachHome","tabs"],"min":1,"screens":[],"shell":"61","v":1}',
};
// Build 63's flags (DESIGN section 2: features ['stream'] from the binary when its transport is installed, the policy
// keeps screens.stream on and no stream verdict stands; shell '63'), as FPCore serializes a flag: keys sorted.
const CANONICAL_63 = {
  coach63: '{"binary":["coach","coachHome","tabs"],"features":["stream"],"min":1,"screens":["coach"],"shell":"63","v":1}',
  tabs63: '{"binary":["coach","coachHome","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","tabs"],"shell":"63","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  off63: '{"binary":["coach","coachHome","tabs"],"min":1,"screens":["coach"],"shell":"63","v":1}',
};
// Build 65's flags (native Settings): `settings` names the row kinds the binary draws exactly when the piece is among
// the screens. ContractTests holds the same strings.
const CANONICAL_65 = {
  tabs65: '{"binary":["coach","coachHome","settings","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"65","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  tabs65web: '{"binary":["coach","coachHome","settings","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","tabs"],"shell":"65","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
};
// Build 66's flags (native Progress): `progress` names the block kinds the binary draws exactly when the piece is among
// the screens.
const CANONICAL_66 = {
  tabs66: '{"binary":["coach","coachHome","progress","settings","tabs"],"features":["stream"],"min":1,"progress":{"kinds":["bars","big","curve","empty","log","month","note","rows","stepper","tiles"]},"screens":["coach","coachHome","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"66","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  tabs66web: '{"binary":["coach","coachHome","progress","settings","tabs"],"features":["stream"],"min":1,"screens":["coach","coachHome","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"66","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
};
// Build 67's flags (native Log): `log` names the block kinds and the form fields the binary draws exactly when the piece
// is among the screens; both tabs draw all kinds, so progress.kinds is the same list.
const CANONICAL_67 = {
  tabs67: '{"binary":["coach","coachHome","log","progress","settings","tabs"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"67","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  tabs67web: '{"binary":["coach","coachHome","log","progress","settings","tabs"],"features":["stream"],"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"67","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
};
// Build 68's flags (the native workout): the piece's name among the screens is all it says.
const CANONICAL_68 = {
  tabs68: '{"binary":["coach","coachHome","log","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs","workout"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"68","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  tabs68web: '{"binary":["coach","coachHome","log","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"68","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
};
// Build 69's flags (the native programme): the piece's name among the screens is all it says.
const CANONICAL_69 = {
  tabs69: '{"binary":["coach","coachHome","log","programme","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","programme","progress","settings","tabs","workout"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"69","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
  tabs69web: '{"binary":["coach","coachHome","log","programme","progress","settings","tabs","workout"],"features":["stream"],"log":{"fields":["choice","date","describe","faces","link","moves","number","stepper","text","time"],"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"min":1,"progress":{"kinds":["ask","bars","big","buttons","coach","curve","empty","exercises","facts","line","log","month","note","notice","rows","stepper","tiles"]},"screens":["coach","coachHome","log","progress","settings","tabs","workout"],"settings":{"kinds":["action","choice","info","log","nav","note","secret","text","toggle","web"]},"shell":"69","tabs":{"bar":{"h":83,"safe":34},"selected":"log"},"v":1}',
};
const SHELLS = {
  none: null,
  inert: { v: 1, min: 1, shell: '60', screens: [], binary: ['coach'] },
  coach: { v: 1, min: 1, shell: '60', screens: ['coach'], binary: ['coach'] },
  inert61: JSON.parse(CANONICAL_61.inert61),
  coach61: JSON.parse(CANONICAL_61.coach61),
  tabs: JSON.parse(CANONICAL_61.tabs),
  tabsWeb: JSON.parse(CANONICAL_61.tabsWeb),
  coach63: JSON.parse(CANONICAL_63.coach63),
  tabs63: JSON.parse(CANONICAL_63.tabs63),
  off63: JSON.parse(CANONICAL_63.off63),
  tabs65: JSON.parse(CANONICAL_65.tabs65),
  tabs65web: JSON.parse(CANONICAL_65.tabs65web),
  tabs66: JSON.parse(CANONICAL_66.tabs66),
  tabs66web: JSON.parse(CANONICAL_66.tabs66web),
  tabs67: JSON.parse(CANONICAL_67.tabs67),
  tabs67web: JSON.parse(CANONICAL_67.tabs67web),
  tabs68: JSON.parse(CANONICAL_68.tabs68),
  tabs68web: JSON.parse(CANONICAL_68.tabs68web),
  tabs69: JSON.parse(CANONICAL_69.tabs69),
  tabs69web: JSON.parse(CANONICAL_69.tabs69web),
};
// The TrovoShell methods each binary registers (CapApp/TrovoShellPlugin.swift pluginMethods; contract 3.1). v1 grows
// by additions: the first 11 of 61's are 60's, the first 14 of 63's are 61's (62 and 64 to 69 added none).
const SHELL_METHODS = {
  '60': ['hello', 'bootDone', 'present', 'dismiss', 'model', 'toast', 'confirm', 'log', 'status', 'reset', 'visibility'],
  '61': ['hello', 'bootDone', 'present', 'dismiss', 'model', 'toast', 'confirm', 'log', 'status', 'reset', 'visibility',
    'selectTab', 'sheets', 'setSwitch'],
  '63': ['hello', 'bootDone', 'present', 'dismiss', 'model', 'toast', 'confirm', 'log', 'status', 'reset', 'visibility',
    'selectTab', 'sheets', 'setSwitch', 'coachFetch', 'coachCancel', 'coachLive'],
};
SHELL_METHODS['65'] = SHELL_METHODS['63'].slice();
SHELL_METHODS['66'] = SHELL_METHODS['63'].slice();
SHELL_METHODS['67'] = SHELL_METHODS['63'].slice();
SHELL_METHODS['68'] = SHELL_METHODS['63'].slice();
SHELL_METHODS['69'] = SHELL_METHODS['63'].slice();
// A build 61 flag: its binary names tabs.
function is61(flag) { return !!(flag && Array.isArray(flag.binary) && flag.binary.indexOf('tabs') >= 0); }
// A build 63 binary's flag: it lists features (['stream'], or none on), or its shell is 63 or later (the stream off).
function is63(flag) { return !!(flag && (Array.isArray(flag.features) || Number(flag.shell) >= 63)); }
// A build 65 binary's flag: its binary names settings (on or off).
function is65(flag) { return !!(flag && Array.isArray(flag.binary) && flag.binary.indexOf('settings') >= 0); }
// A build 66 binary's flag: its binary names progress (on or off).
function is66(flag) { return !!(flag && Array.isArray(flag.binary) && flag.binary.indexOf('progress') >= 0); }
// A build 67 binary's flag: its binary names log (on or off).
function is67(flag) { return !!(flag && Array.isArray(flag.binary) && flag.binary.indexOf('log') >= 0); }
// A build 68 binary's flag: its binary names workout (on or off).
function is68(flag) { return !!(flag && Array.isArray(flag.binary) && flag.binary.indexOf('workout') >= 0); }
// A build 69 binary's flag: its binary names programme (on or off).
function is69(flag) { return !!(flag && Array.isArray(flag.binary) && flag.binary.indexOf('programme') >= 0); }
// intents.json's page-to-shell messages and their args, which the mock checks every call's options against.
const INTENTS_JSON = path.join(ROOT, 'ios', 'App', 'FPKit', 'Tests', 'FPCoreTests', 'intents.json');
let _messageArgs = null;
function messageArgs() {
  if (!_messageArgs) {
    _messageArgs = {};
    JSON.parse(fs.readFileSync(INTENTS_JSON, 'utf8')).messages.forEach((m) => { _messageArgs[m.name] = m.args || {}; });
  }
  return _messageArgs;
}
// intents.json's shell-to-page intents and how long the shell waits for each answer, in ms: the mock waits as long.
let _intentTimeouts = null;
function intentTimeouts() {
  if (!_intentTimeouts) {
    _intentTimeouts = {};
    JSON.parse(fs.readFileSync(INTENTS_JSON, 'utf8')).intents.forEach((i) => { _intentTimeouts[i.name] = i.timeout * 1000; });
  }
  return _intentTimeouts;
}
function shellFlag(opts) {
  let s = opts.shell;
  if (s === undefined || s === null) {
    const m = process.env.FP_SHELL_INERT || '';
    s = !opts.native || m === '' || m === '0' ? 'none' : m === '1' ? 'inert61' : m === '60' ? 'inert' : null;
    if (s === null) throw new Error('FP_SHELL_INERT=' + m + ' is not a shell mode (1, 60, or nothing)');
  }
  if (typeof s === 'string') {
    if (!Object.prototype.hasOwnProperty.call(SHELLS, s)) {
      throw new Error('unknown shell variant "' + s + '" (' + Object.keys(SHELLS).join(', ') + ')');
    }
    return SHELLS[s];
  }
  return s || null;
}
// A spec marked `// fp-spec: self-shelled` in its first five lines names its shell on every native boot, so the
// inert modes skip it (tests/run.sh) without hiding a boot that would have run differently there.
let _selfShelled = null;
function selfShelled() {
  if (_selfShelled === null) {
    try {
      const f = process.argv[1];
      _selfShelled = !!f && /\.spec\.js$/.test(f)
        && fs.readFileSync(f, 'utf8').split('\n').slice(0, 5).some((l) => l.indexOf('fp-spec: self-shelled') >= 0);
    } catch (e) { _selfShelled = false; }
  }
  return _selfShelled;
}
// The page before the tabs half (91708ae, web 20261012-2): the page a build 60 phone may still have staged, for spec
// 122's "a page from before the page half under 61's flags". Pinned for good; nothing compares today's page with it.
const BASE_COMMIT = '91708ae';
let _basePage = null;
function BASE_PAGE() {
  if (_basePage === null) {
    try {
      _basePage = execFileSync('git', ['show', BASE_COMMIT + ':index.html'],
        { cwd: ROOT, encoding: 'utf8', maxBuffer: 256 * 1024 * 1024, stdio: ['ignore', 'pipe', 'pipe'] });
    } catch (e) {
      throw new Error('BASE_PAGE(): commit ' + BASE_COMMIT + ' is not in this checkout (a shallow clone? CI checks out '
        + 'with actions/checkout fetch-depth: 0): ' + String((e && e.stderr) || e).trim());
    }
  }
  return _basePage;
}

// The shell's rules, written once (contract 2.2, 3.2, 3.4, 8.1, 10.3): a self-contained function with no page or Node
// globals. The page's mock runs it (shellMock evaluates its source) and Node gets it from the exports, so a shared
// table (Fixtures/shell/negotiation.json, plan task P13) can drive the very rules the page specs boot under.
// MOCK_RULES() returns {TAB_IDS, OVER_PAGE, LAYERS, PAGES, depend, hello, barH, covers, funnel, fallBack}.
function MOCK_RULES() {
  var TAB_IDS = ['log', 'progress', 'coach', 'settings'];
  var OVER_PAGE = ['log', 'progress', 'settings'];   // the tabs a native screen can take over the page (FPCore ShellTabs.overPage)
  var LAYERS = ['workout'];   // native screens over the page that are no tab (FPCore ShellTabs.layers): the workout, over Log or small over the bar
  var PAGES = ['programme'];   // what every native tab can hold as a page of its own (FPCore ShellTabs.pages): never presented
  var SMALL = 56;   // what the small bar takes above the tab bar: its own 48 and the 8 between them
  var has = function (l, x) { return Array.isArray(l) && l.indexOf(x) >= 0; };
  // The dependency rule: which of `base` stay on under the root (live: a tab root that has not fallen back). tabs iff
  // a live tab root; coachHome iff tabs and coach; coach under a live tab root iff coachHome, else alone; a
  // tab over the page (settings, build 65; progress, build 66; log, build 67) iff tabs; a layer (workout, build 68) iff log; a page of the native tabs
  // (programme, build 69) iff tabs; nothing needs one of these.
  // Other names (a spec's own screens) pass through.
  function depend(base, live) {
    base = Array.isArray(base) ? base : [];
    var on = { tabs: has(base, 'tabs') && !!live };
    on.coachHome = has(base, 'coachHome') && on.tabs && has(base, 'coach');
    on.coach = live ? has(base, 'coach') && on.coachHome : has(base, 'coach');
    OVER_PAGE.forEach(function (t) { on[t] = has(base, t) && on.tabs; });
    LAYERS.forEach(function (t) { on[t] = has(base, t) && on.log; });
    PAGES.forEach(function (t) { on[t] = has(base, t) && on.tabs; });
    return base.filter(function (p) { return Object.prototype.hasOwnProperty.call(on, p) ? on[p] : true; });
  }
  // hello: flag (this document's), req (the page's {v, page, screens}), o {live, off}: whether the scene's root is a
  // live tab root, and the pieces off in this document before the hello (policy, trips). Returns {v, screens, why,
  // fellBack, declined}: why for a version refusal; fellBack the fallback this hello triggers ('refused', 'page',
  // 'policy') or null; declined the pieces recorded as declined for the hello's page build. A fallback at a hello
  // negotiates the same hello on the fallen-back (classic) rule.
  function hello(flag, req, o) {
    o = o || {};
    var live = !!o.live, off = Array.isArray(o.off) ? o.off : [];
    var res = { v: 0, screens: [], why: null, fellBack: null, declined: [] };
    var want = (req && req.v) | 0;
    var why = want < 1 ? 'no-version' : Math.min(want, flag.v | 0) < (flag.min || 1) ? 'page-too-old' : null;
    if (why) {
      res.why = why;
      if (live) { res.fellBack = 'refused'; res.declined.push('tabs'); }
      return res;
    }
    res.v = Math.min(want, flag.v | 0);
    var page = req && Array.isArray(req.screens) ? req.screens : [];
    var base = (flag.screens || []).filter(function (s) { return off.indexOf(s) < 0; });
    var avail = depend(base, live);
    var screens = depend(avail.filter(function (s) { return page.indexOf(s) >= 0; }), live);
    if (live && screens.indexOf('tabs') < 0) {
      res.fellBack = has(off, 'tabs') ? 'policy' : 'page';
      if (res.fellBack === 'page' && has(avail, 'tabs') && !has(page, 'tabs')) res.declined.push('tabs');
      screens = depend(depend(base, false).filter(function (s) { return page.indexOf(s) >= 0; }), false);
    } else if (live && has(avail, 'coachHome') && !has(page, 'coachHome')) {
      res.declined.push('coachHome');
    }
    res.screens = screens;
    return res;
  }
  // The bar's height now (3.4): hidden for good after a fallback; hidden while a sheet is open over a web tab, a WEB
  // Coach tab (it stays over a NATIVE or WAITING one) or Settings, native too (a visit shows the page), and under a
  // workout that is full; else the shown height, the small bar of a workout over it counted (it goes with the bar and
  // comes back with it). s {fellBack, selected, coach, workout, sheetsOpen, h}: coach is
  // 'waiting' | 'native' | 'web', workout 'web' (none is up) | 'small' | 'full'.
  function barH(s) {
    if (s.fellBack || (s.selected === 'log' && s.workout === 'full')) return 0;
    if (s.sheetsOpen && (s.selected !== 'coach' || s.coach === 'web')) return 0;
    return s.workout === 'small' ? s.h + SMALL : s.h;
  }
  // Whether a native screen covers the page with `tab` selected: a Coach tab that is not WEB, or a NATIVE tab over the
  // page, or a full workout over Log, with no page sheet open over it (a visit: the page is what shows).
  // s {coach, settings, progress, log, workout, sheetsOpen}.
  function covers(s, tab) {
    if (tab === 'log' && s.workout === 'full') return !s.sheetsOpen;
    return tab === 'coach' ? s.coach !== 'web' : OVER_PAGE.indexOf(tab) >= 0 && s[tab] === 'native' && !s.sheetsOpen;
  }
  // The funnel (8.1) for a selection of `tab` from `source` ('tap', 'page', 'deepLink', 'stray') on s {selected, seq,
  // coach, settings, progress, log, sheetsOpen}: whether it moves, the seq after, and the messages to the page in order (shell.covered
  // on before a native screen covers the page, off after the last one went, nothing between two that both cover it, the
  // Coach tab and the tabs over the page; tabs.select for tap, deepLink and stray).
  // A re-tap takes the next seq and sends again:true; a page or deepLink selection of the selected tab does nothing.
  function funnel(s, tab, source) {
    if (tab === s.selected) {
      if (source !== 'tap') return { moved: false, seq: s.seq, msgs: [] };
      return { moved: false, seq: s.seq + 1, msgs: [['tabs.select', { tab: tab, seq: s.seq + 1, again: true }]] };
    }
    var seq = s.seq + 1, msgs = [], on = covers(s, tab);
    if (on !== covers(s, s.selected)) msgs.push(['shell.covered', { on: on }]);
    if (source === 'tap' || source === 'deepLink' || source === 'stray') msgs.push(['tabs.select', { tab: tab, seq: seq }]);
    return { moved: true, seq: seq, msgs: msgs };
  }
  // The fallback's messages (10.3), in order: screens.off for a live chat (with the composer's draft) and a live Coach
  // tab, then each live tab over the page, each live layer and page (each why 'needs'), then screens.off tabs with the fallback's why unless the page asked (dismiss tabs), then
  // shell.covered off when it was on. s {why, live: [pieces live under the tab root], pageAsked, covered, draft,
  // linked}: a document that has not said hello (linked false) hears none of them, only the rule changes (FPCore's
  // LinkState.fallBack; its hello's reply tells it, negotiated on the classic rule).
  function fallBack(s) {
    var out = [];
    if (s.linked === false) return out;
    if (has(s.live, 'coach')) {
      out.push(['screens.off', typeof s.draft === 'string' && s.draft ? { screen: 'coach', why: 'needs', draft: s.draft } : { screen: 'coach', why: 'needs' }]);
    }
    if (has(s.live, 'coachHome')) out.push(['screens.off', { screen: 'coachHome', why: 'needs' }]);
    OVER_PAGE.concat(LAYERS, PAGES).sort().forEach(function (t) { if (has(s.live, t)) out.push(['screens.off', { screen: t, why: 'needs' }]); });   // the binary's order
    if (!s.pageAsked) out.push(['screens.off', { screen: 'tabs', why: s.why }]);
    if (s.covered) out.push(['shell.covered', { on: false }]);
    return out;
  }
  return { TAB_IDS: TAB_IDS, OVER_PAGE: OVER_PAGE, LAYERS: LAYERS, PAGES: PAGES, depend: depend, hello: hello, barH: barH, covers: covers, funnel: funnel, fallBack: fallBack };
}

// Runs in the page before its scripts: the flag the shell injects at document start, and TrovoShell with the
// binary's methods. arg {flag, methods, rules: MOCK_RULES's source, args: intents.json's messages[].args by name}.
//
// Build 60 flags (binary without tabs) keep the C3 mock exactly: hello negotiates, present/dismiss/model answer {},
// up only from window.__fpShellUp, no scene. Build 61 flags model the shell (contract 2-4, 8, 10.3, 15.3):
// - The scene outlives the document (sessionStorage __fpShellMock; a new browser is a new scene): root ('tabs' iff
//   the scene's first flag has tabs), fellBack ({why, at} or null), selected, seq, rev, bar {h, safe} (the flag's
//   prediction until a measurement), coach ('waiting' | 'native' | 'web', per scene), settings and progress (builds 65
//   and 66: 'web' until a present is accepted, then 'native' until a dismiss, an off or a hello that leaves it out; there
//   is no waiting and no net), pushed (the chat), home (the last coachHome model), settingsModel and progressModel (the
//   last ones), switches {tabs}, declined {piece: page build}, strays, policy {at, result}. A document
//   start in a fallen-back scene deletes window.__FP_SHELL.tabs before the page runs.
// - Per document: sheetsOpen (closed at every document start), the negotiated set, covered.
// - Shell-to-page messages go through one FIFO queue, one at a time, never resent (PageLink), each recorded in
//   __fpShell.sent as [name, args, answer, t0, t1]; a message unanswered in 2 s (5 s for a snapshot) is recorded
//   with {timeout: true} (15 s for settings.restore). __fpShell.call(name, args) stays the spec's direct call.
// - Refusals are worded '<code>: <words>' as the plugin rejects them; __fpShell.refuse[name] still rejects any method
//   with a spec's own message.
// Knobs (window, set in opts.init): __fpShellHelloSilent, __fpShellHelloDelay (ms), __fpShellHelloHold (until __fpShellHelloGo()), __fpShellPre {selected, seq},
// __fpShellHelloTabs (the reply's tabs replaced; null leaves it out), __fpShellOff (pieces off before this hello),
// __fpShellBar {h, safe}, __fpShellThrow (method names that throw synchronously), __fpShellUp, __fpShellStatus,
// __fpShellCross ('<tab>': a tap crosses the next selectTab), __fpShellSheetsDelay (ms, default 16),
// __fpShellSheetsSilent, __fpShellRefreshDelay (ms, default 0), __fpShellIOS (the iPhone's iOS, a number: below 26
// tabs off 'os'; below 18 under a 63 binary the stream off 'os' too, as the build 63 section below says),
// __fpShellDoc (build 62's hello: every reply carries doc, the number of the scene's documents that said hello, each
// document once at its first hello, as FPCore LinkState.documentsSaidHello counts; without it the reply is 61's, which
// names none). scene.docs stays the count of the scene's document starts.
// Helpers: __fpShell.tap(tab), select(tab, 'deepLink' | 'stray'), bar(h, safe), fallBack(why, draft), state();
// __fpShell.composer stands for the native composer's unsent words (cleared by an answer with took: true).
//
// Every call's options are checked against intents.json's args for its method (each arg there, of its type, an
// optional one left out or present, and no other key; Capacitor sends {} for no options): a misfit is recorded in
// __fpShell.badArgs and in the scene's sessionStorage (__fpShellFaults, which close() reads under a 63 flag), and the
// call is answered as before: coachFetch's with a final refused bad (Swift's handler refuses what it cannot validate
// so; the mock refuses every misfit, an extra key included, which Swift's lenient decode would ignore), coachCancel's
// and coachLive's as Swift answers them, never a rejection (PageMessage decodes both leniently: coachCancel
// {ok:true, known:false} for an id missing, not a string, empty or of no open attempt, coachLive {ok:true}).
// Build 63 (typing replies): coachFetch is a callback method exactly as Capacitor's JSExport builds one:
// coachFetch(options, cb) returns a callback id at once and answers only through cb(data) or cb(null, err), each
// answer in a task of its own (fromNative), a throw from cb swallowed as Capacitor does (recorded in
// __fpShell.cbErrors); its entry goes at the final answer, so nothing reaches the page after it. It records the call
// with x-api-key redacted ('[redacted]'; the key itself only rides to fetch), then calls the page's CURRENT
// window.fetch with the url, headers and body it was given (a spec's stub answers, as the stand-in Messages API
// does) and answers as Swift does: a 200 JSON reply's text blocks as live answers ({t:'live', id, seq, texts}: the
// non-empty text blocks so far), then {t:'done', id, status, headers: content-type, retry-after and request-id as the
// reply carried them, body: the reply as it came}; any other status a done with its body as is; a fetch that throws
// {t:'fail', reason:'network'}. coachCancel({id}) answers {ok:true, known} and ends that attempt with {t:'fail',
// reason:'cancelled'}. coachLive({boot, rev, json}) answers {ok:true}. The knob __fpShellStream shapes each attempt:
// an object for every attempt, an array (the attempt's place in this document, the last repeating) or a function
// (n, options) returning one; its keys (n counts live answers): chunk (characters a live step; 0 or none: one live
// answer per text block, at its end), delay (ms between answers; first: before the first, default delay), cut n
// (then {t:'fail', reason:'incomplete'}), error {after, status (529), type, message, retryAfter} (an error event:
// a done of that status and the event's JSON), hang n (nothing more until a cancel; true: nothing at all), refuse
// '<code>' (refused at once, nothing fetched), reject {after, message} (cb(null, err): Capacitor's reject), fail
// {after, reason, code}, background n (then {t:'fail', reason:'background'}: the shell's background task ran out, the
// owner having left the app; true: with the request out and no answer back yet, after `first`), late n (live answers
// still on their way when a cancel comes, before its final), onCancel '<reason>' (the final a cancel gets, in place of
// cancelled: incomplete, say, a stream that broke as the cancel crossed it), retract n (D3: then {texts: []} and the
// done, no more live), bad {after, answer} (a malformed answer, then nothing), noId (answers without id), body (the
// done's body in place of the reply's). __fpShell.streams holds each attempt
// {n, id, cbid, options (redacted), keyed, fetched, planned (its request has come back and its answers are on their
// way: from then only its delays, which a paused clock holds, stand before them), answers: [[t, answer, at]],
// cancelled, final}; lives() the coachLive payloads parsed. status() under a 63 binary lists features [{name:'stream', on, why?, canReset}] (on iff
// the flag has 'stream', else off 'policy'), or __fpShellFeatures; reset {screen:'stream'} turns it on only where its why
// is crashes (it clears the verdict, as Swift's reset does; a policy or unavailable off stays off).
// An iPhone below iOS 18 (__fpShellIOS < 18, set in opts.init; StreamFeature.minimumOS, DESIGN F-G and C-N3) stands as
// Swift's binary stands there, the OS decided before anything else (Swift's order: os, then the policy file, then
// crashes, then no transport (unavailable)): the page's flag has no 'stream' (a features list left empty goes,
// as FPCore leaves an empty one out), status() lists {name:'stream', on:false, why:'os', canReset:false} whatever else
// would (__fpShellFeatures included), reset {screen:'stream'} answers that same entry (Swift's reset resolves with the
// status, which stays off: nothing turns the OS on), and a coachFetch whose options fit is refused off at once, nothing
// fetched (the per-call check).
// An attempt whose live text showed ends as Swift's transport ends it: a retraction ({texts: []}, the next seq) first,
// the final in the task right after it (a cut, an error event, a fail other than cancelled or refused, a background end).
function shellMock(arg) {
  const flag = arg.flag;
  window.__FP_SHELL = JSON.parse(JSON.stringify(flag));
  if (!window.Capacitor) window.Capacitor = { isNativePlatform: () => true, getPlatform: () => 'ios', Plugins: {} };
  const R = (new Function('return (' + arg.rules + ')();'))();
  const v61 = Array.isArray(flag.binary) && flag.binary.indexOf('tabs') >= 0;
  const v63 = Array.isArray(flag.features) || Number(flag.shell) >= 63;
  const calls = [];
  const sent = [];
  const sheetsLog = [];
  const copy = (a) => (a === undefined ? null : JSON.parse(JSON.stringify(a)));
  const later = (v, ms) => new Promise((res) => setTimeout(() => res(v), ms));
  const refusal = (words) => Promise.reject(new Error(words));
  const knob = (k) => window[k];
  // 63 on an iPhone below iOS 18 (StreamFeature.minimumOS): no stream, the OS named first (see the header)
  const streamOS = () => { const v = knob('__fpShellIOS'); return v63 && typeof v === 'number' && v < 18; };
  if (streamOS() && Array.isArray(window.__FP_SHELL.features)) {
    window.__FP_SHELL.features = window.__FP_SHELL.features.filter((f) => f !== 'stream');
    if (!window.__FP_SHELL.features.length) delete window.__FP_SHELL.features;
  }

  // ---- the scene (61) ----
  const KEY = '__fpShellMock';
  let scene = null;
  const save = () => { if (!v61) return; try { sessionStorage.setItem(KEY, JSON.stringify(scene)); } catch (e) {} };
  if (v61) {
    try { scene = JSON.parse(sessionStorage.getItem(KEY) || 'null'); } catch (e) { scene = null; }
    if (!scene || typeof scene !== 'object') {
      const t = flag.tabs && typeof flag.tabs === 'object' ? flag.tabs : null;
      const b = t && t.bar && typeof t.bar === 'object' ? t.bar : {};
      scene = { root: t ? 'tabs' : 'classic', fellBack: null, selected: (t && t.selected) || 'log', seq: 0, rev: 0,
        bar: { h: (b.h | 0) || 0, safe: (b.safe | 0) || 0 }, coach: t ? 'waiting' : 'web', settings: 'web', progress: 'web', log: 'web', workout: 'web', shown: 0, back: null, pushed: false,
        home: null, settingsModel: null, progressModel: null, logModel: null, workoutModel: null,
        switches: { tabs: true }, declined: {}, strays: 0, policy: { at: null, result: null }, docs: 0, said: 0 };
    }
    scene.docs++;
    if (scene.fellBack) delete window.__FP_SHELL.tabs;   // 10.3: the scene's later documents boot classic
    save();
  }
  const live = () => !!(scene && scene.root === 'tabs' && !scene.fellBack);
  const doc = { sheetsOpen: false, negotiated: null, off: [], covered: false, homeModel: false, settingsModel: false, progressModel: false, logModel: false, workoutModel: false, declared: false,
    page: null, helloAt: null };
  const shownBar = () => ({ h: R.barH({ fellBack: scene.fellBack, selected: scene.selected, coach: scene.coach, workout: scene.workout,
    sheetsOpen: doc.sheetsOpen, h: scene.bar.h }), safe: scene.bar.safe, rev: scene.rev });

  // ---- shell to page: one FIFO queue, one message at a time, never resent ----
  const queue = [];
  let busy = false;
  function pump() {
    if (busy || !queue.length) return;
    busy = true;
    const it = queue.shift();
    const t0 = performance.now();
    let done = false, timer = null;
    const fin = (ans) => {
      if (done) return;
      done = true; clearTimeout(timer);
      sent.push([it.name, copy(it.args), copy(ans), t0, performance.now()]);
      if (it.name === 'screens.off' && it.args && it.args.screen === 'coach' && ans && ans.took === true) window.__fpShell.composer = '';
      busy = false;
      it.res(ans);
      setTimeout(pump, 0);
    };
    timer = setTimeout(() => fin({ timeout: true }), (arg.timeouts || {})[it.name] || 2000);
    try {
      if (!window.FPScreens || typeof window.FPScreens.call !== 'function') { fin({ ok: false, error: 'gone' }); return; }
      Promise.resolve(window.FPScreens.call(it.name, copy(it.args) || {})).then(fin, (e) => fin({ ok: false, error: String(e && e.message || e) }));
    } catch (e) { fin({ ok: false, error: String(e && e.message || e) }); }
  }
  function send(name, args) {
    return new Promise((res) => { queue.push({ name, args: args || {}, res }); setTimeout(pump, 0); });
  }
  const sendAll = (msgs) => Promise.all(msgs.map((m) => {
    if (m[0] === 'shell.covered') doc.covered = !!m[1].on;
    return send(m[0], m[1]);
  }));

  // ---- the funnel and the fallback (61) ----
  const OVER = R.OVER_PAGE.concat(R.LAYERS);
  const over = (s) => OVER.indexOf(s) >= 0;
  const overWeb = () => OVER.forEach((s) => { scene[s] = 'web'; });
  const slots = () => ({ coach: scene.coach, settings: scene.settings, progress: scene.progress, log: scene.log, workout: scene.workout, sheetsOpen: doc.sheetsOpen });
  const coversNow = () => R.covers(slots(), scene.selected);
  // A tab over the page (65, 66): shell.covered after its slot turned native or web, or a visit began or ended, only when it changed.
  const syncCovered = () => { const on = coversNow(); if (on !== doc.covered) sendAll([['shell.covered', { on }]]); };
  function runFunnel(tab, source) {
    const f = R.funnel(Object.assign({ selected: scene.selected, seq: scene.seq }, slots()), tab, source);
    if (f.moved) scene.selected = tab;
    scene.seq = f.seq;
    if (source === 'stray') scene.strays++;
    const shrinks = f.moved && tab !== 'log' && scene.workout === 'full';   // another tab in front: the workout is the small bar
    if (shrinks) { scene.workout = 'small'; scene.back = null; }
    save();
    const p = sendAll(f.msgs);
    if (shrinks) { syncBar(); send('workout.at', { size: 'small' }); }
    const i = f.msgs.findIndex((m) => m[0] === 'tabs.select');
    return i < 0 ? Promise.resolve(null) : p.then((answers) => answers[i]);
  }
  // 68: the bar's height as the page last heard it (hello's and sheets' answers bring it): the shell's own change of it, a
  // workout full or small, goes in tabs.bar with the next rev.
  const syncBar = () => {
    const b = shownBar();
    if (b.h === scene.told) return;
    scene.told = b.h; scene.rev++; save();
    send('tabs.bar', { h: b.h, safe: b.safe, rev: scene.rev });
  };
  // 68: the size of the workout: the owner's press (its arrow, the small bar), the model's show, or its present (small, or
  // what the show says). Full from another tab selects Log first; made small again it goes back to that tab. The page
  // hears each time where the glass is, its own show's too.
  function workoutTo(size, by) {
    if (by !== 'present' && (scene.workout === 'web' || size === scene.workout)) return Promise.resolve(null);
    const from = scene.selected, back = scene.back;
    scene.workout = size; scene.back = null;
    if (size === 'full' && from !== 'log') { runFunnel('log', 'tap'); scene.back = from; }
    else if (size === 'small' && back && by === undefined) runFunnel(back, 'tap');
    save(); syncCovered(); syncBar();
    return send('workout.at', { size });
  }
  const showOf = () => {   // the show not followed yet
    const m = scene.workoutModel, w = m && m.show;
    if (m && m.boot !== scene.shownBoot) { scene.shownBoot = m.boot; scene.shown = 0; }   // each document counts from 1
    if (!w || !(w.n > scene.shown)) return null;
    scene.shown = w.n; save();
    return w.size;
  };
  function fallBackNow(why, o) {
    o = o || {};
    const livePieces = (doc.negotiated || []).filter((p) => (p === 'coach' || p === 'coachHome' || over(p) || R.PAGES.indexOf(p) >= 0) && doc.off.indexOf(p) < 0);
    const msgs = R.fallBack({ why, live: livePieces, pageAsked: !!o.pageAsked, covered: doc.covered,
      draft: window.__fpShell.composer, linked: doc.negotiated !== null });
    scene.fellBack = { why, at: Date.now() };
    scene.coach = 'web'; overWeb(); scene.pushed = false;
    (doc.negotiated || []).forEach((p) => { if (p === 'tabs' || p === 'coach' || p === 'coachHome' || over(p)) doc.off.push(p); });
    save();
    return sendAll(msgs);
  }

  // ---- the methods ----
  function hello60(a) {   // FPCore Negotiation.negotiate, then HelloReply.takingOver
    const want = (a && a.v) | 0;
    if (want < 1) return { v: 0, screens: [], why: 'no-version' };
    const v = Math.min(want, flag.v);
    if (v < (flag.min || 1)) return { v: 0, screens: [], why: 'page-too-old' };
    const screens = (flag.screens || []).filter((s) => ((a && a.screens) || []).indexOf(s) >= 0);
    // window.__fpShellUp (a spec's init): the screens the shell still shows from the document before (a reload under
    // the native chat); the answer names those this document may have, as `up` (plan task C5)
    const up = Array.isArray(window.__fpShellUp) ? window.__fpShellUp.filter((s) => screens.indexOf(s) >= 0) : [];
    return up.length ? { v, screens, up } : { v, screens };
  }
  function hello61(a) {
    const pre = knob('__fpShellPre');
    if (pre && typeof pre === 'object' && !doc.preDone) {
      doc.preDone = true;
      if (R.TAB_IDS.indexOf(pre.selected) >= 0) scene.selected = pre.selected;
      if (typeof pre.seq === 'number') scene.seq = pre.seq;
    }
    const b = knob('__fpShellBar');
    if (b && typeof b === 'object') scene.bar = { h: b.h | 0, safe: b.safe | 0 };
    const off = Array.isArray(knob('__fpShellOff')) ? knob('__fpShellOff').slice() : [];
    off.forEach((p) => { if (doc.off.indexOf(p) < 0) doc.off.push(p); });
    const r = R.hello(window.__FP_SHELL, a, { live: live(), off: doc.off });
    if (!doc.said) { doc.said = true; scene.said = (scene.said | 0) + 1; }   // this document said hello: counted once
    doc.page = (a && a.page) || null;
    r.declined.forEach((p) => { scene.declined[p] = doc.page; });
    if (r.fellBack) { scene.fellBack = { why: r.fellBack, at: Date.now() }; scene.coach = 'web'; overWeb(); scene.pushed = false; }
    doc.negotiated = r.screens.slice();
    const reply = r.why ? { v: 0, screens: [], why: r.why } : { v: r.v, screens: r.screens.slice() };
    const has = (s) => reply.screens.indexOf(s) >= 0;
    let up;
    if (Array.isArray(window.__fpShellUp)) up = window.__fpShellUp.filter(has);
    else {
      up = [];
      if (live() && scene.coach === 'native' && has('coachHome')) up.push('coachHome');
      if (scene.pushed && has('coach')) up.push('coach');
      OVER.forEach((s) => { if (live() && scene[s] !== 'web' && has(s)) up.push(s); });
    }
    if (up.length) reply.up = up;
    // the Coach tab (1.4): WEB at once on a reply without coachHome; a screen up that the reply leaves out goes down
    if (live() && !has('coachHome')) scene.coach = 'web';
    if (scene.pushed && !has('coach')) scene.pushed = false;
    OVER.forEach((s) => { if (!has(s)) scene[s] = 'web'; });
    if (has('tabs')) { reply.tabs = { selected: scene.selected, seq: scene.seq, bar: shownBar() }; scene.told = reply.tabs.bar.h; }
    const ht = knob('__fpShellHelloTabs');
    if (ht !== undefined) { if (ht === null) delete reply.tabs; else reply.tabs = copy(ht); }
    // build 62's reply (window.__fpShellDoc, opt-in): the document's number among the scene's documents that said
    // hello, on every reply, refusals included; the default stays 61's reply, which names none
    if (knob('__fpShellDoc')) reply.doc = scene.said;
    save();
    return reply;
  }
  // After the answer, on the next task: the resync (3.2) and the WAITING tab's 3 s net (1.4). Never tabs.select.
  function afterHello(reply) {
    doc.helloAt = performance.now();
    const up = reply.up || [];
    const msgs = [];
    if (live()) {
      msgs.push(['shell.covered', { on: coversNow() }]);
      if (up.indexOf('coachHome') >= 0) msgs.push(['coachHome.snapshot', {}]);
      if (up.indexOf('coach') >= 0) msgs.push(['coach.snapshot', {}]);
      OVER.forEach((s) => { if (up.indexOf(s) >= 0) msgs.push([s + '.snapshot', {}]); });
      if (scene.coach === 'waiting' && reply.screens.indexOf('coachHome') >= 0 && up.indexOf('coachHome') < 0) {
        setTimeout(() => {
          if (!live() || scene.coach !== 'waiting' || doc.declared) return;
          scene.coach = 'web'; save();
          if (scene.selected === 'coach' && doc.covered) sendAll([['shell.covered', { on: false }]]);
        }, 3000);
      }
    } else {
      up.forEach((s) => { msgs.push(['shell.covered', { on: true }]); if (s === 'coach') msgs.push(['coach.snapshot', {}]); });
    }
    // covered as it stands when it goes: a visit that began since the answer has sent its own already
    setTimeout(() => { if (live() && msgs.length) msgs[0][1].on = coversNow(); sendAll(msgs); }, 0);
  }
  function hello(a) {
    if (!v61) return Promise.resolve(hello60(a));
    if (knob('__fpShellHelloSilent')) return new Promise(() => {});
    const d = knob('__fpShellHelloDelay');
    const go = () => { const reply = hello61(a); afterHello(reply); return reply; };
    if (knob('__fpShellHelloHold')) return new Promise((res) => { window.__fpShellHelloGo = () => res(go()); });
    return typeof d === 'number' && d > 0 ? new Promise((res) => setTimeout(() => res(go()), d)) : Promise.resolve(go());
  }

  // FPCore ScreenStatus's shape (Settings > About): a spec's own window.__fpShellStatus, else the flag's binary
  // screens, each on when the flag offers it, else off by the policy file; 61 adds 10.5's fields.
  const count = () => ({ launch: 0, total: 0, last: null });
  function status60() {
    const screens = {};
    (flag.binary || []).forEach((s) => {
      const on = (flag.screens || []).indexOf(s) >= 0;
      screens[s] = { on, live: on, off: on ? null : 'policy', trip: null, why: null, at: null, canReset: false };
    });
    return { v: 1, shell: flag.shell, page: null, screens, verdicts: [],
      counters: { since: null, leftWindow: count(), hidden: count(), trips: count(), markers: Object.assign(count(), { found: [] }) } };
  }
  function status61() {
    const st = status60();
    const offNow = Array.isArray(knob('__fpShellOff')) ? knob('__fpShellOff') : [];
    const baseOn = (s) => (flag.screens || []).indexOf(s) >= 0 && offNow.indexOf(s) < 0;
    const ios = knob('__fpShellIOS');
    // Each piece's own reason first; a piece whose own checks pass is off only for another, with what it needs, as
    // FPCore's Pieces.resolve has it (negotiation.json's resolve rows): tabs needs the root under any root that is not
    // a live tab root (a classic one, or a tab root that fell back); coachHome needs tabs on and coach's own checks
    // passing, naming each it lacks; coach under a live tab root needs coachHome on; a tab over the page and a page of the tabs need tabs on, a layer log.
    const why = {};
    if (typeof ios === 'number' && ios < 26) why.tabs = { off: 'os' };
    else if (!scene.switches.tabs) why.tabs = { off: 'device' };
    else if (scene.declined.tabs !== undefined) why.tabs = { off: 'page' };
    else if (!baseOn('tabs')) why.tabs = { off: 'policy' };
    else if (!live()) why.tabs = { off: 'needs', needs: ['root'] };
    const own = (s) => (scene.declined[s] !== undefined ? 'page' : !baseOn(s) ? 'policy' : null);
    ['coachHome', 'coach'].forEach((s) => {
      if (own(s)) why[s] = { off: own(s) };
      else if (s === 'coachHome' && (why.tabs || own('coach'))) {
        why[s] = { off: 'needs', needs: [why.tabs && 'tabs', own('coach') && 'coach'].filter(Boolean) };
      } else if (s === 'coach' && live() && why.coachHome) why[s] = { off: 'needs', needs: ['coachHome'] };
    });
    OVER.concat(R.PAGES).forEach((s) => {
      if (own(s)) why[s] = { off: own(s) };
      else if (R.LAYERS.indexOf(s) >= 0) { if (why.log || !baseOn('log')) why[s] = { off: 'needs', needs: ['log'] }; }
      else if (why.tabs) why[s] = { off: 'needs', needs: ['tabs'] };
    });
    Object.keys(st.screens).forEach((s) => {
      const w = why[s] || null;
      const negotiated = !!(doc.negotiated && doc.negotiated.indexOf(s) >= 0 && doc.off.indexOf(s) < 0);
      st.screens[s] = { on: !w, live: !w && negotiated, off: w ? w.off : null, trip: null, why: null, at: null, canReset: false };
      if (w && w.needs) st.screens[s].needs = w.needs.slice();
    });
    st.root = scene.root;
    st.fellBack = scene.fellBack ? copy(scene.fellBack) : null;
    st.switches = { tabs: scene.switches.tabs };
    st.policy = copy(scene.policy);
    st.counters.strays = Object.assign(count(), { launch: scene.strays, total: scene.strays });
    st.counters.leftAny = count();   // delta 17.1, as FPCore writes it: the mock's web view never leaves its window
    return st;
  }
  // 63's stream feature as FPCore's status lists it (D8): below iOS 18 off 'os' before anything else; else on iff this
  // document's flag offers the stream, else off by the policy file; __fpShellFeatures (a spec's) in its place. reset
  // {screen:'stream'} clears a crash verdict, as Swift's reset does (StreamFeature.off reads the OS, then the
  // policy, then the verdict, then the transport): only an entry off for crashes turns on; one off for the OS, by the
  // policy file or unavailable stays as it is.
  function features() {
    if (streamOS()) return [{ name: 'stream', on: false, why: 'os', canReset: false }];
    const k = knob('__fpShellFeatures');
    if (Array.isArray(k)) return copy(k);
    const on = Array.isArray(flag.features) && flag.features.indexOf('stream') >= 0;
    return [on ? { name: 'stream', on: true, canReset: false } : { name: 'stream', on: false, why: 'policy', canReset: false }];
  }
  function status(a) {
    const answer = () => {
      if (window.__fpShellStatus) return copy(window.__fpShellStatus);
      const st = v61 ? status61() : status60();
      if (v63) st.features = features();
      return st;
    };
    if (v61 && a && a.refresh === true) {   // 3.10: a forced policy fetch, then the status
      scene.policy = { at: Date.now(), result: 'ok' }; save();
      const d = knob('__fpShellRefreshDelay');
      return later(null, typeof d === 'number' && d > 0 ? d : 0).then(answer);
    }
    return Promise.resolve(answer());
  }
  function reset(a) {   // the next launch may show it: off, verdicts and trips gone
    const st = window.__fpShellStatus, s = st && st.screens && st.screens[a && a.screen];
    if (s) Object.assign(s, { on: true, off: null, trip: null, why: null, at: null, canReset: false });
    if (st && Array.isArray(st.verdicts)) st.verdicts = st.verdicts.filter((v) => v.piece !== (a && a.screen));
    if (v61 && a && typeof a.screen === 'string') { delete scene.declined[a.screen]; save(); }
    if (a && a.screen === 'stream') {
      const on = (l) => { if (Array.isArray(l)) l.forEach((f) => { if (f && f.name === 'stream' && f.why === 'crashes') { f.on = true; delete f.why; f.canReset = false; } }); };
      on(knob('__fpShellFeatures'));
      if (st) on(st.features);
    }
    return status();
  }
  function present(a) {
    if (!v61) return Promise.resolve({});
    const s = a && a.screen;
    if (s === 'tabs' || R.PAGES.indexOf(s) >= 0) return refusal('not-presentable: ' + s + ' is never presented');
    if (s === 'coachHome') {
      if (!live()) return refusal('not-presentable: no live tab root');
      if (!doc.homeModel) return refusal('no coachHome model to open on');
      scene.coach = 'native'; doc.declared = true; save();
      if (scene.selected === 'coach' && !doc.covered) sendAll([['shell.covered', { on: true }]]);
      return Promise.resolve({});
    }
    if (s === 'coach') {
      if (live() && scene.coach !== 'native') return refusal('not-native: the Coach tab is not native');
      scene.pushed = true; save();
    }
    if (over(s)) {   // 65, 66: WEB until this is accepted
      if (!live()) return refusal('not-presentable: ' + s + ' needs a live tab root');
      if ((doc.negotiated || []).indexOf(s) < 0 || doc.off.indexOf(s) >= 0) {
        return refusal('off: ' + s + ' is not on for this document');
      }
      if (!doc[s + 'Model']) return refusal('no-model: no ' + s + ' model to open on');
      if (s === 'workout') workoutTo(showOf() || 'small', 'present');
      else { scene[s] = 'native'; save(); syncCovered(); }
    }
    return Promise.resolve({});
  }
  function dismiss(a) {
    if (!v61) return Promise.resolve({});
    const s = a && a.screen;
    if (s === 'tabs') {
      if (live()) { scene.declined.tabs = doc.page; fallBackNow('page', { pageAsked: true }); }
      return Promise.resolve({});
    }
    if (s === 'coachHome' && live()) {
      scene.coach = 'web'; scene.pushed = false; doc.declared = true; save();
      if (scene.selected === 'coach' && doc.covered) sendAll([['shell.covered', { on: false }]]);
    }
    if (s === 'coach') { scene.pushed = false; save(); }
    if (over(s) && live()) { scene[s] = 'web'; if (s === 'workout') scene.back = null; save(); syncCovered(); if (s === 'workout') syncBar(); }
    return Promise.resolve({});
  }
  function model(a) {
    if (v61 && a && a.screen === 'coachHome') {
      doc.homeModel = true;
      try { scene.home = JSON.parse(a.json); } catch (e) { scene.home = null; }
      save();
    }
    if (v61 && a && over(a.screen)) {
      const k = a.screen + 'Model';
      doc[k] = true;
      try { scene[k] = JSON.parse(a.json); } catch (e) { scene[k] = null; }
      save();
      const size = a.screen === 'workout' && scene.workout !== 'web' ? showOf() : null;
      if (size) workoutTo(size, 'page');
    }
    return Promise.resolve({});
  }
  function selectTab(a) {
    if (!live()) return refusal('off: no live tab root');
    const tab = a && a.tab;
    if (R.TAB_IDS.indexOf(tab) < 0) return refusal('bad-tab: ' + tab + ' is not a tab');
    runFunnel(tab, 'page');
    const cross = knob('__fpShellCross');
    if (cross !== undefined) { delete window.__fpShellCross; if (R.TAB_IDS.indexOf(cross) >= 0) runFunnel(cross, 'tap'); }
    return Promise.resolve({ tab: scene.selected, seq: scene.seq });
  }
  function sheets(a) {
    if (!live()) return refusal('off: no live tab root');
    doc.sheetsOpen = !!(a && a.open);
    sheetsLog.push([performance.now(), doc.sheetsOpen]);
    scene.rev++; save();
    if (over(scene.selected) && scene[scene.selected] === 'native') syncCovered();   // a visit began or ended
    const bar = shownBar();
    scene.told = bar.h; save();
    if (knob('__fpShellSheetsSilent')) return new Promise(() => {});
    const d = knob('__fpShellSheetsDelay');
    return later({ bar }, typeof d === 'number' && d >= 0 ? d : 16);
  }
  function setSwitch(a) {
    const s = a && a.screen;
    if (s !== 'tabs') return refusal('no-switch: this binary keeps no switch for ' + s);
    scene.switches.tabs = !!a.on; save();
    if (!a.on && live()) fallBackNow('switch');
    return status();
  }
  // ---- every call's options against intents.json's args ----
  const ARGS = arg.args || {};
  const FAULTS = '__fpShellFaults';
  const badArgs = [], cbErrors = [];
  const fault = (kind, text) => {
    (kind === 'bad' ? badArgs : cbErrors).push(text);
    if (!v63) return;   // only a 63 flag's boot reads them back at close (and no older spec meets the key)
    try {
      const f = JSON.parse(sessionStorage.getItem(FAULTS) || 'null') || { bad: [], cb: [] };
      f[kind].push(text); sessionStorage.setItem(FAULTS, JSON.stringify(f));
    } catch (e) {}
  };
  const typeOk = (t, v) => {
    if (t === 'string') return typeof v === 'string';
    if (t === 'int') return typeof v === 'number' && Number.isInteger(v);
    if (t === 'bool') return typeof v === 'boolean';
    if (t === '[string]') return Array.isArray(v) && v.every((x) => typeof x === 'string');
    if (t === '{string}') return !!v && typeof v === 'object' && !Array.isArray(v) && Object.keys(v).every((k) => typeof v[k] === 'string');
    if (t === 'image') return !!v && typeof v === 'object' && typeof v.mediaType === 'string' && typeof v.data === 'string';
    return true;   // a type intents.json does not name is not checked here
  };
  // A call's misfits against its method's args (each arg there, of its type, an optional one left out or present, no
  // other key), recorded; null when it fits or intents.json lists no such method.
  function checkArgs(name, a) {
    const spec = ARGS[name];
    if (!spec) return null;
    const o = a == null ? {} : a;   // Capacitor sends {} for no options
    const out = [];
    if (typeof o !== 'object' || Array.isArray(o)) out.push('options are not an object');
    else {
      Object.keys(spec).forEach((k) => {
        let t = String(spec[k]); const opt = t.slice(-1) === '?'; if (opt) t = t.slice(0, -1);
        if (o[k] === undefined) { if (!opt) out.push(k + ' missing'); return; }
        if (!typeOk(t, o[k])) out.push(k + ' is not ' + t);
      });
      Object.keys(o).forEach((k) => { if (!Object.prototype.hasOwnProperty.call(spec, k) && o[k] !== undefined) out.push(k + ' is not an argument'); });
    }
    if (!out.length) return null;
    fault('bad', name + ': ' + out.join('; '));
    return out;
  }

  // ---- typing replies (63): coachFetch (a callback method), coachCancel, coachLive ----
  const streams = [];
  const lives = [];
  const openAtt = {};   // an attempt's id -> its state, until its final answer (Capacitor's stored callback)
  let cbSeq = 1000;
  // A task of its own with no delay, as native answers come (fromNative), on no JavaScript timer: a spec's paused
  // Playwright clock does not hold them, and fake time does not move between them (the page's own waits, a 429's
  // retry-after say, then read exactly as under fetch). A delay (the knobs' ms) is a timer, which the clock does hold.
  const hopQ = [];
  let hopPort = null;
  const hop = (fn) => {
    if (!hopPort) {
      const mc = new MessageChannel();
      mc.port1.onmessage = () => { const f = hopQ.shift(); if (f) f(); };
      hopPort = mc.port2;
    }
    hopQ.push(fn); hopPort.postMessage(0);
  };
  const redact = (a) => {
    const c = copy(a);
    if (c && c.headers && typeof c.headers === 'object' && Object.prototype.hasOwnProperty.call(c.headers, 'x-api-key')) c.headers['x-api-key'] = '[redacted]';
    return c;
  };
  const streamCfg = (n, a) => {
    const k = knob('__fpShellStream');
    const c = typeof k === 'function' ? k(n, copy(a)) : Array.isArray(k) ? (k.length ? k[Math.min(n, k.length - 1)] : null) : k;
    return c && typeof c === 'object' ? c : {};
  };
  // One answer through the attempt's callback, as Capacitor's fromNative calls it; none after its final one.
  function deliver(st, data, err, final) {
    if (st.rec.final) return;
    if (final) {
      st.rec.final = true;
      st.timers.forEach(clearTimeout); st.timers = [];
      if (st.rec.id && openAtt[st.rec.id] === st) delete openAtt[st.rec.id];
    }
    if (data && typeof data === 'object' && data.t === 'live') st.lastLive = (data.texts || []).slice();
    st.rec.answers.push([err ? 'error' : (data && typeof data === 'object' ? String(data.t) : typeof data), err ? String(err.message || err) : copy(data), performance.now()]);
    try { if (err) st.cb(null, err); else st.cb(data); }
    catch (e) { fault('cb', 'coachFetch callback threw: ' + String((e && e.message) || e)); console.error(e); }
  }
  // A 200 reply's live answers: its non-empty text blocks so far, chunk characters a step (0: each block at its end).
  function liveSteps(text, chunk) {
    let d = null;
    try { d = JSON.parse(text); } catch (e) { d = null; }
    const blocks = d && Array.isArray(d.content) ? d.content.filter((b) => b && b.type === 'text' && typeof b.text === 'string' && b.text).map((b) => b.text) : [];
    const out = [];
    blocks.forEach((b, i) => {
      const before = blocks.slice(0, i);
      if (chunk > 0) for (let k = chunk; k < b.length; k += chunk) out.push(before.concat([b.slice(0, k)]));
      out.push(before.concat([b]));
    });
    return out;
  }
  // What an attempt answers once its request has come back (status, the three headers, the body as text).
  function planOf(st, status, hd, text) {
    const cfg = st.cfg;
    const done = () => ({ data: st.withId({ t: 'done', status, headers: hd, body: cfg.body !== undefined ? String(cfg.body) : text }), final: true });
    if (status !== 200) return [done()];
    const lv = liveSteps(text, cfg.chunk | 0).map((texts) => ({ live: texts }));
    const upTo = (k) => lv.slice(0, Math.max(0, Math.min(lv.length, k | 0)));
    // The end of an attempt whose live text showed, in Swift's order (FPUI StreamTransport: retract(), first in fail()
    // and before an error event's done): {texts: []} under the next seq, then the final in the task right after it (the
    // two go one after the other, no delay between). An attempt that showed none ends with its final alone, as retract()
    // sends nothing then. A cancel's final (the bridge's, after cancelNow) and a refusal (before any request; after output
    // Swift re-issues instead, D3) come by no retraction: a fail of reason cancelled or refused keeps none.
    const ending = (k, fin, keep) => { const u = upTo(k); return u.length && !keep ? u.concat([{ live: [], next: 0, ending: true }, fin]) : u.concat([fin]); };
    if (cfg.cut !== undefined) return ending(cfg.cut, { data: st.withId({ t: 'fail', reason: 'incomplete' }), final: true });
    if (cfg.error) {
      const e = cfg.error, h = { 'content-type': 'application/json' };
      if (e.retryAfter !== undefined) h['retry-after'] = String(e.retryAfter);
      return ending(e.after, { data: st.withId({ t: 'done', status: e.status || 529, headers: h,
        body: JSON.stringify({ type: 'error', error: { type: e.type || 'overloaded_error', message: e.message || 'Overloaded' } }) }), final: true });
    }
    if (cfg.fail) {
      const o = { t: 'fail', reason: cfg.fail.reason || 'network' };
      if (cfg.fail.code) o.code = cfg.fail.code;
      return ending(cfg.fail.after, { data: st.withId(o), final: true }, o.reason === 'cancelled' || o.reason === 'refused');
    }
    if (cfg.reject) return upTo(cfg.reject.after).concat([{ err: cfg.reject.message || 'rejected by the mock', final: true }]);
    if (typeof cfg.background === 'number') return ending(cfg.background, { data: st.withId({ t: 'fail', reason: 'background' }), final: true });
    if (cfg.bad) return upTo(cfg.bad.after).concat([{ data: cfg.bad.answer === undefined ? 'not an answer' : cfg.bad.answer, stop: true }]);
    if (cfg.hang !== undefined && cfg.hang !== false) return upTo(cfg.hang === true ? 0 : cfg.hang).concat([{ hang: true }]);
    if (cfg.retract !== undefined) return upTo(cfg.retract).concat([{ live: [] }, done()]);
    return lv.concat([done()]);
  }
  function runPlan(st) {
    const step = () => {
      if (st.rec.final || st.stopped) return;
      const it = st.plan[st.i++];
      if (!it || it.hang) return;
      if (it.live) deliver(st, st.withId({ t: 'live', seq: ++st.seq, texts: it.live.slice() }), null, false);
      else if (it.err) deliver(st, null, Object.assign(new Error(it.err), { code: 'UNAVAILABLE' }), true);
      else deliver(st, it.data, null, !!it.final);
      if (!it.stop && !st.rec.final) st.later(step, it.next !== undefined ? it.next : (st.cfg.delay | 0));
    };
    st.later(step, st.cfg.first !== undefined ? st.cfg.first : (st.cfg.delay | 0));
  }
  function coachFetch(a, cb, bad) {
    const cbid = typeof cb === 'function' ? String(++cbSeq) : '-1';
    const rec = { n: streams.length, id: a && typeof a.id === 'string' ? a.id : null, cbid, options: redact(a),
      keyed: !!(a && a.headers && typeof a.headers['x-api-key'] === 'string' && a.headers['x-api-key']),
      fetched: false, planned: false, answers: [], cancelled: false, final: false };
    streams.push(rec);
    if (typeof cb !== 'function') return cbid;   // Capacitor stores no callback: every answer would be dropped
    const cfg = streamCfg(rec.n, a);
    const st = { rec, cb, cfg, timers: [], seq: 0, i: 0, plan: null, stopped: false, lastLive: [],
      withId: (o) => { if (!cfg.noId && rec.id) o.id = rec.id; return o; } };
    st.later = (fn, ms) => {
      if (!((ms | 0) > 0)) { hop(fn); return; }
      const t = setTimeout(() => { const k = st.timers.indexOf(t); if (k >= 0) st.timers.splice(k, 1); fn(); }, ms | 0);
      st.timers.push(t);
    };
    if (rec.id) openAtt[rec.id] = st;
    const first = cfg.first !== undefined ? cfg.first : (cfg.delay | 0);
    if (bad) { st.later(() => deliver(st, st.withId({ t: 'fail', reason: 'refused', code: 'bad' }), null, true), 0); return cbid; }
    const refuse = window.__fpShell.refuse && window.__fpShell.refuse.coachFetch;
    if (refuse) { st.later(() => deliver(st, null, Object.assign(new Error(refuse), { code: 'UNAVAILABLE' }), true), 0); return cbid; }
    // below iOS 18 Swift's per-call check refuses off, once the options read (ShellBridge: validated, then streamOff)
    if (streamOS()) { st.later(() => deliver(st, st.withId({ t: 'fail', reason: 'refused', code: 'off' }), null, true), 0); return cbid; }
    if (cfg.refuse) { st.later(() => deliver(st, st.withId({ t: 'fail', reason: 'refused', code: String(cfg.refuse) }), null, true), first); return cbid; }
    if (cfg.reject && !(cfg.reject.after > 0)) { st.later(() => deliver(st, null, Object.assign(new Error(cfg.reject.message || 'rejected by the mock'), { code: 'UNAVAILABLE' }), true), first); return cbid; }
    if (cfg.hang === true) return cbid;
    rec.fetched = true;
    let p;
    try { p = Promise.resolve(window.fetch(a.url, { method: 'POST', headers: Object.assign({}, a.headers), body: a.body })); } catch (e) { p = Promise.reject(e); }
    // background true: the request is out and the app leaves before any of its answer is back (the shell's background
    // task runs out with no response begun): the end comes after `first`, and the answer, when it comes, goes nowhere
    const bgNow = cfg.background === true;
    if (bgNow) st.later(() => deliver(st, st.withId({ t: 'fail', reason: 'background' }), null, true), first);
    p.then(async (res) => {
      const hd = {};
      ['content-type', 'retry-after', 'request-id'].forEach((h) => { const v = res && res.headers ? res.headers.get(h) : null; if (v != null) hd[h] = v; });
      let text = '';
      try { text = await res.text(); } catch (e) { text = ''; }
      if (rec.final || st.stopped || bgNow) return;
      st.plan = planOf(st, res.status, hd, text);
      rec.planned = true;
      runPlan(st);
    }, () => {
      if (rec.final || st.stopped || bgNow) return;
      st.plan = [{ data: st.withId({ t: 'fail', reason: 'network' }), final: true }];
      rec.planned = true;
      runPlan(st);
    });
    return cbid;
  }
  function coachCancel(a) {
    const id = a && a.id, st = typeof id === 'string' ? openAtt[id] : null;
    if (st && !st.rec.final) {
      st.rec.cancelled = true; st.stopped = true;
      st.timers.forEach(clearTimeout); st.timers = [];
      let late = st.cfg.late | 0;
      const next = () => {
        if (st.rec.final) return;
        if (late > 0) {   // live answers already on their way when the cancel came
          late--;
          let texts = null;
          while (st.plan && st.i < st.plan.length) { const it = st.plan[st.i++]; if (it.live && !it.ending) { texts = it.live; break; } }
          deliver(st, st.withId({ t: 'live', seq: ++st.seq, texts: (texts || st.lastLive).slice() }), null, false);
          hop(next);
        } else deliver(st, st.withId({ t: 'fail', reason: st.cfg.onCancel ? String(st.cfg.onCancel) : 'cancelled' }), null, true);
      };
      hop(next);
    }
    return Promise.resolve({ ok: true, known: !!st });
  }
  function coachLive(a) {
    let parsed = null;
    try { parsed = JSON.parse(a && a.json); } catch (e) { parsed = null; }
    lives.push({ boot: a && a.boot, rev: a && a.rev, live: parsed && parsed.live, at: performance.now() });
    return Promise.resolve({ ok: true });
  }

  const handlers = { hello, status, reset, present, dismiss, model, selectTab, sheets, setSwitch, coachCancel, coachLive,
    visibility: () => Promise.resolve({ counted: false }) };
  const method = (name) => (a) => {
    calls.push(name === 'selectTab' ? [name, copy(a), { currentTab: window.currentTab }] : [name, copy(a)]);
    checkArgs(name, a);
    const th = knob('__fpShellThrow');
    if (Array.isArray(th) && th.indexOf(name) >= 0) throw new Error(name + ': thrown by the mock (__fpShellThrow)');
    if (window.__fpShell.refuse && window.__fpShell.refuse[name]) return Promise.reject(new Error(window.__fpShell.refuse[name]));
    // a misfit is recorded (checkArgs: close() fails on it) and answered as before: coachCancel and coachLive read their
    // options leniently, as Swift's PageMessage decodes them, and resolve (coachCancel {ok:true, known:false} for an id
    // that is missing, not a string, empty or of no open attempt; coachLive {ok:true}, what does not read dropped)
    try { return handlers[name] ? handlers[name](a) : Promise.resolve({}); } catch (e) { return Promise.reject(e); }
  };
  // a callback method (CAPPluginReturnCallback): (options, callback), the callback id returned at once
  const methodCb = (name) => (a, cb) => {
    calls.push([name, redact(a)]);
    const bad = checkArgs(name, a);
    const th = knob('__fpShellThrow');
    if (Array.isArray(th) && th.indexOf(name) >= 0) throw new Error(name + ': thrown by the mock (__fpShellThrow)');
    return coachFetch(a, cb, bad);
  };

  window.__fpShell = {
    flag, calls, refuse: {}, sent, sheetsLog, composer: '',
    of: (name) => calls.filter((c) => c[0] === name).map((c) => c[1]),
    models: () => calls.filter((c) => c[0] === 'model').map((c) => JSON.parse(c[1].json)),
    call: (name, args) => window.FPScreens.call(name, args || {}),
    // an intent through the shell's one queue, with its timeout ({timeout: true} once it has passed)
    ask: (name, args) => send(name, args),
    // the owner's tap in the funnel's order; returns the page's answer to tabs.select
    tap: (tab) => (live() ? runFunnel(tab, 'tap') : Promise.reject(new Error('off: no live tab root'))),
    // a deepLink or a stray the root redirected: the same funnel and its tabs.select
    select: (tab, source) => {
      if (source !== 'deepLink' && source !== 'stray') return Promise.reject(new Error('select: source is deepLink or stray'));
      return live() ? runFunnel(tab, source) : Promise.reject(new Error('off: no live tab root'));
    },
    // a geometry change the shell made on its own: tabs.bar with the next rev
    bar: (h, safe) => {
      if (!live()) return Promise.reject(new Error('off: no live tab root'));
      scene.bar = { h: h | 0, safe: safe | 0 }; scene.rev++; save();
      return send('tabs.bar', { h: h | 0, safe: safe | 0, rev: scene.rev });
    },
    // 68: the owner makes the workout full or small (its arrow, a tap on the small bar); the page's answer to workout.at
    size: (size) => workoutTo(size),
    // a native screen over the page falls on its own (a withdrawal, a third failure), and what needs it with it
    drop: (screen, why) => {
      if (!live() || !over(screen)) return Promise.reject(new Error('drop: a screen over the page, under a live tab root'));
      const on = (doc.negotiated || []).filter((p) => doc.off.indexOf(p) < 0), stay = R.depend(on.filter((p) => p !== screen), true);
      const gone = on.filter((p) => stay.indexOf(p) < 0);
      gone.forEach((p) => { doc.off.push(p); scene[p] = 'web'; if (p === 'workout') scene.back = null; });
      save();
      const told = sendAll(gone.map((p) => ['screens.off', { screen: p, why: p === screen ? why || 'withdrawn' : 'needs' }]));
      syncCovered(); syncBar();
      return told;
    },
    // the scene falls back (10.3's order); draft: the native composer's words
    fallBack: (why, draft) => {
      if (!live()) return Promise.reject(new Error('off: no live tab root'));
      if (draft !== undefined) window.__fpShell.composer = draft;
      return fallBackNow(why || 'failures');
    },
    state: () => ({ scene: copy(scene), doc: copy(doc), live: live(), composer: window.__fpShell.composer }),
    // 63: every coachFetch attempt, the coachLive payloads (parsed), the attempts still open, the misfits and throws
    streams, badArgs, cbErrors,
    lives: () => lives.map((l) => copy(l)),
    open: () => Object.keys(openAtt),
  };
  window.Capacitor.Plugins.TrovoShell = {};
  (arg.methods || []).forEach((n) => { window.Capacitor.Plugins.TrovoShell[n] = n === 'coachFetch' ? methodCb(n) : method(n); });
}

module.exports = { boot, assert, run, SEED, SHELLS, SHELL_METHODS, CANONICAL_61, CANONICAL_63, CANONICAL_65, CANONICAL_66, CANONICAL_67, CANONICAL_68, CANONICAL_69, MOCK_RULES, BASE_PAGE, shellFlag, is63, messageArgs, intentTimeouts };
