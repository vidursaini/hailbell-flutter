## 1.3.0

- Customers can attach a video in the chat, such as a screen recording of a bug. The phone compresses it before upload (up to 2 minutes), and your team watches it in the Hailbell inbox. Videos are kept 30 days. It turns on by itself; turning attachments off in Chat design turns videos off too. Android apps get the Media3 libraries for compression and playback (about 1 MB after R8).
- Replying to a video quotes it as "Video".
- Native SDKs: iOS 1.6.0, Android 1.6.0.

## 1.2.1

- The inbox now shows that a customer's app is built with Flutter, next to its Hailbell SDK version, in the customer details. The package tells Hailbell with each session, and your app changes nothing.
- Native SDKs: iOS 1.5.1, Android 1.5.1.

## 1.2.0

- Android 7 (API 24) and later. The Android SDK now runs on Android 7, down from Android 8 (API 26), so set `minSdk = 24` or higher. Apps already on 26 or above change nothing. On Android 7 there are no notification channels, so the SDK skips them, and a bug report's screenshot is drawn from the app's views instead of copied from the screen. No core library desugaring needed. The React Native config plugin now raises an app's `minSdkVersion` to 24 instead of 26.
- iOS 1.5.0 has no changes; it keeps the iOS and Android SDKs on the same version number.
- Native SDKs: iOS 1.5.0, Android 1.5.0.

## 1.1.4

- Reply time card wording. With "Show your local time" on, the card's last line now reads "It's 2:30 AM for Maya in the United States" where it used to drop "the". German, Italian, Portuguese and Dutch show the country in brackets. On Android the country is now named in the card's language when the phone uses a language the SDK has no words for.
- Native SDKs: iOS 1.4.1, Android 1.4.1.

## 1.1.3

- Edited and deleted replies. When your team edits a reply the customer had already read, the chat says "Edited" under it. A reply your team deletes shows "This message was deleted" in its place, in the customer's language. Earlier versions already showed the new wording, without the label.
- Native SDKs: iOS 1.4.0, Android 1.4.0.

## 1.1.2

- Reply time card. When the support AI hands a chat to your team while nobody is around, the chat shows when to expect a reply, in the customer's own time and language, with a button to turn on notifications. It goes away once the team replies, and the separate "turn on notifications" ask stays hidden while the card offers it.
- Native SDKs: iOS 1.3.0, Android 1.3.0.

## 1.1.1

- Flutter web. The plugin now runs on the web too: `Hailbell.configure` loads Hailbell's web widget (without its round chat button), and `open`, `identify` (identity token or `firebaseIdToken`), `setMetadata`, `track`, `unreadCount`, `unreadCountStream`, `onPaywall`, `darkMode`, `reset` and `deleteData` work with the same Dart code. Pass the app's Web platform App ID when `kIsWeb` is true. Push, bug report and other phone-only calls (including `log` and `logRequest`) do nothing in the browser, and `requestPermission`, `canNotify` and `handleNotification` return false, so shared code needs no checks. Desktop isn't supported.
- `setPushToken` no longer rejects tokens on the web when the browser runs on an iPhone.
- Native SDKs: iOS 1.2.0, Android 1.2.0.

## 1.1.0

- Bug reports carry the app's log and failed requests. `Hailbell.log('…')` keeps the last 50 lines and `Hailbell.logRequest(method:, url:, status:)` the last 10 failed requests (no answer, or status 400 and up), in memory on the device, sent only with a bug report the user sends. Query strings and secret-looking parts of addresses, passwords, tokens and keys are removed on the device. No bodies or headers.
- The chat shows a "Send a bug report" button when the team or the support AI asks for a report. It opens the report screen without a screenshot of the chat, and the user can add one from their photos.
- The report screen says the log and failed connections are sent too.
- Native SDKs: iOS 1.2.0, Android 1.2.0.

## 1.0.4

- Reply to one message: swipe a message to the right (or long-press and pick Reply) to answer it. The reply shows a quote of that message, and tapping the quote scrolls to the original. Messages from the team that quote one of the user's messages show the quote too. Nothing to set up.
- Native SDKs: iOS 1.1.6, Android 1.1.6.

## 1.0.3

- Bug reports, off by default: `shakeToReport` opens a report screen on a shake, `reportBug()` opens it from your own button, and `trackScreen()` records the last 10 screens sent with each report. The report (a screenshot the user can mark up or remove, a description, app version, device, OS and locale) arrives in the user's chat, tagged as a bug report. Nothing runs and no sensor is used while it is off.
- Native SDKs: iOS 1.1.5, Android 1.1.5.

## 1.0.2

- Android: a review card's button opens the app's Play Store listing instead of Play's in-app review sheet, which Play can skip without telling the app, so a tap did nothing. Google's in-app review library is no longer a dependency.
- Native SDKs: iOS 1.1.4, Android 1.1.3.

## 1.0.1

- The dashboard decides who customers see on replies. Each reply shows the photo of the teammate who wrote it in this app, and the header follows the app's chat design and each teammate's per-app photo.
- `setTeamPhoto` is deprecated. A bundled photo shows only until the chat first hears from Hailbell, and never once the app signs replies as the team, turns photos off, or sets a photo (or no photo) for this app in the dashboard.
- Native SDKs: iOS 1.1.4, Android 1.1.2.

## 1.0.0

- Stable. Tested on the iOS simulator (Swift Package Manager and CocoaPods builds; chat, dark mode, and reply and campaign pushes with the app open, in the background and closed) and on the Android emulator.

## 0.1.1

- iOS: builds with Xcode 27.2 (Swift 6.4). The Swift SDK read the device model off the main actor, which the new compiler rejects.

## 0.1.0

- First release. Wraps the Hailbell iOS (Swift) and Android (Kotlin and Compose) SDKs.
- Chat: `Hailbell.configure`, `open`, `identify` (identity token or Firebase ID token), `setMetadata`, `track`, `setPaywallPlacements`, `onPaywall`, `unreadCount`, `reset`, `deleteData`, `darkMode`, `asksForNotifications`, `setTeamPhoto`.
- Push: `Hailbell.setPushToken`, `HailbellPush.handleMessage` for `firebase_messaging`, `requestPermission`, `canNotify`, `setTags`, `setMarketing`, `optOut`, `onOpen` and `clearBadge` on iOS, `setAndroidOffersChannel`.
