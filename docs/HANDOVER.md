# Handover: Stillfast (state on 28 Dec 2026)

Read this first if you are a new Claude session picking up this project.

## The project
**Stillfast**, an intermittent fasting app for iPhone and Apple Watch, built for sale on the App Store by
its owner (Alisha). Native SwiftUI, iOS 26 / watchOS 26 minimum, project generated with **XcodeGen**
(`project.yml` → `xcodegen` → `Stillfast.xcodeproj`, which is not committed).

- Repository: `msalisha/fasting-app` (private), working branch **`claude/iphone-fasting-app-widget-ga1nfr`**
  (all work is here; nothing merged to `main`). Latest commit at handover is the one adding this file.
- Website: `msalisha/stillfast-site` (public, GitHub Pages, branch `main`), live at
  https://msalisha.github.io/stillfast-site/ (support) and `/privacy.html` (privacy policy).
- Bundle ID `com.alishasutcliffe.stillfast`; App Group `group.com.alishasutcliffe.stillfast`;
  iCloud container `iCloud.com.alishasutcliffe.stillfast` (CloudKit schema already deployed to Production).
- Support email: alishafoxxyfox@gmail.com. Seller: the owner as an individual.
- The owner is not a developer: give click-by-click steps, plain English, and ask for screenshots.

## What's built (all CI-green)
- **Today**: Liquid Glass design; ring + timer; preset goal chips (12–36h) or custom (30 min–7 days);
  edit start in place; end with Undo toast; fasting stages; calm milestone celebrations (goal reached,
  first fast, personal best, streaks 3/7/14/30/50/100, stage change).
- **History**: insight cards (streak, average, goals met, longest, Weight), month heat-map calendar,
  fasts grouped by week, swipe edit/delete with Undo, editor sheet.
- **Weight**: Apple Health body mass, 90-day chart with fasts shaded, log weight (permission asked only there).
- **Settings**: access/trial status, default goal, schedule (one-off start reminders for 14 days, skipped
  while fasting), stages guide, reminders, 5 accent colours + light/dark, Live Activity toggle, links.
- **Widgets**: Lock Screen (circular/rectangular/inline), Home small/medium, Lock Screen control toggle,
  Live Activity + Dynamic Island.
- **Apple Watch** app + complications; the iPhone is the single source of truth (WatchConnectivity:
  phone sends state, watch sends start/end/goal commands).
- **Storage**: SwiftData + CloudKit private DB in the App Group; schedule in iCloud key-value store.
- **Pricing**: free download; free non-consumable **7-Day Trial** (`com.alishasutcliffe.stillfast.trial7`) +
  **$4.99 non-consumable Full Access** (`com.alishasutcliffe.stillfast.full`), StoreKit 2. After the trial
  without buying: soft lock (history visible, a running fast can be ended; starting fasts, widgets, watch,
  reminders, Live Activity, Weight need the unlock). `Stillfast.storekit` is wired into the scheme for
  local testing.

## Rules that must not be broken
- **Every Date comparison goes through `Packages/FastingCore/Sources/FastingCore/DateCompare.swift`**
  (`isBefore`, `isAfter`, `Date.earlier/later/span`). Direct `<`, `<=`, `>`, `min`, `max` or `a...b` on
  `Date` crashed on the owner's iPhone (EXC_BAD_ACCESS at 0x0).
- Live Activity calls must run on the main thread (`LiveActivityController.sync` hops there itself).
- iPhone only: `TARGETED_DEVICE_FAMILY: "1"` is set per target in `project.yml` (upload was rejected
  before it was).
- Pure logic lives in `Packages/FastingCore` with unit tests (`swift test --package-path Packages/FastingCore`).
- CI (`.github/workflows/ci.yml`) runs the FastingCore tests and builds the app + widget + watch app on
  macOS for every push; wait for it to pass before telling the owner to pull.
- Commit messages end with the session attribution lines the environment gives you.

## Where we stopped: App Store submission
Done:
- First TestFlight upload worked earlier (build 1.0 (1)).
- Paid Apps agreement, banking and tax: Active (owner says).
- App record "Stillfast" exists in App Store Connect.
- Support and privacy pages are live (above).
- The owner reports the latest build runs on their Mac (step 1 of `docs/APP_STORE.md`).
- Listing text, review notes, App Privacy and age rating answers: `AppStore/`.

**Next (the reason for this handover):** create the two in-app purchases in App Store Connect,
exactly as in **step 1 of `docs/APP_STORE.md`**. The owner wants this done in the built-in browser of the
Claude desktop app. The owner signs in to App Store Connect themselves; never type their Apple account
password. Both purchases need: type Non-Consumable, the exact Product IDs, price (Free / USD 4.99),
availability all regions, English display name + description, and a review screenshot of the paywall
(the app's Settings → Access → Start free trial / Unlock screen; can be taken in the simulator).

Then, with the owner:
1. Test trial, purchase and restore in Xcode with `Stillfast.storekit` (no real money).
2. Archive (Any iOS Device (arm64)) → Distribute → App Store Connect; test on TestFlight with a Sandbox
   account.
3. Screenshots in the simulator (6.9-inch iPhone + Apple Watch), see `AppStore/listing.md`.
4. Fill the 1.0 version page from `AppStore/`, attach the build and both IAPs, App Privacy "Data Not
   Collected", price Free, submit for review (`docs/APP_STORE.md` steps 4–6).

## Still open
- Apple **Team ID** never received: `DEVELOPMENT_TEAM` in `project.yml` is blank, so the owner picks the paid
  team in Xcode for all four targets (Stillfast, StillfastWidget, StillfastWatch, StillfastWatchWidget)
  after every `xcodegen`. Ask for it once and put it in `project.yml`.
- Not yet seen on a real device: the Insight-cards History, Weight screen, paywall and milestone
  animations. Ask for screenshots after the owner runs them.
- First switch to the Settings tab was slow in a Debug build; check again in a TestFlight build.

## Useful files
- `docs/APP_STORE.md` (submission checklist), `docs/TESTFLIGHT.md` (upload steps), `AppStore/` (listing text)
- `project.yml` (targets, entitlements, Info.plist keys), `Stillfast.storekit`
- `App/Store/AccessStore.swift`, `App/Store/PaywallView.swift`, `Shared/AccessCache.swift`
- `Shared/FastStore.swift` (all writes), `Shared/Persistence.swift`, `Shared/Reminders.swift`
- `App/PhoneSession.swift` + `Watch/WatchModel.swift` + `Sync/WatchSync.swift` (watch link)
