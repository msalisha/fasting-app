# Uploading Stillfast to TestFlight

TestFlight installs Stillfast on your iPhone over the air: no cable, and no 7-day expiry.
It also proves that signing, iCloud and uploading work before the app goes to App Review.

Do steps 1 and 2 once. Repeat steps 3 to 5 for every new build.

## 1. Create the app in App Store Connect (once)

1. Go to <https://appstoreconnect.apple.com> → **Apps** → **+** → **New App**.
2. Fill in:
   - Platforms: **iOS**
   - Name: **Stillfast** (if it's taken, try "Stillfast: Fasting Timer")
   - Primary language: **English (U.K.)** or **English (U.S.)**
   - Bundle ID: **com.alishasutcliffe.stillfast** (it is there because the app has been built from Xcode with your paid team)
   - SKU: **stillfast-001** (any text; only you see it)
   - User access: **Full Access**
3. Click **Create**. This also reserves the name.

## 2. Turn on iCloud for real users (once, and again whenever the data format changes)

TestFlight and App Store builds use iCloud's **Production** environment. Until the database
layout is copied there, syncing quietly does nothing.

1. Go to <https://icloud.developer.apple.com> and sign in.
2. Open **CloudKit Database**, choose the container **iCloud.com.alishasutcliffe.stillfast**.
3. Click **Deploy Schema Changes…** (bottom left), check the list shows **CD_FastRecord**, then **Deploy**.

If the container or `CD_FastRecord` is missing, run the app from Xcode once on your phone,
start and end a fast, wait a minute, then reload the page.

## 3. Archive and upload (every build)

In Terminal:

```bash
cd ~/fasting-app
git pull
xcodegen
open Stillfast.xcodeproj
```

In Xcode:

1. Check **Signing & Capabilities** shows your paid team for **Stillfast** and **StillfastWidget**.
2. At the top, set the run destination to **Any iOS Device (arm64)**.
3. **Product → Archive**. When it finishes, the **Organizer** window opens.
4. Select the new archive → **Distribute App** → **App Store Connect** → **Distribute**.
   Keep **Manage Version and Build Number** ticked, so each upload gets a new build number.
5. Wait for "Uploaded to Apple".

## 4. Wait for processing

Apple emails "The following build has completed processing" in 10 to 30 minutes.
The build then appears under **App Store Connect → Stillfast → TestFlight**.

## 5. Install on your iPhone

1. First time only: **TestFlight → Internal Testing → +**, name the group "Me", add yourself.
   Tick **Enable automatic distribution** so new builds reach you without this step.
2. Install the **TestFlight** app from the App Store on your iPhone, sign in with the same Apple ID.
3. Open TestFlight → **Stillfast** → **Install**. It replaces the copy installed from Xcode;
   your fasts stay on the phone.

Fasts that synced while running from Xcode live in iCloud's *Development* environment, so
another device won't see them. From now on, everything syncs through *Production*.

## Things to start now (they take days on Apple's side)

- **Paid Apps agreement:** App Store Connect → **Business**: accept the Paid Apps agreement,
  add bank account and tax forms. Needed before the Pro purchase can be sold.
- **Website:** create a public GitHub repository called `stillfast-site`. The privacy policy and
  support pages go there (they are prepared in the App Store readiness step).

## If something goes wrong

| Message | What to do |
|---|---|
| "No accounts with App Store Connect access" | Xcode → Settings → Accounts: add your Apple ID and pick the paid team. |
| "No suitable application records were found" | Step 1 isn't done, or the bundle ID doesn't match. |
| "Invalid Bundle… Missing Info.plist value" or "ITMS-…" email | Forward the email text to Claude. |
| Build stuck in "Processing" for over an hour | Normal on busy days; check again later. |
| Archive is greyed out | The run destination is a simulator; pick **Any iOS Device (arm64)**. |
