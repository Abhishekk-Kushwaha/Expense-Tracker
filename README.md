# penny. — a premium, smooth money tracker in Flutter

| Overview | Transactions | Accounts | Add | Dark |
|---|---|---|---|---|
| ![](docs/screenshots/overview.png) | ![](docs/screenshots/transactions.png) | ![](docs/screenshots/accounts.png) | ![](docs/screenshots/add.png) | ![](docs/screenshots/overview-dark.png) |

## Run it

```bash
flutter pub get
flutter run            # Android / iOS device or emulator
```

**Install on your phone (no computer needed):** open
https://github.com/Abhishekk-Kushwaha/Expense-Tracker/releases/latest/download/penny.apk
on your Android phone, then tap the download to install. Every push to `main` builds and
publishes a new release (`.github/workflows/build-apk.yml`). Installing a newer
one updates the app and keeps your data.

Checked with Flutter **3.27** and **3.50** (`flutter analyze` clean, tests pass).
To rename the app, change `kAppName` in `lib/theme/tokens.dart`.

## Project map

```
lib/
  main.dart                    app entry, theme mode, edge-to-edge system bars
  theme/
    tokens.dart                ★ colors (light+dark), radii, spacing, MOTION, type
    app_theme.dart             ThemeData + bouncy scroll behaviour
  data/
    models.dart                Account, Txn, Category (money = int paise)
    database.dart              ★ SQLite on the device: tables, migrations, reads/writes
    store.dart                 MoneyStore (ChangeNotifier) + MoneyScope: in-memory copy,
                               every change is written to SQLite
  utils/format.dart            ₹1,23,456 formatting, week/day helpers
  widgets/
    primitives.dart            Pressable, cards, aurora gradient, SegmentedPill,
                               AmountText (count-up), switches, sheets
    charts.dart                animated bar chart + net-worth area chart (CustomPainter)
    chrome.dart                TopBar, MonthSwitcher, Avatar (Hero), FloatingNav
    tiles.dart                 transaction / account rows
  screens/
    shell.dart                 tabs, fade-through, hide-on-scroll "Scan & pay"
    overview_screen.dart
    transactions_screen.dart
    accounts_screen.dart
    add_transaction_sheet.dart custom keypad
    profile_screen.dart
```

## How saving works

Everything is stored in an on-device **SQLite** database (`penny.db`, via `sqflite`).

- **Each change is its own committed write.** Adding, deleting or undoing a
  transaction writes just that row. Once the `Future` completes, it's on disk and
  survives the app being killed, a phone restart or an app update.
- **The UI never waits to read.** The store keeps an in-memory copy, so screens
  stay instant. On a write it updates memory first, then saves; if the save
  fails it rolls the change back and shows "Couldn't save".
- **The add sheet closes only after the save is confirmed.** Before that, the
  button shows "Saving…".
- **Upgrading from the first version:** data saved by the old
  `shared_preferences` version is imported once, in one transaction. The old copy
  is deleted only after the import succeeds.
- **Schema changes later:** bump `_version` in `database.dart` and add an
  `if (from < 2)` block in `_migrate`. Never edit old blocks.
- **Proof:** `test/storage_test.dart` saves data, closes the database and reopens
  a fresh store from the same file, i.e. a real restart. Run `flutter test`.

## What makes it feel "premium" (the rules this code follows)

1. **One design-token file.** Every color, radius, duration and curve comes from
   `tokens.dart`. Consistency is most of what reads as "premium".
2. **Warm off-white background, white cards, near-black ink.** No pure
   `#000`/`#FFF` page, no Material blue. One accent (the orange dot).
3. **Huge, tight numbers.** Inter Tight 700 with negative letter-spacing, tabular
   figures, small raised ₹. The amount is the hero of every screen.
4. **Everything you touch reacts.** `Pressable` scales to 0.96 and springs back
   with `easeOutBack`, plus a haptic tick. No ripples (`NoSplash`).
5. **Things glide, they don't jump.** Segmented thumbs and the nav highlight slide
   (`AnimatedAlign`), numbers count up, bars grow in a stagger, the chart draws
   itself, the month label slides the way you navigate, cards fade up on entry.
6. **One curve family.** `Motion.emphasized` (`Cubic(0.2, 0, 0, 1)`) at 160/320/650 ms.
7. **Bouncing scroll everywhere + edge-to-edge.** The content runs under the
   transparent status and navigation bars and fades out under the floating nav.
8. **Bundled variable fonts** (`assets/fonts`, OFL licensed). No font flash,
   works offline.
9. **Real dark mode**, not inverted colors: its own palette in `AppColors.dark`.

## Signing

- Every APK is signed with **one stable key**, so new builds install as updates.
- By default that's the shared **sideload key** `android/app/sideload.keystore`
  (password `android`, alias `penny`). It's public in this repo: fine for
  installing on your own phone, **not** for the Play Store.
- **Before the Play Store:** create a private key (`keytool -genkeypair ...`) and
  add the repo secrets `PENNY_KEYSTORE_BASE64` (`base64 -w0 key.jks`),
  `PENNY_KEYSTORE_PASSWORD`, `PENNY_KEY_ALIAS` and `PENNY_KEY_PASSWORD`. CI then
  signs with it automatically. Phones with a sideload-signed build installed
  need to uninstall once (export a CSV first) before installing the newly signed one.

## Next steps

- **Scan & pay:** `mobile_scanner` to read UPI QR codes, then open
  `upi://pay?...` with `url_launcher`.
- **Cloud backup / sync:** push the SQLite rows to Firebase or Supabase. The
  `MoneyDb` class is the only place that touches storage.
- **Edit a transaction:** `MoneyDb.putTxn` already upserts. Add an edit sheet
  that reuses the add sheet.
- **Home-screen widgets:** `home_widget`.
- **Daily reminder:** `flutter_local_notifications` (the toggle already exists).
- **Lent & borrowed:** a `Person` model plus a `TxnType.lend/borrow`.
