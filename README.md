# Keka Auto Clock (iOS)

An iPhone app that clocks you in and out on Keka's **web clock-in**, with reminders at your set times. It's the iOS companion to the Android app, using the same Keka web APIs, so **no location permission** is involved.

## Important: how "automatic" works on iOS

iOS does not let an app run a silent task at an exact time the way Android does. So this app does not punch fully on its own. Instead, at your set clock-in and clock-out times it sends a **reminder notification with a Clock in / Clock out button**. Tapping that button punches on Keka in the background, without opening the app. You also get **Clock in now / Clock out now** buttons in the app.

If you want fully hands-off clocking on iOS, that needs a small server sending a push at the right time. This app keeps it simple and server-free.

## Home-screen widget

Add the **Keka Clock** widget (small or medium) to your home screen. It shows your current status and a single button:

- Clocked out → a **Clock in** button. Clocked in → a **Clock out** button. One tap punches on Keka right from the widget, without opening the app (iOS 17+).
- On a day the app skips — a weekend (when "Weekdays only" is on) or your skip date — it shows the reason and no button.

The widget reads your signed-in session through an App Group shared with the app, so you sign in once in the app and the widget just works.

## How it works

- You sign in once through Keka's own login page (OTP and all). The app reads the tokens the page stores and keeps them on the phone, along with your Keka address, so it works for any `*.keka.com` tenant.
- It reads your current state from `attendancedayrequests` (the most recent punch) and punches with `webclockin`, with your note on clock-in. The short-lived token is refreshed with the refresh token.
- Settings: clock-in and clock-out times, a random spread, weekdays only, and the clock-in note.

## Build and install (needs a Mac with Xcode)

1. Open `KekaAutoClock.xcodeproj` in Xcode. (The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `project.yml`; run `xcodegen generate` if you change the file list.)
2. Select your team under Signing & Capabilities for **both** targets — the app (`KekaAutoClock`) and the widget (`KekaAutoClockWidget`). With "Automatically manage signing" on, Xcode registers the bundle IDs and the shared **App Group** (`group.com.halfmoonlabs.kekaautoclock`) for you.
3. Build and run on a device or simulator.

> The App Group lets the widget read the session the app captured. It's already declared in both targets' entitlements; you only need to pick your team.

### Sharing with friends (TestFlight)

To put this on friends' iPhones you need an **Apple Developer account ($99/year)**. With it:

1. Archive the app (Product > Archive) and upload to App Store Connect.
2. Add it to **TestFlight** and invite testers by email or a public link (up to 10,000). Builds last 90 days, and updates are automatic for testers.

One developer account can share with the whole group. The free Apple ID route only installs on your own device and expires after 7 days, so it isn't practical for a group.

## Privacy

The app collects nothing and sends nothing anywhere except Keka's own pages. Your sign-in stays on your phone.

## Status

Verified compiling for the iOS Simulator on GitHub Actions (Xcode 16.4) — both the app and the widget extension build clean. It has not yet been run on a device; that happens when it's signed and sent to TestFlight. The approach mirrors the working Android app.

## License

MIT.
