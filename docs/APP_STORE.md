# Submitting Stillfast to the App Store

Pricing: the app is **free to download**, with a free **7-Day Trial** and a one-time **$4.99 Full Access**
unlock (both in-app purchases). Listing text and answers are in `AppStore/`.

## 1. Create the two in-app purchases (once)
App Store Connect → Apps → Stillfast → **Monetization → In-App Purchases** → **+**:

| Type | Reference name | Product ID | Price | Display name | Description |
|---|---|---|---|---|---|
| Non-Consumable | 7-Day Trial | `com.alishasutcliffe.stillfast.trial7` | Free (USD 0.00) | 7-Day Trial | Try every feature of Stillfast free for 7 days. |
| Non-Consumable | Stillfast Full Access | `com.alishasutcliffe.stillfast.full` | USD 4.99 | Stillfast Full Access | Unlock Stillfast for good. One-time purchase. |

For each: add the English localization, availability (all countries), and a **Review screenshot**: a
screenshot of the purchase screen (Settings → Access → Unlock in the app). Leave Family Sharing on for
Full Access if you like (optional).

The product IDs must match exactly; the app looks them up by these IDs.

## 2. Test the purchase before uploading
- In Xcode, the Stillfast scheme already uses `Stillfast.storekit`: run on the simulator or iPhone, start the
  trial, buy, delete the app, reinstall, Restore. No real money.
- To see the trial end: Xcode → Debug → StoreKit → **Manage Transactions**, delete the trial, or speed up
  time in the StoreKit file's Editor → **Time Rate**.

## 3. Upload the build
Same as `docs/TESTFLIGHT.md` step 3: `git pull`, `xcodegen`, **Any iOS Device (arm64)**, **Product →
Archive**, **Distribute App → App Store Connect**. Check all four targets use your paid team.
Then on TestFlight, test the trial with a **Sandbox** Apple Account (App Store Connect → Users and Access →
Sandbox → Testers; on the iPhone: Settings → Developer → Sandbox Apple Account).

## 4. Fill in the version page
App Store Connect → Stillfast → **iOS App 1.0**:
- Screenshots (6.9-inch iPhone and Apple Watch), see `AppStore/listing.md`.
- Promotional text, description, keywords, support URL, marketing URL, copyright: `AppStore/listing.md`.
- **Build**: pick the uploaded build.
- **In-App Purchases and Subscriptions**: add both purchases to this version (they're reviewed together the
  first time).
- **App Review Information**: notes from `AppStore/review-notes.md`; no sign-in needed; your contact details.
- **Version release**: "Manually release" if you want to choose the launch moment.

## 5. App information and pricing
- **App Information**: category Health & Fitness (secondary Lifestyle), age rating answers from
  `AppStore/app-privacy.md`, privacy policy URL.
- **App Privacy**: "Data Not Collected" (details in `AppStore/app-privacy.md`).
- **Pricing and Availability**: price **Free** (USD 0.00); the $4.99 is the in-app purchase.

## 6. Submit
Press **Add for Review**, then **Submit to App Review**. Review usually takes 1 to 3 days. If Apple asks a
question or rejects something, forward the message.
