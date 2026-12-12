# GrowTrack

**A personal growth and productivity tracker for Android, built with Flutter.**

GrowTrack helps you measure how you actually spend your time, keep daily tasks and
goals under control, reflect on each day, and watch your growth build up into
streaks, levels and monthly analytics — all stored locally on the device.

| Dark theme | Light theme |
|---|---|
| ![Dashboard dark](docs/screenshots/dark-dashboard.png) | ![Dashboard light](docs/screenshots/light-dashboard.png) |

More real screenshots (captured on an emulator during final QA) are in
[`docs/screenshots/`](docs/screenshots/README.md): tasks, task detail, planner,
focus timer, growth, analytics, achievements, journal, weekly review, profile,
productivity, mood, habits, daily goals, long-term goals, search, data
management, backup and landscape layout.

---

## 1. Overview

GrowTrack is a real, runnable Android application (not a web app), written in
Dart 3 / Flutter with Material 3. The code follows a feature-based clean
architecture:

```
UI (screens)  →  Riverpod Notifier / Provider  →  Repository  →  Drift (SQLite) / Dio + Retrofit (REST)
```

No screen contains SQL, HTTP calls or business calculations. Everything flows
through injected repositories and testable domain classes.

### Main features

- **Onboarding** — three animated introduction pages; the choice persists in SharedPreferences.
- **Local profile** — sign up / log in / log out with a username stored on the device. There is no backend and **no password is collected or stored**; the UI says "Local profile, no password stored" explicitly.
- **Dashboard** — today's productivity percentage with an animated ring, useful hours, tasks done, current streak, mood, daily-goal progress, level badge, a daily quote from a real REST API (with offline cache), and quick actions.
- **Tasks** — create, edit, delete (to Recently Deleted, with Undo), complete and re-open; priority, category, optional deadline and notes; filters for all / today / upcoming / overdue / completed.
- **Productivity tracker** — useful vs unproductive hours per day; `percentage = useful / (useful + unproductive) * 100`, guarded against division by zero and validated (0–24 h). Daily, weekly and monthly averages, level, history.
- **Daily journal** — "Memorable Moment of the Day": best moment, what I learned, thoughts and reflection; one entry per date, plus a weekly reflection.
- **Mood tracker** — Happy / Normal / Sad / Tired / Angry with an optional note, history and distribution.
- **Daily goals** — target hours for study, workout, reading and personal goals, with +15 m / +30 m / +1 h quick logging.
- **Habits** — recurring habits with targets, daily check-ins, a "log value" dialog, week chips and streaks; scheduled days that have fully passed can show as missed, today and future days stay open.
- **Long-term goals** — goals with milestones and progress tracking.
- **Pomodoro focus timer** — focus/break cycles, session counter, completion notification; keeps running while navigating.
- **Calendar** — month grid with per-day productivity intensity; tapping a day shows productivity, tasks, mood and journal.
- **Monthly analytics** — average productivity, growth vs previous month, best/weakest day, total useful hours, four fl_chart visualisations from real rows, and rule-based insights.
- **Streaks and achievements** — consecutive-day productiveness and badge achievements (31 defined) with animated cards and a celebration dialog.
- **Growth timeline** — a merged timeline of moments across trackers.
- **Search** — search across tasks, goals, milestones and journal content from one field.
- **Planner** — schedule blocks combined with tasks and focus sessions for the day.
- **Weekly review** — a weekly summary screen.
- **Backup & restore** — export all data to a JSON file (system file picker), and restore with Merge (keeps existing data; a safety backup of the pre-restore state is made first) or Replace.
- **Recently Deleted** — deleted tasks are kept for 30 days and can be restored or permanently deleted.
- **Data management** — inventory of stored data, storage size, backup/restore, reset statistics, reset everything.
- **Notifications & background work** — per-category reminder switches and times (tasks, journal, mood, habits, focus, planner), Android 13+ `POST_NOTIFICATIONS` permission flow showing the real system state, and a Workmanager periodic check (15 min platform minimum) that unlocks achievements in the database even when the app is closed. Settings offers "Run check now" and "Test notification" to demonstrate both paths.
- **Themes** — System / Light / Dark, persisted in SharedPreferences (default dark).
- **Offline first** — all user data lives in a local SQLite database; the only network call is the daily quote, which falls back to a cached quote when offline.

---

## 2. Technology stack

| Concern | Technology |
|---|---|
| Language / framework | Dart 3, Flutter 3.47, Material 3 |
| State management | Riverpod 3 (`Notifier`, `NotifierProvider`, `StreamProvider`, `FutureProvider`) |
| Navigation | go_router 18 (`StatefulShellRoute` + path-argument routes), 5-tab shell: Today `/dashboard`, Planner `/planner`, Focus `/pomodoro`, Growth `/growth`, Profile `/settings` |
| Database | Drift 2 + SQLite, reactive `watch()` streams, schema v8 with step migrations v2–v8 |
| Key-value storage | SharedPreferences |
| Networking | Dio 5 + Retrofit-style interface (retrofit_generator), typed JSON models |
| Charts | fl_chart 1.x |
| Animations | Flutter animation framework (`TweenAnimationBuilder`, implicit animations) |
| Notifications | flutter_local_notifications 22.3.1 |
| Background tasks | Workmanager 0.10 |
| Files | file_picker (backup export/import via the system picker) |
| Testing | flutter_test + mocktail |
| Lints | flutter_lints 6 |

> `flutter_local_notifications` is pinned to `^22.3.1` because v23 requires
> `compileSdk 37`, which the installed Android Gradle Plugin does not support.
> 22.3.1 has the same API used here.

---

## 3. Architecture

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
│   ├── backup/         backup export/import (JSON, merge/replace)
│   ├── providers/      Riverpod dependency injection
│   ├── repositories/   one repository per feature, typed models
│   └── services/       notifications, Workmanager background isolate
├── domain/             pure testable logic (no Flutter widgets, no SQL)
│   ├── insights_engine.dart
│   ├── level_system.dart
│   ├── productivity_calculator.dart
│   └── streak_calculator.dart
├── features/            achievements, analytics, authentication, calendar,
│   │                    dashboard, goals, growth, habits, journal, mood,
│   │                    onboarding, planner, pomodoro, productivity, search,
│   │                    settings, shell, tasks — each with
│   ├── application/    Notifiers + providers (screen state)
│   └── presentation/   screens and widgets
├── shared/widgets/     GlassCard, ProgressRing, AsyncStateView, StatTile,
│                       AppTextInputDialog, …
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
8. Shared widgets remove duplication; `AsyncStateView` standardises loading / error / empty / data states.
9. Dialog widgets own their `TextEditingController`s (`AppTextInputDialog`) so a controller is never disposed while the dialog is still animating out.

State preservation: screen state lives in Notifiers and the `StatefulShellRoute`
`IndexedStack` keeps each tab alive; text controllers live in `State` objects, so
rotation does not reset filters, forms or tab position.

---

## 4. Database structure

Drift/SQLite, **schema version 8, 16 tables**, foreign keys enabled.
Migrations are implemented step-by-step (v2 → v8) in
`lib/data/database/app_database.dart`; the v8 migration fixture in `test/` is the
regression anchor and must not be regenerated casually.

| Table | Key columns | Constraints / relations |
|---|---|---|
| `tasks` | id, title, notes, category, priority, due_date, is_completed, completed_at, deleted_at, created_at, updated_at | soft-delete (`deleted_at`) powers Recently Deleted |
| `schedule_blocks` | id, title, start, end, date, … | planner blocks |
| `focus_sessions` | id, date, minutes, … | Pomodoro sessions |
| `productivity_records` | id, date, useful_hours, unproductive_hours, note | `UNIQUE(date)` — one row per day |
| `mood_records` | id, date, mood, note | `UNIQUE(date)` |
| `journal_entries` | id, date, best_moment, learned, thoughts, reflection | `UNIQUE(date)` |
| `daily_goals` | id, date, type, target_hours | `UNIQUE(date, type)` |
| `goal_progress` | id, goal_id → daily_goals.id, date, achieved_hours | **foreign key, ON DELETE CASCADE** |
| `achievements` | id, code, title, description, threshold_days, unlocked_at | `UNIQUE(code)`, 31 seeded definitions |
| `habits` | id, title, schedule, target, unit, start_date, … | recurring habits |
| `habit_entries` | id, habit_id → habits.id, date, value | **foreign key, ON DELETE CASCADE** |
| `habit_skips` | id, habit_id → habits.id, date | **foreign key, ON DELETE CASCADE** |
| `long_term_goals` | id, title, deadline, … | long-term goals |
| `milestones` | id, goal_id → long_term_goals.id, title, is_done | **foreign key, ON DELETE CASCADE** |
| `user_settings` | id = 1, username, onboarding_done, theme_mode, reminder flags/times | singleton row |
| `weekly_reflections` | id, week_start, reflection | `UNIQUE(week_start)` |

- Reactive reads: every DAO exposes `watch()` streams (e.g. `TaskDao.watchTasks`,
  `HabitDao.watchAll`, `GoalDao.watchDay`, `TrashDao.watchDeleted`), so the UI
  updates instantly after any write.
- The task list reads only from SQLite, so it works fully offline.
- Backup/restore is a versioned JSON export of all tables
  (`lib/data/backup/backup_manager.dart`, `backup_importer.dart`); a safety
  backup is written before any restore.

---

## 5. REST API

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

The endpoint was verified live during final QA (HTTP 200, expected JSON shape),
and a real quote loaded on the emulator dashboard.

---

## 6. Insights (not AI)

`lib/domain/insights_engine.dart` generates recommendations with local statistics:
strongest weekday and weekday vs weekend comparison, this week vs last week
trend, consistency (days tracked in the last 7), mood ↔ productivity correlation,
weak daily goals, and task throughput compared with the previous week. The UI
labels them as rule-based and states that **no external AI service is used**.

---

## 7. Notifications and background work

- Channels and permission handling live in `lib/data/services/notification_service.dart`;
  `POST_NOTIFICATIONS` is declared in `android/app/src/main/AndroidManifest.xml`.
- Per-category switches and times (tasks, journal, mood, habits, focus, planner)
  are stored in `user_settings`; one finished activity never silences another.
- `lib/data/services/background_service.dart` registers a periodic Workmanager
  task (15 min, the platform minimum). The top-level `backgroundCallbackDispatcher`
  runs in a separate isolate, opens the same Drift database, unlocks achievements
  (a real write) and posts a reminder based on the enabled switches and whether
  today's journal/mood is missing.
- Settings shows the real system permission state and offers "Run check now" and
  "Test" to demonstrate both paths without waiting for the scheduler.

---

## 8. Installation

### Requirements

- Flutter 3.47+ (Dart 3.13+)
- Android SDK 36, an emulator or device with Android 8+ (minSdk 24)
- Java 17

### Steps

```bash
flutter pub get
dart run build_runner build        # Drift DAOs + Retrofit + JSON codegen
flutter analyze                    # must report no issues
flutter run                        # debug build on the connected device
flutter build apk --release        # final APK -> build/app/outputs/flutter-apk/app-release.apk
```

If Gradle reports unaccepted licences, run `flutter doctor --android-licenses`
once and accept them.

### Final APK

The final release APK from Stage 7 QA is at:

```
build/app/outputs/flutter-apk/app-release.apk   (72.2 MB)
```

> **Signing note:** this APK is signed with the Android **debug** key because no
> upload keystore was provided (`android/key.properties` does not exist). It
> installs and runs normally, but a real Play Store submission would need a
> proper release keystore — see "Known limitations".

---

## 9. Testing — actual results (Stage 7, 13 Dec 2026)

```bash
flutter analyze        # → No issues found!
flutter test           # → +252: All tests passed!
flutter test test/unit   # → +243: All tests passed!
flutter test test/widget # → +9: All tests passed!
flutter build apk --release   # → ✓ Built app-release.apk (72.2 MB)
```

- **243 unit tests** (`test/unit`): domain calculators (productivity formula and
  division-by-zero, every level boundary walked 0→100, streak rules, insights),
  all repositories against an in-memory Drift database (tasks, productivity,
  journal, habits, goals, trash/Recently Deleted, backup export/import and
  merge/restore, search, settings), schema migration tests from the v8 fixture,
  validation and reactive-stream behaviour.
- **9 widget/UI tests** (`test/widget`): five-tab navigation, task create →
  list → complete → detail → edit flow, auth/onboarding flow, wide-screen rail
  layout (Stage 6 design tests). They use an in-memory database and a fake
  `QuoteApi`, so they are fully offline and deterministic.

### Manual verification on emulator (Stage 7)

The release APK was installed and driven on the `Medium_Phone` emulator
(Android 15 / SDK 35, 1080×2400 @ 420 dpi). Verified by eye from real captures:
onboarding → sign-up → dashboard (live REST quote), profile persisted across
force-stop/relaunch, quick-capture task created and completed, productivity
3 h useful / 1 h unproductive = 75% reflected on the dashboard, journal entry
saved, mood (Happy) saved, habit created and checked, long-term goal and
milestones created, daily goals logged, growth timeline, analytics charts,
achievements, search results, backup created via the system file picker and
listed, merge restore completed with a pre-restore safety backup, task delete →
"Task moved to Recently Deleted" + Undo snackbar, notification permission granted
through the in-app flow, dark and light themes, and landscape rail layout.

Bugs found and fixed during this QA pass:

1. **Crash:** adding a milestone crashed with *"A TextEditingController was used
   after being disposed"* — callers disposed the controller as soon as
   `showDialog` returned, while the dialog was still animating out. Fixed by
   moving controller ownership into the dialog itself (`AppTextInputDialog`);
   all seven call sites migrated. Re-verified on device (milestone added, no crash).
2. **Habit week chips** reddened today and days before the habit started. Only
   fully-passed scheduled days can now show as missed.
3. **Plurals:** "1 entries", "1 reflections", "1 Tasks" etc. now read correctly
   ("1 entry", "1 task") in mood, growth summary and data management.

---

## 10. University requirements compliance checklist

| # | Requirement | Implementation (file paths) | Status |
|---|---|---|---|
| 1 | ≥4 screens incl. list, detail, form | 31 screens, e.g. `lib/features/tasks/presentation/task_list_screen.dart`, `task_detail_screen.dart`, `task_form_screen.dart` | **DONE** |
| 2 | Real lazy list or grid | `ListView.builder` (tasks, journal, habits), `GridView.builder` (calendar `lib/features/calendar/presentation/calendar_screen.dart`) | **DONE** |
| 3 | Material 3 + custom colours + light/dark | `lib/core/theme/app_theme.dart`; toggle in `lib/features/settings/presentation/settings_screen.dart`; verified visually in both themes | **DONE** |
| 4 | Lifecycle + rotation state preservation | Notifiers hold state; `StatefulShellRoute.indexedStack` (`lib/features/shell/presentation/app_shell.dart`); landscape verified on emulator | **DONE** |
| 5 | Riverpod Notifier / NotifierProvider, clean architecture | `lib/features/*/application/*_providers.dart`, `lib/data/providers/di_providers.dart`; presentation → provider → repository → DAO | **DONE** |
| 6 | go_router + bottom navigation + argument routes | `lib/core/router/app_router.dart`, `routes.dart`; `/tasks/:id`, `/journal/:date`, `/long-term-goals/:id`, `/habits/:id` | **DONE** |
| 7 | Loading / error / empty / data states | `lib/shared/widgets/state_views.dart` (`AsyncStateView`), used by every data screen | **DONE** |
| 8 | REST API: Dio + Retrofit-style client + typed JSON | `lib/data/api/quote_api.dart`, `lib/data/api/models/quote_response.dart`, `lib/data/repositories/quote_repository.dart` (offline cache fallback) | **DONE** |
| 9 | Repository pattern + DI | `lib/data/repositories/*`, `lib/data/providers/di_providers.dart` | **DONE** |
| 10 | Drift/SQLite, ≥2 tables, relations, migrations, reactive queries | `lib/data/database/app_database.dart` (schema v8, 16 tables, FKs with CASCADE, step migrations v2–v8), DAOs in `lib/data/database/daos/` | **DONE** |
| 11 | SharedPreferences survives restart | `lib/data/repositories/settings_repository.dart` (theme, onboarding, session); verified across force-stop/relaunch on emulator | **DONE** |
| 12 | Main list works offline | tasks read only from SQLite; the only network call (quote) has a cache fallback | **DONE** |
| 13 | Workmanager background task + Android 13 permission | `lib/data/services/background_service.dart`, `notification_service.dart`; manual "Run check now" executed successfully on emulator, permission granted via in-app flow | **DONE** (scheduled timing is OS-batched — see limitations) |
| 14 | Productivity calculations are real | `lib/domain/productivity_calculator.dart`, `level_system.dart`, `streak_calculator.dart`; device-verified 3h/1h = 75% | **DONE** |
| 15 | Charts from real data | `lib/features/analytics/presentation/analytics_screen.dart` (fl_chart line/bar/pie), calendar intensity grid | **DONE** |
| 16 | Backup / restore | `lib/data/backup/backup_manager.dart`, `backup_importer.dart`, `lib/features/settings/presentation/data_management_screen.dart`; verified on device (export + merge restore + safety backup) | **DONE** |
| 17 | Search | `lib/features/search/presentation/search_screen.dart`, `lib/data/repositories/search_repository.dart` | **DONE** |
| 18 | Recently Deleted (soft delete, restore, purge) | `lib/data/repositories/trash_repository.dart`, `lib/features/settings/presentation/recently_deleted_screen.dart`; delete → snackbar with Undo verified on device; screen covered by unit tests | **DONE** |
| 19 | ≥5 unit tests | 243 unit tests in `test/unit` | **DONE** |
| 20 | ≥3 UI/widget tests | 9 widget tests in `test/widget` | **DONE** |
| 21 | `flutter analyze` zero issues | `flutter analyze` → "No issues found!" | **DONE** |
| 22 | No secrets committed | no API keys anywhere (quote API needs none); no keystore/`.env`/`google-services.json` tracked; `git grep` scan clean | **DONE** |
| 23 | ≥15 commits over ≥2 weeks | 17 meaningful commits before the final Stage 7 commit, dated 26 Nov – 12 Dec 2026 | **DONE** |
| 24 | Accessibility (TalkBack), all screen sizes | semantic labels in widgets; verified visually at 1080×2400 portrait + landscape rail | **PARTIAL** — TalkBack traversal and other display sizes were not tested (Flutter canvas exposes no text to `uiautomator`; emulator only, no physical device) |
| 25 | Airplane-mode / offline full run, exact scheduling, reboot reschedule | offline paths are structural (SQLite + quote cache) and unit-tested; scheduled periodic work executed manually | **PARTIAL** — airplane mode was not toggled on a device during QA; Workmanager timing is inexact by platform design |
| 26 | PDF export, focus music | not implemented | **MISSING** (optional bonus features, intentionally out of scope) |
| 27 | Server account / cloud sync | local profile only, by design; data never leaves the device | **MISSING** (by design — no server exists; stated honestly in the UI) |
| 28 | Play Store release with upload key | final APK is debug-signed (no keystore provided) | **MISSING** — provide `android/key.properties` + upload keystore to sign properly |

### Screenshots

Real emulator captures live in [`docs/screenshots/`](docs/screenshots/README.md)
(dark + light). The **Recently Deleted screen itself was not captured** — automated
taps could not open it reliably during QA (the delete flow, its Undo snackbar and
the "1 item kept for 30 days" count on the Profile screen were seen, and the
screen is covered by unit tests). No screenshot was fabricated to fill the gap.

---

## 11. Known limitations

1. **No authentication server.** "Login" only matches a username stored on the
   device. It is labelled as a local profile everywhere, including in this README.
   Real authentication would require a backend and is out of scope.
2. **Insights are statistical rules, not AI.** No model or external AI API is used.
3. **Release signing.** `app-release.apk` is signed with the debug key (no
   `android/key.properties` in the repo). Add an upload keystore before any store submission.
4. **Reminder timing.** Workmanager periodic work is subject to OS batching (the
   15-minute minimum is a floor, not a guarantee); exact-alarm scheduling and
   reboot rescheduling were not verified on a physical device.
5. **Emulator-only QA.** Final manual verification ran on the `Medium_Phone`
   emulator (Android 15). No physical device was available; TalkBack, other
   screen sizes, and airplane-mode toggling remain unverified (see checklist).
6. **A `workmanager_android` Kotlin-version warning** appears during builds; the
   build succeeds and the worker runs. It is an upstream plugin warning, not an app error.

---

## 12. Future improvements

- Proper release signing and Play Store submission.
- Optional PDF export of monthly reports and ambient focus sounds (currently missing).
- Optional encrypted cloud backup/sync behind real authentication.
- TalkBack pass and testing on a physical device and a small-screen profile.
- Exact-alarm reminders for task deadlines (with the Android 12+ exact-alarm permission flow).
- Home-screen widgets for today's percentage and streak.
