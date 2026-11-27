# Screenshots

This folder is intentionally empty of images. The screenshots required by the
project brief must be captured from a running build; the emulator available while
building this project never returned a frame from `adb shell screencap`.

## Capture checklist

Run the app on a device or a windowed emulator (`flutter run`), then create some
real data so the screens are not empty:

1. Finish onboarding and create the local profile.
2. Add two or three tasks (different priorities and categories, one with a deadline).
3. Log useful/unproductive hours for today.
4. Pick a mood and set the four daily goals.
5. Write a journal entry.
6. Switch to Light in **Settings → Appearance** and repeat the steps above.

## Required files

| File | Screen | Theme |
|---|---|---|
| `dark-onboarding.png` | Onboarding | dark |
| `dark-dashboard.png` | Dashboard with data | dark |
| `dark-tasks.png` | Task list | dark |
| `dark-analytics.png` | Monthly analytics + charts | dark |
| `light-dashboard.png` | Dashboard with data | light |
| `light-settings.png` | Settings | light |

Capture with:

```bash
adb exec-out screencap -p > docs/screenshots/dark-dashboard.png
```

Then reference them from the root `README.md`, for example:

```markdown
| Dark | Light |
|---|---|
| ![Dashboard dark](docs/screenshots/dark-dashboard.png) | ![Dashboard light](docs/screenshots/light-dashboard.png) |
```

Do not commit emulator chrome, status-bar notifications or personal data.
