# Screenshots

All images in this folder are **real captures from the app running on the
`Medium_Phone` emulator (Android 15 / SDK 35, 1080×2400 @ 420 dpi)** during
Stage 7 final QA (13 Dec 2026). Files are named `dark-<screen>.png` /
`light-<screen>.png`. Nothing here was generated or edited — screenshots are
only downscaled to keep the repository size reasonable.

## Dark theme

| File | Screen |
|---|---|
| `dark-dashboard.png` | Today dashboard with data |
| `dark-planner.png` | Planner |
| `dark-focus.png` | Focus (Pomodoro) timer |
| `dark-growth.png` | Growth timeline |
| `dark-profile.png` | Profile (top) |
| `dark-profile-settings.png` | Profile / settings (lower sections) |
| `dark-tasks.png` | Task list |
| `dark-task-detail.png` | Task detail |
| `dark-analytics.png` | Monthly analytics + charts |
| `dark-achievements.png` | Achievements |
| `dark-journal.png` | Journal |
| `dark-weekly-review.png` | Weekly review |
| `dark-landscape-rail.png` | Landscape layout with navigation rail |

## Light theme

| File | Screen |
|---|---|
| `light-dashboard.png` | Today dashboard with data |
| `light-profile.png` | Profile |
| `light-productivity.png`, `light-productivity-saved.png` | Productivity tracker (before / after saving 3 h useful, 1 h unproductive → 75%) |
| `light-journal.png`, `light-journal-editor.png`, `light-journal-filled.png` | Journal list, editor, filled entry |
| `light-mood.png`, `light-mood-saved.png` | Mood tracker (before / after saving Happy) |
| `light-habits.png`, `light-habits-filled.png` | Habits list, habit with a completed day |
| `light-goals.png`, `light-goals-filled.png` | Daily goals, daily goals with logged progress |
| `light-goal-detail.png`, `light-goal-detail-filled.png` | Long-term goal detail, with milestones |
| `light-daily-goals.png`, `light-daily-goals-filled.png` | Daily goals screen states |
| `light-growth.png` | Growth timeline |
| `light-analytics.png` | Monthly analytics |
| `light-achievements.png` | Achievements (0 of 31 unlocked) |
| `light-search.png`, `light-search-results.png` | Search (before / with results) |
| `light-data-management.png` | Data management (inventory, storage, backup/restore) |
| `light-backup-created.png` | Backup created via the system file picker |
| `light-restore-complete.png` | Merge restore completed |
| `light-notification.png` | Notification settings |
| `light-notification-permission.png` | Notification permission flow |
| `light-background-check.png` | Background check ("Run check now") |

## Not captured (honest gap)

- **Recently Deleted screen** — the delete flow was verified on device ("Task
  moved to Recently Deleted" + Undo snackbar, and "1 item kept for 30 days" on
  the Profile screen), but automated taps could not open the screen reliably
  during QA, so no screenshot is included rather than a mislabeled one. The
  screen is covered by unit/widget tests (`test/unit/trash_test.dart`).

## How to recapture

```bash
flutter run        # on an emulator or device, with some real data entered
adb exec-out screencap -p > docs/screenshots/dark-dashboard.png
```
