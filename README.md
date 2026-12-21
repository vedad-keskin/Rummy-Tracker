# Rummy Tracker

A Flutter mobile app for tracking scores and all-time win rankings across Rummy (Remi) card game sessions. Fully offline, with support for English and Bosnian.

---

## Features

- **Live score tracking** — Add rounds one player at a time with preset score buttons (`-40`, `-140`, `-500`) or free-entry input
- **Auto-sort leaderboard** — Rankings update as scores are entered (lowest score wins); equal totals share a rank (1st, 1st, 3rd)
- **Session resume** — In-progress games are auto-saved and can be resumed after closing the app
- **Player management** — Add, rename, and delete players from a persistent roster
- **All-time rankings** — Every player tied for the lowest final total receives one full career win
- **Dynamic game editing** — Edit past round scores, remove players mid-game, or add new players to an ongoing session
- **Bilingual UI** — Full English and Bosnian language support, switchable at any time
- **Animated UI** — Splash screen, card suit animations, score transitions, and screen change effects throughout

---

## Scoring System

Rummy uses a **lowest-score-wins** model. Points are negative:

| Event | Points |
|---|---|
| Regular Win | −40 |
| Going Out (Hand) | −140 |
| Rummy Win | −500 |
| Custom | whole number from −2,147,483,648 to +2,147,483,647 |

---

## Screens

| Screen | Description |
|---|---|
| Splash | Animated launch screen with orbiting card suit symbols |
| Main Menu | Entry point with Play, Players, and Rankings navigation |
| Player Selection | Choose 2+ players from the roster to start a game |
| Score Tracking | Core game screen — round entry, live table, and game controls |
| Winner Screen | Celebration screen showing the winner and final session standings |
| Players | Add, edit, and delete the player roster |
| Rankings | All-time win leaderboard with gold/silver/bronze styling |

---

## Tech Stack

| | |
|---|---|
| Framework | Flutter (Dart SDK `^3.9.2`) |
| State management | `provider ^6.1.2` |
| Local storage | `shared_preferences ^2.3.3` |
| Localization | Custom lightweight i18n (flat string maps, no `flutter_localizations`) |
| Theme | Material 3, dark mode only, seeded from `Colors.deepPurple` |
| Networking | Offline score storage; Google Play updates on Android |

---

## Project Structure

```
lib/
├── main.dart                          # App entry, Provider setup
├── layouts/
│   ├── splash_screen.dart             # Animated launch screen
│   └── main_layout.dart               # Main menu
├── game_flow/
│   ├── phase_one_selection.dart       # Player selection
│   ├── phase_two_tracking.dart        # Live score tracking
│   └── phase_three_win.dart           # Winner celebration
├── players_section/
│   └── players_screen.dart            # Player CRUD
├── ranking_section/
│   └── ranking_screen.dart            # All-time leaderboard
├── components/
│   ├── how_to_play_button.dart
│   ├── rules_dialog.dart              # Paginated rules dialog
│   ├── language_switch.dart           # EN / BS toggle
│   └── team_credits_dialog.dart       # Easter egg credits
└── offline_db/
    ├── player_service.dart            # Player model + persistence
    ├── game_state_service.dart        # Game state save/restore
    ├── language_service.dart          # Language ChangeNotifier
    ├── translations_en.dart
    └── translations_bs.dart
```

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) installed
- An Android or iOS device/emulator

### Run

```bash
flutter pub get
flutter run
```

### Build (Android)

```bash
flutter build apk --release
```

---

## Google Play updates

Android checks for flexible Google Play updates after the splash and on foreground
resume at the main menu. Prompts wait until games and dialogs are closed. Automatic
consent prompts are limited to once per 24 hours per offered version code.

The frosted update card animates in and out, shows download progress, and offers
Restart or Later when ready. Restart waits for pending score/player saves and
retries failed writes before allowing Google Play to install. All copy supports
English and Bosnian; reduced motion uses a brief fade. Other platforms skip updates.

Verify delivery with two updater-enabled builds through a Google Play testing
track or internal app sharing. The offered build needs a higher version code and
the same application/signing identity. Older builds without this updater cannot
show it. See [Google's testing guide](https://developer.android.com/guide/playcore/in-app-updates/test).

## Version

**v3.3.0 (build 12)**

To prepare another Google Play bundle, follow [RELEASE.md](RELEASE.md).
For example: “Bump the version and prepare a bundle. What's new: …”
