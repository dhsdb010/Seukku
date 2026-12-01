# Seukku (스꾸) — Lock Screen 다꾸 app · Project Plan & Draft

## Context
You want to decorate your iPhone Lock Screen the way people decorate a diary (다꾸). The screen should show a live countdown, calendar items and reminders. You should be able to edit it any time, get design ideas (templates, photos, words), and collect stickers made from a random "Daily Snap" photo. That last part is a low-pressure, private take on BeReal: the reward is a sticker, not likes.

The project folder (`~/Documents/code/seukku`) is empty right now. You'll share the repo once this plan is approved. UI work starts in Figma and gets checked in the iOS Simulator.

**Your schedule:** T-0 = **Sun Jan 31, 2027 (TestFlight beta)**. Today is T-78. You have about 10 h/week, and the year-end holidays will be light, so the budget is **~100 h**. That's tight, so the MVP scope below is strict.

---

## Reality check: what iOS allows (and how we design around it)

| Your idea | iOS reality | Design decision |
|---|---|---|
| Free-form dragging on the real Lock Screen | Apps can't draw on the Lock Screen. Widgets sit in fixed slots: 1 inline slot above the clock, up to 4 small slots below it | Build an in-app **Lock Screen Studio** canvas that shows the clock, widget and Live Activity zones as overlay guides |
| Full-screen Live Activity | Not possible. A Live Activity is a banner of about **160 pt max** at the bottom. It stays live for **8 h**, then sits on the Lock Screen for up to 4 more hours. Starting one needs the app in the foreground, an App Intent (a widget button), or push-to-start (that one needs a server) | Use it as an **on-demand color countdown banner** ("Exam in 2d 4h" plus the sticker of the day). It is not the main surface |
| Color stickers in widgets | Lock Screen widgets render **tinted/monochrome** (vibrant mode) | Put full-color decoration **in the wallpaper image**. Widgets carry the live text (countdown, next event, to-dos) |
| "Sync to OS Lock Screen" | No API lets an app set the wallpaper | The app exposes an App Intent, **"Get Today's Seukku Wallpaper"**. A one-time Shortcut feeds it into **Set Wallpaper Photo**. You can tap it, or run it as a daily Personal Automation with "Run Immediately". ⚠ Check on a real device first (T-74) |
| Google ML Kit subject segmentation | ML Kit subject segmentation is Android-only | Use **Apple Vision `VNGenerateForegroundInstanceMaskRequest`** (iOS 17+). It runs on-device, offline and free. Add a white die-cut outline with Core Image (dilate the alpha channel). ⚠ It is unreliable in the Simulator, so test on a device and use bundled sample cutouts in the Simulator |
| Alarm for the daily photo | Local notifications are fine. There is a cap of 64 pending | Schedule a **random time inside your chosen window**, 14 days ahead, refilled whenever the app opens. Use the Time-Sensitive level. AlarmKit (iOS 26+) is an optional "loud mode" later |

**The Lock Screen has 3 layers:**
1. **Wallpaper** (static, full color, fully free-form): background, template, photos, quotes, stickers.
2. **Widgets** (live, tinted): countdown ring, next event, to-do list with a tap-to-check button (interactive widget, iOS 17).
3. **Live Activity** (live, full color, temporary): countdown banner and sticker of the day.

---

## User flow (from your sketch, adjusted)
```
[Home: Active Lock Screen Preview]
 ├─▶ [Lock Screen Studio]
 │     ├─ Widgets: Countdown · Calendar · To-do  (edit → reloads widgets)
 │     ├─ Templates / Backgrounds / Recommendations
 │     ├─ Photos · Quotes/Words · Stickers (drag / pinch / rotate / layer order)
 │     └─ [Apply] → render PNG → run Shortcut → wallpaper set; widgets + Live Activity refresh
 └─▶ [Daily Snap notification (random time + prompt e.g. "something blue")]
       → [Quick Camera] → [Vision cutout + die-cut outline] → [Sticker Book] → Drop onto canvas
```

## Design recommendations (content for the Figma phase)
- **Look:** paper and journal texture, soft pastels. The Studio UI stays mostly neutral so the user's decoration stands out. Rounded sticker chips, washi-tape dividers.
- **Template packs (MVP: 6):** Exam Countdown (grid paper), Cozy Planner, Film Strip (photo frames), Seasonal (Thanksgiving / Winter), Minimal Mono, Cute Doodle.
- **Recommendations (rule-based, offline):** the countdown's category (exam / work / event / holiday) suggests a template, color palette and 5 quotes/words. Example: exam → "One page at a time", "You've got this". Later: on-device Apple Foundation Models (iOS 26+) for personal phrases.
- **Placement help:** stickers snap away from the clock and widget zones. Show a warning if an item covers the clock. A "depth effect" hint appears for photo backgrounds.
- **Placeholders you can fill:** empty photo frames, "add a word" text slots and sticker spots built into each template.

---

## Architecture (iOS 17+, Swift 6, SwiftUI)
```
Seukku.xcodeproj
├─ Seukku (app)                — Home, Studio, Snap, Sticker Book, Settings, Onboarding
├─ SeukkuWidgets (extension)   — Lock Screen widgets + Live Activity UI
└─ Packages/SeukkuKit          — shared: models, store, renderer, intents, scheduling
```
- **Storage:** SwiftData in an **App Group** container. Rendered PNGs and sticker images live in the App Group so the widgets and Shortcuts can read them. No server, no account.
- **Models:** `Board` (background, `[Layer]`, chosen widgets), `Layer` (kind: sticker/photo/text/tape · transform · z), `Sticker` (png path, date, prompt, tags), `Countdown` (title, target date, category, style), `TodoItem`, `SnapSettings` (window, days, prompt pack).
- **Key components**
  - `StudioCanvasView`: drag/pinch/rotate gestures, layer panel, safe-zone overlay, snapping guides.
  - `LockScreenRenderer`: `ImageRenderer` at the device's native resolution, outputs a PNG.
  - `StickerCutoutService`: Vision mask, then cropped PNG, then a die-cut outline.
  - `SnapScheduler`: random times within the window, 14-day rolling batch, notification actions.
  - `CalendarSnapshotService`: EventKit reads (events + reminders), writes a snapshot to the App Group, then `WidgetCenter.reloadAllTimelines()`.
  - App Intents: `GetWallpaperImageIntent` (for Shortcuts), `ToggleTodoIntent` (widget button), `StartCountdownActivityIntent` (Live Activity from a widget, no server).
  - Countdown text uses `Text(timerInterval:)`, so it ticks on its own with no updates.

## MVP scope (by T-0) vs later
- **MVP:** Studio (stickers, photos, text, 6 templates, recommendations) · Countdown widget + Live Activity · Calendar/To-do widget (interactive check) · Daily Snap → cutout → Sticker Book · wallpaper render + Shortcut sync + onboarding guide.
- **Later:** PencilKit doodles, more tape/sticker packs, iCloud sync, Foundation Models suggestions, AlarmKit loud mode, Home Screen widgets, sticker sharing to iMessage.

---

## T-minus schedule (T-0 = Jan 31, 2027)
| T- | Date | Milestone (<5 words) | Work |
|---|---|---|---|
| T-78 | Nov 14 | Plan approved | this doc |
| T-74 | Nov 18 | Platform spikes verified | device test: Shortcut wallpaper, Vision cutout, widget button |
| T-67 | Nov 25 | Figma flows ready | tokens, components, 8 key screens, prototype links; enroll in Apple Developer Program |
| T-60 | Dec 2 | Repo skeleton running | targets, App Group, SwiftData, CI build |
| T-53 | Dec 9 | Studio canvas works | gestures, layers, safe zones, templates |
| T-46 | Dec 16 | Widgets + countdown live | widgets, Live Activity, EventKit snapshot |
| T-39 | Dec 23 | Sticker pipeline works | camera → on-device Vision cutout (person/document modes, shape-sticker fallback, refine brush) → die-cut finish → Sticker Book · see `design/IMAGE_TO_STICKER.md` |
| T-38…T-30 | Dec 24–Jan 1 | Holiday buffer | light: polish, catch-up only |
| T-28 | Jan 3 | Daily Snap loop | random notification → camera → canvas |
| T-21 | Jan 10 | Wallpaper sync ships | renderer, intent, Shortcut onboarding |
| T-14 | Jan 17 | Feature freeze | no new features after this |
| T-7 | Jan 24 | Internal TestFlight live | upload, test on your own phone |
| T-3 | Jan 28 | Submit beta review | external TestFlight review (~1 day) |
| T-1 | Jan 30 | Fix review notes | invite list ready |
| T-0 | Jan 31 | Beta testers invited | 🎉 |

**If time slips, cut in this order:** recommendations → Live Activity → interactive to-do check → reduce templates to 3.

---

## Step 1 after approval: Figma → Simulator
1. Confirm the official Figma connector (`whoami`). The Figma *plugin* server needs `/mcp` auth if we use it. Create the **Seukku** Figma file: tokens (colors, type, radius), components (sticker chip, widget previews, toolbar, layer row, template card), and iPhone frames for Home, Studio, Template sheet, Widget/Countdown editor, Snap notification, Camera, Cutout result, Sticker Book, and Shortcut onboarding.
2. Review together in Figma (comments). Then build the SwiftUI views from the frames (figma-swiftui).
3. Run in the **iOS Simulator** and compare screenshots against the Figma frames. Repeat.

## Team workflow (per your CLAUDE.md, once the repo exists)
- `.claude/tasks.json` holds the task state. `mkdir .claude/locks/<name>` is the lock before writing.
- **teammate-ux:** Figma → SwiftUI, Studio canvas. **teammate-back:** SeukkuKit models/store, widgets, intents, Vision, scheduler. They agree on interface contracts (models, App Group paths) directly.
- **teammate-scout** must give a "pass" on schemas before any task is marked completed. The lead (me) reviews the combined diffs and runs the tests before merging.

## Verification
- **Unit tests (SeukkuKit):** countdown math and timezones, `Layer` Codable round-trip, random snap times always inside the window and never more than 64 pending, safe-zone overlap detection, renderer output size per device.
- **Simulator:** Studio flow end to end, widget previews, Live Activity start/update, notification → camera deep link (with sample sticker fixtures).
- **Real device (required):** Vision cutout quality, Shortcut "Set Wallpaper Photo" applies the render, interactive to-do check from the Lock Screen, notification at a random time.
- **Before T-7:** the TestFlight build installs cleanly on a fresh device and onboarding finishes in under 2 minutes.

---

## Design file
Figma: https://www.figma.com/design/O4aRlNJyraSc752v9goyOh (page "Seukku v0.1": Components board, `Lock Screen/Exam Week` component, 9 screens 01–09 at 402×874). Text uses Inter / Nunito / Gaegu as stand-ins; the app uses the iOS system font (SF Pro).
