# App Privacy and age rating answers

## App Privacy (App Store Connect → Stillfast → App Privacy)
- "Do you or your third-party partners collect data from this app?" → **No, we do not collect data from this app.**
  - Fasts are stored on the device and synced through the user's own private iCloud (Apple's CloudKit
    private database); the developer can't see them.
  - Apple Health weight is read and written on the device only.
  - Purchases go through Apple; the app doesn't receive payment details.
  - No analytics, no ads, no tracking, no third-party SDKs.
- Privacy Policy URL: https://msalisha.github.io/stillfast-site/privacy.html

## Age rating (App Information → Age Rating)
Answer **None / No** to every content question. Under "Medical or Treatment Information" choose
**Infrequent/Mild** (the fasting stages guide is general wellness information). Expected result: 12+.
If unsure, choose None everywhere except that one.

## Export compliance
Already answered in the app (`ITSAppUsesNonExemptEncryption = NO`): no extra steps.
