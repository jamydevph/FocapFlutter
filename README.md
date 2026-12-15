# Focap

Block the noise, keep what you need.

Focap is an Android focus timer that blocks the apps you pick for as long as you choose, while everything else keeps working. You can always end a session early: it's a self-control tool, not a parental control.

<p align="center">
  <img src="screenshots/blocked-app.gif" width="260" alt="Opening Facebook during a focus session shows Focap's block screen">
</p>

## Features

- Pick the apps that distract you; everything else stays open
- Focus timer with presets from 15 minutes to 2 hours, or a custom length
- Blocking that keeps working with Focap closed, offline or after a reboot
- A block screen that names the app and shows the time left
- An optional end-of-session sound, even with the phone locked
- Session history, grouped by day and backed up to your account
- Light, dark and automatic themes
- Account with email sign-in, profile editing and full account deletion

## Screenshots

| Dashboard | Pick your apps | Focus session | Block screen |
|---|---|---|---|
| <img src="screenshots/dashboard.png" width="200" alt="Dashboard"> | <img src="screenshots/app-picker.png" width="200" alt="App picker"> | <img src="screenshots/active-session.png" width="200" alt="Active session"> | <img src="screenshots/block-screen.png" width="200" alt="Block screen"> |

| History | Settings | Accessibility permission | Dark theme |
|---|---|---|---|
| <img src="screenshots/history.png" width="200" alt="History"> | <img src="screenshots/settings.png" width="200" alt="Settings"> | <img src="screenshots/permission.png" width="200" alt="Permission screen"> | <img src="screenshots/dashboard-dark.png" width="200" alt="Dashboard in dark theme"> |

The screenshots use a local test account on the Firebase emulator, not real user data.

## Tech stack

Flutter · Dart · Riverpod · go_router · Firebase Auth · Cloud Firestore · sqflite · shared_preferences · Kotlin (AccessibilityService, platform channels, AlarmManager)

## Architecture

MVVM: View → ViewModel → Repository → Service. Blocking runs natively in Kotlin, so it doesn't depend on Flutter being alive.

```mermaid
flowchart TB
    subgraph Flutter["Flutter (Dart)"]
        View["Views<br/>ui/&lt;screen&gt;_screen.dart"] --> VM["ViewModels<br/>Riverpod Notifiers"]
        VM --> Repo["Repositories<br/>session · sync · account · app selection"]
        Repo --> Rules["domain/session_rules.dart<br/>pure Dart state machine"]
        Repo --> Services["Services<br/>Auth · Firestore · sqflite · preferences"]
        Repo --> Platform["BlockerPlatform<br/>MethodChannel + EventChannel"]
    end
    subgraph Android["Android (Kotlin)"]
        Plugin["BlockerPlugin"] --> Store["SessionStore<br/>active session record"]
        A11y["FocapAccessibilityService"] -->|"reads on every app switch"| Store
        A11y -->|"blocked app opened"| Block["BlockActivity<br/>block screen"]
        Plugin --> Alarm["SessionEndAlarm"] --> Receiver["SessionEndReceiver<br/>end notification"]
        Plugin --> Apps["InstalledApps<br/>launcher apps + icons"]
    end
    Platform <--> Plugin
    Services --> Local[("sqflite<br/>source of truth")]
    Services --> Cloud[("Cloud Firestore<br/>backup")]
```

```
focapflutter/lib/
├── core/      router, theme, shared widgets, utils
├── domain/    session rules (pure Dart)
├── data/      models, services, repositories
└── ui/        one folder per screen (View + ViewModel)

focapflutter/android/app/src/main/kotlin/com/jamydevph/focapflutter/
├── FocapAccessibilityService.kt   detects the foreground app, opens the block screen
├── BlockActivity.kt               the block screen
├── SessionStore.kt                the active session, read by the service
├── SessionEndAlarm.kt             the end-of-session sound
└── BlockerPlugin.kt               the channel Flutter talks to
```

## Key decisions

- **Blocking lives in Kotlin, not Dart.** The Accessibility service reads the active session from native storage on every app switch. Android can kill Flutter and blocking carries on. A Dart isolate or a polling foreground service would die with the process and cost battery.
- **A session ends by comparing time, not by an alarm.** The service blocks only while `now < endsAt`, so blocking stops on time by itself: no exact-alarm permission, nothing to reschedule after a reboot. An alarm is used only for the end sound, so a late or missed alarm costs a sound and never traps anyone.
- **sqflite is the source of truth; Firestore is a backup.** Every session is written on the phone first and uploaded later with its UUID as the document ID, so a retry never makes a duplicate. History works offline and comes back after a reinstall.
- **One `BlockerPlatform` interface.** The Android implementation talks to Kotlin over platform channels; a fake in-memory one lets the UI run anywhere. iOS would be a third implementation with no UI changes.
- **The riskiest logic is pure Dart.** Start, cancel, complete and reconcile live in one file with no Flutter or Firebase imports.
- **Privacy by default.** Focap never uploads which apps are installed or blocked. Firestore keeps only the account and session times, and security rules limit each user to their own data.
- **A self-control tool, not a parental control.** A session can always be ended early, and Focap says so.

## Getting started

```bash
cd focapflutter
flutter pub get
flutter run
```

Requires Flutter 3.47 or later and Android 8.0 (API 26) or later. After installing, turn on Focap's Accessibility service when the app asks.

### Running against the local Firebase emulator

```bash
cd focapflutter
firebase emulators:start --only auth,firestore --project focap-app-flutter
flutter run --dart-define=FOCAP_EMULATOR=true
```

Only a debug build with that flag connects to the emulator; every other build uses the real Firebase project.

### Release build

Create an upload keystore, then add `focapflutter/android/key.properties` (it is git-ignored, and so is the keystore):

```properties
storeFile=/absolute/path/to/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```

```bash
cd focapflutter
flutter build apk --release
flutter build appbundle --release
```

Without `key.properties` the release build falls back to the debug key, which is fine for testing but can't be uploaded to Play.

## Testing

Focap is verified with `flutter analyze` and a manual QA matrix of more than 100 scenarios run on the Android emulator: blocking with the app killed, offline and after a reboot, account switching, sync retries, Doze, large fonts and both themes.

## Privacy

Focap never uploads which apps are installed or blocked. Read the full [privacy policy](https://jamydevph.github.io/FocapFlutter/).
