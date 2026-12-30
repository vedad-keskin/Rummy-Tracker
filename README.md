# Rummy Tracker

A Flutter mobile app for tracking scores and all-time win rankings across Rummy (Remi) card game sessions. Fully offline, with support for English and Bosnian.

---

## Features

- **Score sheet** — The game is written out like a paper score pad: one column per player, one line per round, totals on top
- **Quick entry** — Score each player left to right with the Win, Hand and Rummy buttons (`-40`, `-140`, `-500`) or the keypad, and see the new total as you type
- **Live places** — Each player's place updates with every score and the leader's column turns yellow (lowest score wins); equal totals share a rank (1st, 1st, 3rd)
- **Fits any screen** — Landscape puts the keypad beside the sheet, larger groups scroll sideways, and very large scores shrink or shorten (`2.1B`) instead of overlapping
- **Session resume** — In-progress games are auto-saved and can be resumed after closing the app
- **Player management** — Add, rename, and delete players from a persistent roster
- **All-time rankings** — A podium of career wins and win rates; every player tied for the lowest final total receives one full win
- **Past games and records** — Every finished game keeps its full score sheet, and the lowest total, longest winning streak, most Rummy rounds and longest game are worked out from them
- **Dynamic game editing** — Tap any past score to correct it, and add or remove players mid-game from the Players button; you choose the points a late joiner starts with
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
| Splash | The logo rises and three cards are dealt and turned over; they are the menu |
| Main Menu | Entry point with Play, Players, and Ranking navigation |
| How to Play | A game in eight picture steps to swipe through |
| Player Selection | Choose 2+ players from the roster to start a game |
| Score Tracking | Core game screen — the score sheet, round entry, and game controls |
| Winner Screen | The winner on a playing card; the Analytics button turns it over to the totals chart and the key moments of the game |
| Players | Add, edit, and delete the player roster |
| Ranking | Podium of wins and win rates, records, and past games |
| Past Game | The score sheet of a finished game, read only, with its analytics |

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
│   ├── splash_screen.dart             # Loads the table and language, then opens the menu
│   ├── menu_intro.dart                # Intro animation of the menu
│   ├── table_picker_screen.dart       # Tries on the table colors
│   ├── main_layout.dart               # Main menu
│   └── how_to_play_screen.dart        # Illustrated steps of a game
├── game_flow/
│   ├── phase_one_selection.dart       # Player selection
│   ├── phase_two_tracking.dart        # Live score tracking
│   ├── tracking/                      # Score sheet, keypad, and bottom sheets
│   ├── phase_three_win.dart           # Winner card and analytics
│   ├── late_join.dart                 # Starting points of players who join mid-game
│   ├── score_chart.dart               # Totals by round
│   ├── game_analytics.dart            # Chart and key moments of a finished game
│   └── game_moments.dart              # Best and worst round, lead
├── players_section/
│   └── players_screen.dart            # Player CRUD
├── ranking_section/
│   ├── ranking_screen.dart            # Podium, records, and past games
│   ├── ranking_stats.dart             # Win rates and records
│   └── past_game_screen.dart          # Score sheet of a finished game
├── components/
│   ├── how_to_play_button.dart
│   ├── language_switch.dart           # EN / BS toggle
│   └── team_credits_dialog.dart       # Easter egg credits on a joker that turns over
└── offline_db/
    ├── player_service.dart            # Player model + persistence
    ├── game_state_service.dart        # Game state save/restore
    ├── game_history_service.dart      # Finished games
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

The paper update card animates in and out, shows download progress, and offers
Restart or Later when ready. Restart waits for pending score/player saves and
retries failed writes before allowing Google Play to install. All copy supports
English and Bosnian; reduced motion uses a brief fade. Other platforms skip updates.

Verify delivery with two updater-enabled builds through a Google Play testing
track or internal app sharing. The offered build needs a higher version code and
the same application/signing identity. Older builds without this updater cannot
show it. See [Google's testing guide](https://developer.android.com/guide/playcore/in-app-updates/test).

## Version

**v3.4.0 (build 13)**

To prepare another Google Play bundle, follow [RELEASE.md](RELEASE.md).
For example: “Bump the version and prepare a bundle. What's new: …”
