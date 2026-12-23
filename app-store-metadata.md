# App Store Metadata

Source of truth for App Store Connect & TestFlight copy. Update here, then paste into App Store Connect.

## App Information

**App Name** *(30 char limit)* — as registered in App Store Connect

```
Fitness Programmer
```

Renamed in App Store Connect on 2026-09-15 (was "Supero — AI Trainer"; bare "Supero" and "Alzo" were both reserved by unreleased app records). The product was renamed throughout the app to match (2026-09-15): home-screen name, app title, watch app, widgets, share extension, privacy policy and How It Works. Kept as-is on purpose: the `Supero/` backup folder and `supero-backup-*.json` filenames, the developer/copyright lines, and all bundle ids. The app icon is still the Supero "S" mark — replace it when there is a new one. Ships from build 47 onward; builds up to 46 show "Supero" on the device.

**Subtitle** *(30 char limit)*

```
AI-built training programmes
```

**Promotional Text** *(170 char limit, editable any time without review)*

```
Start in five taps — no account, no key needed. Your AI coach builds a custom plan, tracks every set, and mirrors your Apple Watch live. We never see your data.
```

**Description** *(4000 char limit)*

```
Fitness Programmer is a private, no-account training tracker with an AI coach that builds your programme around your goals, schedule, and equipment.

Start lifting in five taps: the built-in starter programme writes an 8-week block on your phone — no account, no API key, nothing to sign up for. Or tell the AI coach what you want to train for — strength, size, a 5K, getting back in shape — and it generates a fully custom multi-week programme in seconds. Push, pull, legs, runs, rest days; the cadence matches your week, not someone else's template.

WHAT'S INSIDE

• Starter programme — Five questions, zero setup: an 8-week block built on-device around your gear and schedule
• AI Coach — Conversational programme building, weekly reviews, mid-cycle tweaks, honest RPE-based progression
• Log — Workout runner with rest timer on your Lock Screen, plus runs, body tracking, and 14 sports with fully customizable fields
• Apple Watch — Log sets from your wrist; phone and watch mirror each other set by set, live
• CrossFit — Build WODs from a 56-movement library and track your repeated benchmarks
• Apple Health — Watch workouts (runs, rides, swims, pickleball, and more) land in your log with one tap or by themselves; finished lifts can be saved to Health
• Progress — Streaks, strength trends, PRs, weekly volume, activity mix, repeated-WOD bests
• Widgets — Today's session on your Home Screen and Lock Screen
• Library — 260+ exercises with your history, PRs, form cues, and per-exercise notes; add your own in two taps
• Programme — Visual training plan with week-by-week notes and PR attempts

PRIVATE BY DESIGN

Every workout, run, weigh-in, and chat is kept on your device, with a backup in your own iCloud Drive if you use it. We have no servers and never see any of it. No accounts. No tracking. No ads. No analytics.

The optional AI Coach uses your own Anthropic API key. What it needs to coach you (your messages, recent training, and profile) goes directly from your phone to Anthropic.

WHAT YOU NEED

• Nothing. The starter programme, logging, progress charts, watch app, and widgets all work out of the box.
• Optional: your own Anthropic API key (console.anthropic.com) unlocks the AI Coach.

Made for lifters, runners, and anyone who wants their training plan to actually be theirs.
```

**Keywords** *(100 char limit, comma-separated, no spaces between commas)*

```
workout,gym,training,coach,strength,running,tracker,crossfit,cycling,log,lifting,hypertrophy,split
```

Do not include words already in the app name or category — Apple indexes those automatically. (`fitness` and `health` were dropped on 2026-09-15: the first is now in the app name, the second is the category.)

**Support URL** *(required)*

```
https://github.com/drizzy603/personal-trainer/issues
```

**Marketing URL** *(optional)*

```
https://drizzy603.github.io/personal-trainer/
```

**Privacy Policy URL** *(required)*

```
https://drizzy603.github.io/personal-trainer/privacy.html
```

**Category**

- Primary: Health & Fitness
- Secondary: Lifestyle

**Age Rating**: 4+ (no objectionable content, no ads)

## App Review Contact

```
Email: robertokalanisosa@outlook.com
```

Set in App Store Connect → My Apps → Fitness Programmer → App Information → App Review Information.

## TestFlight

**Beta App Description** *(shown to external testers before install)*

```
Fitness Programmer is a private AI-powered training tracker. Beta testers will help shape the AI Coach experience and verify the programme-building flow on real devices. Your data is kept on your phone — no accounts needed.
```

**What to Test** *(shown in TestFlight app)*

```
1. Open the Coach tab and walk through the intake to generate a programme
2. Log a session under the Log tab — try editing sets, reps, RPE
3. Switch the active session day; check Progress reflects it
4. Settings → How the app works should fully render
Report any layout glitches, crashes, or AI Coach errors.
```

**Beta App Review Information** *(required for external testers)*

- Contact email: `robertokalanisosa@outlook.com`
- Demo account: not applicable (no login required)
- Notes for reviewer:

```
No account or API key is required to use the app: the built-in starter intake (Log tab → "Build my starter plan", five taps) generates a full 8-week programme on-device, and logging, progress, the watch app, and widgets all work without any credentials. The optional AI Coach uses the reviewer's/user's own Anthropic API key: open Settings → AI Coach, paste a valid Anthropic key. Without a key, the Coach tab shows a connect screen (with a pointer to the starter programme) but everything else is fully functional.
```

## What's New in 1.2 (release notes — paste at submission)

```
Fitness Programmer 1.2 is the Health release — your training now lives on your wrist, your watch, and your rings.

• Apple Watch app: run today's session from your wrist — live heart rate, rest timer with haptics, and one-tap set logging. Finished sessions count toward your Activity rings and sync straight into your log.
• Watch-face complication: today's session, one tap from the face.
• Import any workout from Apple Health — rides, swims, pickleball, and 10 more — with optional background sync.
• Finished lifts can save to Apple Health (opt-in).
• Readiness score (opt-in): sleep, HRV, and resting heart rate distilled into one number on your Today screen.
• Two looks — Heavyweight (paper, blue, lime) and Lime (green and black) — with widgets and the rest-timer Live Activity matching your pick.
• Redesigned Progress tab: smoother charts, PR forecasts, and a clearer weekly picture.
• Customizable Log tabs, per-activity fields, and a CrossFit session builder.
• Share cards: turn a finished session into a poster.
• Proactive coach: weekly reviews, plateau fixes, and post-session debriefs.
```

*(ASC field limit is 4000 chars; this is ~1000. Trim bullets from the bottom if a shorter note is preferred.)*

## Build Checklist (per upload)

- [ ] Run `./release-ios.sh` from the project root — bumps `CURRENT_PROJECT_VERSION` and runs `npx cap copy ios`
- [ ] Bump `MARKETING_VERSION` only on user-facing release version changes (manual edit in Xcode → target → General → Version)
- [ ] In Xcode: destination = "Any iOS Device (arm64)"
- [ ] Product → Archive → Distribute App → App Store Connect → Upload
- [ ] Answer "No" if asked about encryption export compliance (declared in Info.plist via `ITSAppUsesNonExemptEncryption=false`, but Xcode may re-confirm)

## Submission Day Playbook

Run top-to-bottom once Apple Developer verification clears.

### 1. Apple Developer portal (developer.apple.com)
- Identifiers → **+** → App IDs → App → Bundle ID **`app.kt.trainer`** (explicit) → Capabilities: enable **HealthKit** and **App Groups** (the app entitlements carry both; App Groups backs the share extension + timer widget via `group.app.kt.trainer`) → Continue → Register
- App Groups → **+** → register group **`group.app.kt.trainer`** if the capability step didn't create it
- The project has three signed targets: **App**, **TrovoShareExtension**, **TrovoTimerWidget**. With "Automatically manage signing" Xcode registers the extension bundle IDs itself on first archive — no manual App IDs needed for them, but each target needs the Team set (step 3).
- Note the **Team ID** (top-right of the portal, 10 chars)
- Skip cert/profile manual creation — Xcode "Automatically manage signing" handles both on first archive with `-allowProvisioningUpdates`

### 2. App Store Connect (appstoreconnect.apple.com)
- My Apps → **+** → New App
  - Platform: iOS
  - Name: **Fitness Programmer**
  - Primary language: English (U.S.)
  - Bundle ID: `app.kt.trainer` (dropdown picks up the registered identifier)
  - SKU: `supero-001`
  - User access: Full
- App Information:
  - Category: Health & Fitness / Lifestyle
  - Privacy Policy URL: `https://drizzy603.github.io/personal-trainer/privacy.html`
- Pricing and Availability: Free, all territories
- App Privacy: answer **No** to "Do you or your third-party partners collect data from this app?" → label reads **Data Not Collected**. (ASC shows no data-type checkboxes on the "No" path — there is nothing to tick.)
  - Rationale to keep on file: we run no server and receive nothing. What leaves the device goes to the user's own accounts: backups to their iCloud Drive, and training data (imported Apple Health workouts and the readiness score included) to Anthropic under their **own** API key — with each chat message and, once a key is saved, by itself for the note on Today and the review after a workout finished on the phone. GitHub Pages gets the update requests (no personal data, the IP address only). Not collection by us or our partners. Disclosed in privacy policy sections 2–4, 6 and 7. Health writes ("Save lifts to Apple Health" on the phone, off by default; the watch app's own workouts, on by default) go device → HealthKit only and are likewise not collection; background delivery processes workouts on-device.
  - **To settle before any submission** (found 2026-12-23, spec 150's round):
    - Guideline 5.1.2(i) wants a clear disclosure and explicit permission before personal data is shared with third-party AI. The key screens say that the key stays on the device and that Anthropic bills for it; decide on a sentence about what is sent, the automatic requests included, with a tap to agree before the first one. The words of those screens are also in the golden models and FPKit's fixtures and tests.
    - Guideline 5.1.3(ii) forbids personal health information in iCloud. The iCloud copy leaves Health's heart rate and calories out of the logs, but copies the Coach chat whole, and the app's own "Recovery check" message writes HRV, resting heart rate and sleep into it. Decide whether the chat stays out of that copy.
    - Answer the questionnaire again with the automatic requests to Anthropic in mind.
  - If App Review pushes back on Health data + the AI Coach, the fallback is to redo the questionnaire as: Health & Fitness → collected → App Functionality only → Not linked to identity → No tracking.
- Age Rating: 4+ (no objectionable content, no tracking, no ads, no UGC)
- Version 1.0 → paste from sections above:
  - Subtitle, Promotional Text, Description, Keywords
  - Support URL, Marketing URL
  - **Screenshots → 6.9" slot:** drag the PNGs from `screenshots/out/` (9 as of the last reshoot; ASC accepts up to 10). ASC will upscale for 6.7" + smaller automatically. **Reshoot first if the UI has changed since the PNGs were captured** — check the build stamp in the capture vs. current.
- App Review Information:
  - Email: `robertokalanisosa@outlook.com`
  - Notes: paste from "Beta App Review Information" → Notes for reviewer above
- Build: assign once the archive uploads (next step)

### 3. Archive + upload (local, simplest path)
```bash
./release-ios.sh                      # bumps CURRENT_PROJECT_VERSION + cap copy
open ios/App/App.xcodeproj
```
In Xcode:
- Signing & Capabilities → Team = your team, **for all three targets** (App, TrovoShareExtension, TrovoTimerWidget — the dropdown will populate after verification clears)
- App target → Signing & Capabilities: confirm **HealthKit** and **App Groups** (`group.app.kt.trainer`) show without errors; add via **+ Capability** if Xcode flags the entitlements. TrovoShareExtension needs the same App Group. The portal App ID must have both capabilities enabled (step 1).
- Destination dropdown → "Any iOS Device (arm64)"
- Product → Archive
- Organizer window → Distribute App → App Store Connect → Upload → Automatic signing → Done
- Wait ~10 min for processing, then back in ASC: Version 1.0 → Build → pick the new build

### 4. TestFlight smoke test (before submitting for review)
- TestFlight tab → Internal Testing → add yourself as tester (uses Apple ID associated with the developer account)
- Install via TestFlight on real iPhone → run through:
  - Coach intake → programme generation
  - Log a session, edit sets
  - Switch tabs, open Settings → How the app works
  - Verify hybrid loader: Settings → About should show "App build YYYYMMDD-N · Up to date"

### 5. Submit for review
- Version 1.0 → Add for Review → Submit
- Expected review time: 24–48h. Common rejection causes for this app:
  - **Guideline 4.7 (live updates)** — if reviewer flags the hybrid loader, fallback is to drop `server.url` work and ship bundled-only (memory note in `project_pt_ios_capacitor.md`)
  - **Guideline 5.1.1 (data collection)** — privacy policy already covers this; reference `privacy.html`
  - **API key requirement** — Notes for reviewer already explains the BYO-key model

### Optional: enable CI auto-upload (post-launch)
The `release` job in `.github/workflows/ios-build.yml` is gated `if: false`. To enable for future versions:
1. App Store Connect → Users and Access → Keys → **+** → role Developer → download `.p8` (one-time)
2. Export distribution cert from Keychain as `.p12` → `base64 -i cert.p12 | pbcopy`
3. GitHub repo → Settings → Secrets and variables → Actions → add:
   - `BUILD_CERTIFICATE_BASE64` (paste base64 cert)
   - `P12_PASSWORD` (cert export password)
   - `KEYCHAIN_PASSWORD` (any string)
   - `APPLE_TEAM_ID` (from dev portal)
   - `APP_STORE_CONNECT_KEY_ID` (10-char from ASC)
   - `APP_STORE_CONNECT_ISSUER_ID` (UUID from ASC)
   - `APP_STORE_CONNECT_PRIVATE_KEY` (full contents of `.p8`, including BEGIN/END lines)
4. Flip `if: false` → `if: github.ref == 'refs/heads/main'` in `.github/workflows/ios-build.yml`

### Optional: empty-state Log screenshot
Standalone PWA on the sim has real data. To capture an empty-state shot without losing it, paste in Web Inspector:
```js
// Backup + clear
localStorage.kt_routine_screenshot_backup = localStorage.kt_routine;
localStorage.removeItem('kt_routine');
location.reload();
```
Take the shot via `./screenshots/take-shot.sh log-empty`, then restore:
```js
localStorage.kt_routine = localStorage.kt_routine_screenshot_backup;
localStorage.removeItem('kt_routine_screenshot_backup');
location.reload();
```
