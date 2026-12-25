# LankaSpend

A modern, **100% offline-first** personal finance & bank SMS auto-tracking Android app built with **Flutter (Dart)** and a **native Kotlin Android bridge**, tailored for Sri Lanka (**LKR / Rs.**).

---

## Key Features

### 1. Smart Sri Lankan Bank SMS Auto-Tracker (Native Kotlin Bridge)
- Uses a custom **`MethodChannel`** + **`EventChannel`**, **`BroadcastReceiver`** (`RECEIVE_SMS`), and **`ContentResolver`** (`READ_SMS`) — zero deprecated third-party SMS plugins.
- Even when LankaSpend is closed, incoming bank SMS alerts are queued locally and processed automatically on next launch.
- Supports **Commercial Bank (ComBank)**, **Sampath Bank**, **BOC**, **People's Bank**, **HNB**, **NTB**, **Seylan**, **DFCC**, **FriMi**, **Genie**, **NDB**, **Pan Asia Bank**, **Cargills Bank**, **Union Bank**, and generic `LKR`/`Rs.` formats.
- **Strict Junk Filter**: Ignores OTPs, verification codes, promotional/offer SMS, login alerts, and declined/failed transactions.
- **Auto-Categorization**: Maps Sri Lankan merchants (`PickMe`, `Uber`, `Keells`, `Cargills`, `Arpico`, `Dialog`, `Mobitel`, `SLT`, `CEB`, `NWSDB`, `Daraz`, `Netflix`, `Spotify`, `LIOC`, `Ceypetco`, etc.) automatically.
- **SHA-256 Deduplication**: Prevents duplicate imports from dual-SIM or repeated inbox scans.
- **SMS Lab**: Includes a live **SMS Parser Tester** and **Custom Keyword/Merchant Rules** editor.
- **Local Notifications**: Alerts you whenever a bank SMS transaction is auto-logged.

### 2. Five Modern Material 3 Screens
1. **Home Dashboard**: Gradient balance card with **Safe to Spend Today**, horizontal Accounts/Wallets carousel, **Pending SMS Review** card, and recent activity.
2. **Transactions**: Grouped by date, search bar, filters (`All`, `Expense`, `Income`, `Bank SMS`, bank/category), swipe to edit/delete with undo, and receipt photo indicators.
3. **Analytics**: Interactive `fl_chart` **Category Donut Chart**, **6-Month / 7-Day Income vs Expense Bar Chart**, and **Top Merchants** breakdown.
4. **Budgets & Goals**: Monthly category budgets with 80% / 100% color warnings + visual Savings Goals grid supporting **custom cover photos**.
5. **Settings & SMS Lab**: SMS auto-tracking toggle, 30/90-day inbox scan, SMS Parser Tester, Custom Rules, Dark/Light/System theme, Biometric/PIN lock (`local_auth`), and offline JSON/CSV backup & restore.

### 3. Quick Entry & Privacy
- Built-in **calculator keypad** bottom sheet (`+`, `-`, `×`, `÷`, `=`) with receipt photo attachments (`image_picker`) and full-screen zoomable viewer.
- 100% on-device **SQLite** (`sqflite`) storage. Zero cloud servers, zero analytics, zero ads.

---

## Building & Downloading the APK via GitHub Actions

1. Push this repository to GitHub with `main` as the default branch.
2. GitHub Actions automatically runs `.github/workflows/build-apk.yml`:
   - Sets up **Java 17** and **Flutter stable**.
   - Runs `flutter pub get` and `flutter test` (unit tests for `SmsParserService`).
   - Runs `flutter build apk --release`.
   - Uploads `LankaSpend-latest.apk` as a workflow artifact **and** publishes it to **GitHub Releases** (`latest`).
3. On your Android phone, open **Releases → LankaSpend Latest APK**, download `LankaSpend-latest.apk`, and install it.

> **Production Signing Tip:** For your own Play Store / permanent install signing key, configure a release keystore via GitHub Secrets and replace the `debug` signing config in `android/app/build.gradle.kts`.

---

## Running Locally

```bash
flutter pub get
flutter test
flutter run
```
