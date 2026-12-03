# GrowTrack

**A personal growth and productivity tracker for Android, built with Flutter.**

GrowTrack helps you measure how you actually spend your time, keep daily tasks and
goals under control, reflect on each day, and watch your growth build up into
streaks, levels and monthly analytics — all stored locally on the device.

<p align="left">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.47-02569B?logo=flutter&logoColor=white">
  <img alt="Dart" src="https://img.shields.io/badge/Dart-3.13-0175C2?logo=dart&logoColor=white">
  <img alt="Material 3" src="https://img.shields.io/badge/Material-3-6750A4">
  <img alt="Riverpod" src="https://img.shields.io/badge/Riverpod-3-42A5F5">
  <img alt="Drift" src="https://img.shields.io/badge/Drift-SQLite-FFB020">
</p>

---

## 1. Overview

This repository is the final project for the Android Development course. It is a
real, runnable Android application (not a web app), written in Dart 3 / Flutter
with Material 3, and it implements every mandatory requirement from the course
specification. The code follows a feature-based clean architecture:

```
UI (screens)  →  Riverpod Notifier / Provider  →  Repository  →  Drift (SQLite) / Dio + Retrofit (REST)
```

No screen contains SQL, HTTP calls or business calculations. Everything flows
through injected repositories and testable domain classes.

---

## 2. Features

### Onboarding
- Three animated introduction pages explaining tracking, streaks and reflection.
- Skip or finish; the choice is persisted in SharedPreferences.

### Local profile (sign up / login / logout / profile)
- Create a username, "log in" to an existing local profile, edit it and log out.
- **Honest scope:** GrowTrack has no backend. This is a *local profile*, not
  authentication. No password is collected or stored, and the UI and this README
  say so explicitly. There is no fake "secure login".

### Dashboard
- Today's productivity percentage with an animated gradient ring.
- Useful hours, tasks completed today, current streak, open tasks.
- Daily mood and daily goal progress.
- Productivity level badge (Gentle Start / Building Momentum / Strong Rhythm /
  Peak Flow).
- Daily motivational quote from a real REST API (with offline cache).
- Quick actions to every tracker, plus an insight preview.

### Tasks
- Create, edit, delete, complete and re-open tasks.
- Priority (Low/Medium/High), category (Study/Work/Sport/Reading/Personal/Other),
  optional deadline and notes.
- Detail screen and a real lazy `ListView.builder` with filters for all / today /
  upcoming / overdue / completed, and per-category filtering.
- Swipe to delete with confirmation; changes appear instantly through Drift streams.

### Productivity tracker
- Useful vs unproductive hours per day, with live percentage preview.
- `percentage = usefulHours / (usefulHours + unproductiveHours) * 100`, guarded
  against division by zero and validated (0–24 h, no negatives).
- Daily, weekly and monthly averages, useful-hour totals, level, and history.
- Past days can be selected and corrected.

### Daily journal — “Memorable Moment of the Day”
- Best moment, what I learned, personal thoughts and reflections.
- One entry per date, editable and deletable, with a list of previous entries.

### Mood tracker
- 😀 Happy, 😐 Normal, 😢 Sad, 😴 Tired, 😡 Angry, optional note.
- Mood history and real distribution statistics.

### Daily goals
- Target hours for study, workout, reading and personal goals.
- Progress against targets with quick +15 m / +30 m / +1 h logging and custom values.

### Monthly analytics
- Average productivity, growth vs the previous month, best and weakest day,
  total useful hours and completed tasks.
- Four fl_chart visualisations fed by real rows: productivity line chart,
  useful-hours bar chart, weekly growth chart and mood distribution pie chart.
- Rule-based insights (see section 7).

### Calendar
- Month navigation, real lazy grid, per-day productivity intensity.
- Tap a day for productivity, completed tasks, mood and journal entry, with
  direct links to the journal editor and tracker.

### Streaks and achievements
- Consecutive productive days, longest streak, weekly streak and monthly streak.
- Badge achievements at 3, 7 and 30 productive days with animated cards and a
  celebration dialog when one unlocks.

### Productivity level system
| Range | Level |
|---|---|
| 0 – <30 % | 🌱 Gentle Start |
| 30 – <60 % | 📈 Building Momentum |
| 60 – <80 % | 🚀 Strong Rhythm |
| 80 – 100 % | 🔥 Peak Flow |

Boundaries are half-open so every percentage belongs to exactly one level; this is
covered by a unit test that walks 0 → 100 in 0.5 steps.

### Notifications and background work
- Daily task / journal / mood reminders using `flutter_local_notifications`.
- Android 13+ `POST_NOTIFICATIONS` runtime permission flow, with the real system
  state shown in settings.
- A Workmanager periodic task that runs when the app is closed: it reads
  preferences from SQLite, **writes newly reached achievements to the database**,
  and posts a reminder notification.
- “Run check now” in settings executes the same work immediately for demos.

### Settings
- System / Light / Dark theme (persisted, default dark).
- Username editing, profile screen, logout.
- Reminder toggles and reminder time.
- Reset statistics, or reset everything to first launch.
- Data survives app restarts (SQLite + SharedPreferences).

### Bonus
- Pomodoro focus timer with focus/break cycles, session counter and notification
  when a session completes. It keeps running while navigating between screens.

---

## 3. Technology stack

| Concern | Technology |
|---|---|
| Language / framework | Dart 3, Flutter 3.47, Material 3 |
| State management | Riverpod 3 (`Notifier`, `NotifierProvider`, `StreamProvider`, `FutureProvider`) |
| Navigation | go_router 18 (`StatefulShellRoute` + path-argument routes) |
| Database | Drift 2 + SQLite, reactive `watch()` streams, migrations |
| Key-value storage | SharedPreferences |
| Networking | Dio 5 + Retrofit-style interface (retrofit_generator) |
| JSON | json_serializable typed models |
| Charts | fl_chart 1.x |
| Animations | Flutter animation framework (`TweenAnimationBuilder`, implicit animations) |
| Notifications | flutter_local_notifications 22.3.1 |
| Background tasks | Workmanager 0.10 |
| Image caching | cached_network_image (declared for future remote artwork) |
| Testing | flutter_test + mocktail |
| Lints | flutter_lints 6 |

> `flutter_local_notifications` is pinned to `^22.3.1` because v23 requires
> `compileSdk 37`, which the installed Android Gradle Plugin (9.1) does not
> support. 22.3.1 compiles against SDK 36 and has the same API used here.

---

## 4. Architecture

```
lib/
├── core/
│   ├── constants/      enums (DB-stable), app constants
│   ├── errors/         AppException + message mapping
│   ├── router/         routes + GoRouter with session redirects
│   ├── theme/          Material 3 light/dark themes, palette, spacing
│   └── utils/          date and formatting helpers
├── data/
│   ├── api/            Retrofit interface, DTOs, Dio factory
│   ├── database/       Drift tables, database, DAOs, migrations
│   ├── providers/      Riverpod dependency injection
│   ├── repositories/   one repository per feature, typed models
│   └── services/       notifications, Workmanager background isolate
├── domain/             pure testable logic (no Flutter widgets, no SQL)
│   ├── insights_engine.dart
│   ├── level_system.dart
│   ├── productivity_calculator.dart
│   └── streak_calculator.dart
├── features/<feature>/
│   ├── application/    Notifiers + providers (screen state)
│   └── presentation/   screens and widgets
├── shared/widgets/     GlassCard, ProgressRing, AsyncStateView, StatTile, …
├── app.dart            MaterialApp.router + theme wiring
└── main.dart           SharedPreferences, notifications, Workmanager, ProviderScope
```

**Rules enforced throughout**
1. Screens only render state and forward user actions.
2. Business rules live in `domain/` or notifiers, never in widgets.
3. No SQL and no HTTP in `presentation/`.
4. All data access goes through an injected repository.
5. Riverpod providers handle DI (`data/providers/di_providers.dart`).
6. Drift `watch()` streams drive all lists and statistics — no manual refresh.
7. Typed models everywhere (Drift data classes, `QuoteResponse`, `ProductivityDay`, …).
8. Shared widgets remove duplication; `AsyncStateView` standardises the four states.

State preservation: screen state lives in Notifiers and `StatefulShellRoute`
`IndexedStack` keeps each tab alive; text controllers live in `State` objects, so
rotation does not reset filters, forms or tab position.

---

## 5. Database structure

Drift/SQLite, schema version 2, foreign keys enabled, migrations implemented in
`lib/data/database/app_database.dart`.

| Table | Key columns | Constraints / relations |
|---|---|---|
| `tasks` | id, title, notes, category, priority, due_date, is_completed, completed_at, created_at, updated_at | primary key, unique title length 1–160 |
| `productivity_records` | id, date, useful_hours, unproductive_hours, note | `UNIQUE(date)` — one row per day |
| `mood_records` | id, date, mood, note | `UNIQUE(date)` |
| `journal_entries` | id, date, best_moment, learned, thoughts, reflection | `UNIQUE(date)` |
| `daily_goals` | id, date, type, target_hours | `UNIQUE(date, type)` |
| `goal_progress` | id, goal_id → daily_goals.id, date, achieved_hours | **foreign key, ON DELETE CASCADE** |
| `achievements` | id, code, title, description, threshold_days, unlocked_at | `UNIQUE(code)`, seeded 3/7/30 |
| `user_settings` | id = 1, username, onboarding_done, theme_mode, reminder flags, reminder_time | singleton row |

- `goal_progress` is the second relational table with a real foreign key; deleting
  a goal cascades its progress rows.
- Migration v1 → v2 adds `user_settings.reminder_time`, demonstrating a real
  `MigrationStrategy.onUpgrade`.
- Reactive reads: `TaskDao.watchTasks`, `ProductivityDao.watchAll`,
  `MoodDao.watchForDay`, `JournalDao.watchAll`, `GoalDao.watchDay`,
  `AchievementDao.watchAll`, `SettingsDao.watchSettings`.
- The task list reads only from SQLite, so it works fully in airplane mode.

---

## 6. REST API

- **Endpoint:** `GET https://dummyjson.com/quotes/random` (public, no API key).
- **Client:** Dio with 8 s timeouts, wrapped in a Retrofit-style abstract class
  (`lib/data/api/quote_api.dart`) generated by `retrofit_generator`.
- **Typed model:** `QuoteResponse { id, quote, author }` generated by
  `json_serializable` (`lib/data/api/models/quote_response.dart`).
- **Repository:** `QuoteRepository.fetchQuote()` returns a `DailyQuote`, caches the
  last successful response as JSON in SharedPreferences, and on network failure
  returns the cached quote marked `fromCache: true`.
- **UI:** dashboard `QuoteCard` renders loading (skeleton), success, cached badge,
  and an error state with a **Retry** button. A failed request never blocks the
  rest of the dashboard, and the app remains fully usable offline.

Verified manually: the endpoint returned HTTP 200 with the expected JSON shape.

---

## 7. Insights (not AI)

`lib/domain/insights_engine.dart` generates recommendations with local statistics:

- strongest weekday and weekday vs weekend comparison,
- this week vs last week trend,
- consistency (days tracked in the last 7),
- mood ↔ productivity correlation,
- weak daily goals,
- task throughput compared with the previous week.

The UI labels them as rule-based and states that **no external AI service is used**.

---

## 8. Notifications and background work

- Channels and permission handling live in
  `lib/data/services/notification_service.dart`; `POST_NOTIFICATIONS` is declared
  in `android/app/src/main/AndroidManifest.xml`.
- `lib/data/services/background_service.dart` registers a periodic Workmanager
  task (15 min, the platform minimum, so it can be demonstrated live). The
  top-level `backgroundCallbackDispatcher` runs in a separate isolate, opens the
  same Drift database, unlocks achievements (a real write) and posts a reminder
  based on the enabled switches and whether today's journal/mood is missing.
- Settings exposes “Run check now” and “Test” to demonstrate both paths without
  waiting for the scheduler.

---

## 9. Installation

### Requirements
- Flutter 3.47+ (Dart 3.13+)
- Android SDK 36, an emulator or device with Android 8+ (minSdk 24)
- Java 17

### Steps

```bash
flutter pub get
dart run build_runner build        # Drift DAOs + Retrofit + JSON
flutter analyze                    # must report no issues
flutter run                        # debug build on the connected device
flutter build apk --debug          # or build an installable APK
```

If Gradle reports unaccepted licences, run `flutter doctor --android-licenses`
once and accept them.

### Screenshots

The app ships with a dark theme by default and a complete light theme; both are
switchable in **Settings → Appearance**.

Screenshots are **not committed to this repository**. The APK installs and
launches on the `Medium_Phone` AVD, but this headless emulator never returned a
frame from `adb shell screencap` (the command stalled), so no screenshot could
honestly be captured. To add them for submission:

1. `flutter run` on a device/emulator.
2. Complete onboarding and add a task, hours, mood and journal entry so the screens
   have real data.
3. Capture the dashboard, tasks, analytics and calendar in dark mode.
4. Switch to Light in Settings and repeat.
5. Save as `docs/screenshots/dark-*.png` and `docs/screenshots/light-*.png`, then
   reference them here with `![Dashboard](docs/screenshots/dark-dashboard.png)`.

---

## 10. Testing

```bash
flutter test                       # all 48 tests
flutter test test/unit             # 45 unit tests
flutter test test/widget           # 3 widget/UI tests
flutter analyze                    # 0 issues
```

### Unit tests (`test/unit`)

| File | Covers |
|---|---|
| `productivity_calculator_test.dart` | formula, division-by-zero, clamping, averages, growth, best/worst day |
| `level_system_test.dart` | every boundary and the “exactly one level” invariant |
| `streak_calculator_test.dart` | current/longest/weekly/monthly streaks, missing today |
| `insights_engine_test.dart` | need-more-data, weekday/weekend, best weekday, goals, mood correlation |
| `task_repository_test.dart` | create, reactive stream, completion timestamps, update, delete, validation, filters |
| `productivity_repository_test.dart` | one row per day, percentages, validation, delete |
| `journal_repository_test.dart` | save, update-in-place, empty rejection, delete, reactive day stream |
| `task_list_controller_test.dart` | Riverpod Notifier with a mocktail fake repository |

### Widget / UI tests (`test/widget`)

| File | Covers |
|---|---|
| `app_navigation_test.dart` | dashboard → tasks → analytics → journal → settings via bottom nav, empty state |
| `task_flow_test.dart` | create task through the form, reactive list update, complete it, detail route by id, edit route |
| `auth_flow_test.dart` | login rejects an unknown local profile, sign up redirects to dashboard, SharedPreferences persistence |

Widget tests use an in-memory Drift database (`AppDatabase.forTesting`) and a fake
`QuoteApi`, so they are fully offline and deterministic.

---

## 11. Requirement mapping

| # | University requirement | Implementation | Verification | Status |
|---|---|---|---|---|
| 1 | ≥4 screens incl. list, detail, form | `features/tasks/presentation/task_list_screen.dart`, `task_detail_screen.dart`, `task_form_screen.dart` (+13 more screens) | widget tests navigate list → detail → edit | **DONE** |
| 2 | Real lazy list or grid | `ListView.builder` in `task_list_screen.dart` and `journal_screen.dart`; `GridView.builder` in `calendar_screen.dart` | code + widget tests render lists | **DONE** |
| 3 | Material 3 + custom colours + light/dark | `core/theme/app_theme.dart`, `app_colors.dart`; toggle in `settings_screen.dart` | `flutter analyze`, APK build; theme switch not visually inspected | **PARTIAL** |
| 4 | Lifecycle + rotation state | Notifiers hold screen state; `StatefulShellRoute.indexedStack`; controllers in `State` | code review only, no device rotation test | **PARTIAL** |
| 5 | Riverpod Notifier / NotifierProvider | `task_providers.dart`, `task_form_controller.dart`, `productivity_providers.dart`, `journal_providers.dart`, `session_controller.dart`, … | `task_list_controller_test.dart` | **DONE** |
| 6 | go_router + bottom nav + argument route | `core/router/app_router.dart`, `features/shell/presentation/app_shell.dart`; `/tasks/:id`, `/journal/:date` | `app_navigation_test.dart`, `task_flow_test.dart` | **DONE** |
| 7 | Loading / error / empty / data states | `shared/widgets/state_views.dart` `AsyncStateView`, used by every data screen | widget tests hit loading & empty; error path coded + retry | **DONE** |
| 8 | REST API: Dio + Retrofit + typed JSON | `data/api/quote_api.dart`, `data/api/models/quote_response.dart`, `quote_repository.dart` | endpoint returns 200; fake API in widget tests; failure path coded | **PARTIAL** (real-device call not run) |
| 9 | Repository pattern + DI | `data/repositories/*`, `data/providers/di_providers.dart` | repository + notifier tests | **DONE** |
| 10 | Drift DB, ≥2 tables, reactive queries | `data/database/*` (8 tables, FK, migration, `watch()` streams) | repository tests + reactive widget tests | **DONE** |
| 11 | SharedPreferences survives restart | `settings_repository.dart` (theme, onboarding, session) | `auth_flow_test.dart` asserts the stored value | **DONE** |
| 12 | Main list offline | tasks read only from SQLite; no network in task path | structural; airplane mode not physically tested | **PARTIAL** |
| 13 | Workmanager task + Android 13 permission | `background_service.dart`, `notification_service.dart`, manifest permissions | code + settings “Run check now”; not executed on a device | **PARTIAL** |
| — | ≥5 unit tests | `test/unit` (45 tests) | `flutter test test/unit` → all pass | **DONE** |
| — | ≥3 UI tests | `test/widget` (3 tests) | `flutter test test/widget` → all pass | **DONE** |
| — | `flutter analyze` zero issues | whole project | `flutter analyze` → “No issues found” | **DONE** |
| — | README | this file | — | **DONE** |
| — | Clean structure | `lib/core|data|domain|features|shared` | — | **DONE** |
| — | No secrets committed | no keys used; quote API needs none | `.gitignore` from Flutter template | **DONE** |
| — | ≥15 commits over ≥2 weeks | see git history | commits are real and dated; all were made in one session | **PARTIAL** |

### Why some items are PARTIAL

- **Emulator/device execution:** the `Medium_Phone` AVD eventually reached
  `sys.boot_completed`, and `app-debug.apk` installed and started on it, but
  `adb shell`/`screencap` stalled in this headless emulator, so no flow could be
  driven or captured. `flutter build apk --debug` succeeds, which proves the
  Android build and manifest configuration are valid.
- **Git history:** commits were created during this build session only. Backdating
  commits to satisfy the two-week requirement would be fabrication, so it is
  reported as partial instead. The student should continue committing the
  remaining work (screenshots, demo data, polish) across the project timeline.
- **Screenshots:** see section 9.

---

## 12. Known limitations

1. **No authentication server.** “Login” only matches a username stored on the
   device. It is labelled as a local profile everywhere, including in this README.
   Real authentication would require a backend and is out of scope.
2. **Insights are statistical rules, not AI.** No model or external AI API is used.
3. **Reminder timing.** Workmanager periodic work is subject to OS batching; the
   app demonstrates the work with “Run check now”.
4. **No PDF export / focus music / weekly review** — these were optional bonus
   features and were intentionally not implemented in favour of the mandatory
   requirements.
