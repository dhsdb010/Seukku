# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Seukku (스꾸) is an iOS Lock Screen 다꾸 app: you decorate the Lock Screen with stickers, a countdown, a focus timer and words, snap real objects into stickers, and share with close friends. Plans and status: `PLAN.md`, `design/PROGRESS.md`. The workflow is **Figma first, then SwiftUI**: Figma file `O4aRlNJyraSc752v9goyOh`. The current screens are on page "v0.5 MTA" and the focus screens on "v0.6 Focus timer".

## Commands

```bash
xcodegen generate                      # after adding/removing files or editing project.yml (.xcodeproj is generated and git-ignored)

# Build the app for the Simulator
xcodebuild -project Seukku.xcodeproj -scheme Seukku -destination 'platform=iOS Simulator,name=iPhone 17' build

# Tests live only in the SeukkuKit package (Swift Testing: @Suite / @Test / #expect)
cd Packages/SeukkuKit && xcodebuild test -scheme SeukkuKit -destination 'platform=iOS Simulator,name=iPhone 17'
#   one suite:  -only-testing:SeukkuKitTests/FocusRewardTests
#   one test:   -only-testing:SeukkuKitTests/FocusRewardTests/developsInStages

# Open a screen directly (also skips permission prompts)
xcrun simctl launch booted app.seukku.Seukku -screen <name>
#   home studio templates countdown camera cutout stickerBook sync focus focusSheet friends show closeFriends shop goal goalCalendar packBoard
```

There is no linter. Deep links: `seukku://snap`, `seukku://studio`, `seukku://focus` and `seukku://invite?c=…&n=…&s=…`.

## Architecture

- **Targets** (from `project.yml`):
  - `Seukku`: the app, built from `Seukku/` plus `Shared/`.
  - `SeukkuWidgets`: the widget extension, built from `SeukkuWidgets/` plus `Shared/`.
  - `Packages/SeukkuKit`: a local package with the models, rules and design tokens. Anything that can be tested belongs here.
  - `Shared/` is compiled into both app targets. It holds the App Intents and `FocusController` (focus session file, Live Activity, done notification) and the widget/Live Activity views.
- **App Group `group.app.seukku`** is the only channel between the app, the widgets and Shortcuts. `SharedStore` reads and writes JSON there: the board, `widget-snapshot.json`, the focus session, shows, and `wallpaper.png`. The widgets only read that store.
- **Reaching the Lock Screen:** iOS has no wallpaper API. Studio's `LockScreenView` is rendered to `wallpaper.png` (`WallpaperRenderer`), and the user's Shortcut ("Get Today's Seukku Wallpaper" → "Set Wallpaper Photo") applies it. "Synced" means the Shortcut actually fetched it (`wallpaperFetchedAt`), not just that it was saved. Anything on the Lock Screen is therefore a flat image, a widget or the Live Activity.
- **State:** a single `@Observable @MainActor AppModel` is injected through the environment. Some features also keep `UserDefaults` / App Group keys (shop, friends, focus face and reward, segment look).
- **Navigation** (`App/SeukkuApp.swift`):
  - `NavigationStack` with a `[Route]` path (a `String` enum, which is also the `-screen` launch argument).
  - `fullScreenCover` with a `Cover` enum: studio, snap, focus.
  - Sheets for sync, invites and the focus half-sheet.
  - Adding a screen means a `Route` case, its `navigationDestination` and an `applyLaunchRoute` case.
- **Design system, two layers:**
  - `DesignSystem/MTA.swift`: MTA v0.5 (4 columns, 30 margins, 15 gutters; New Blue 0050EA, Off White F5F5F5, black cards with radius 20). New and redesigned screens use this.
  - `DesignSystem/Components.swift` and `Theme`: the older v0.2 Swiss pieces (6 columns, 24/12), still used by screens not redesigned yet.
- **Focus timer** (`Features/Focus/`, `design/FOCUS_TIMER.md`):
  - The ruler (D) sets the time.
  - While a block runs, the faces (Ruler, Disc, Clock, Segment) are swipeable pages; a tap shows the ruler and "End focus early", which hide again after 10 s.
  - The app is **portrait-only**. Landscape is drawn with `Sideways` (a rotated container that follows `UIDevice` orientation). Never rotate the interface: that left Home laid out in landscape underneath.
  - Rewards: `FocusReward` (develop-as-you-focus, its rules and its stages).
- **Stickers:**
  - Vision cutout → `StickerStyler` → the Sticker Book.
  - Starter shapes are vector paths (`StickerShape`, the same as the Figma components).
  - Give/swap uses MultipeerConnectivity plus NearbyInteraction (`NearbySwap`).
- **Switched off:** iCloud sharing of shows (`SeukkuCloudKitEnabled` = false; it needs a paid team, see `design/ICLOUD_SHARING.md`). Shop payments are a test stub (`ShopPurchases`, StoreKit 2 later).

## Gotchas

- The Sticker Book is not saved between launches yet (it lives only in `AppModel`).
- The Simulator on this Mac is flaky:
  - Taps can be dropped or arrive late.
  - The simulator tool's screenshots can be stale.
  - Prefer `xcrun simctl io booted screenshot`, wrap simctl in `timeout`, and restart the Simulator if it hangs.
  - `pgrep -x` misses an app launched with arguments.
- The Figma MCP can't load SF Pro or Helvetica, so Figma uses the stand-ins in the font table below. Code uses system fonts, Gaegu (bundled), and `Font.focusNumber` / `.numeral`.
- Commit only when asked (the `commit` skill describes how), and push only when asked.

## Fonts — FIXED (do not change)

The fonts below are locked. Don't swap a family, change a style or weight, or resize existing text in Figma or code unless the user asks for that specific change. That includes "improving" a size while doing other work: when moving or centring text, keep its font and size exactly as they are.

| Role | Figma (MCP can't load SF Pro / Helvetica Neue) | Where |
|---|---|---|
| UI chrome, labels, body | Inter (Regular, Medium, Semi Bold, Bold) | All screens |
| Numbers: timers, countdowns, stats | Inter Bold, −1% tracking, MTA scale (88 display / 48 / 30 / 24) | N2–N4, goal stats |
| Sticker display / hero words | Archivo Black (Regular), Archivo Bold | Sticker styles, goal titles |
| Hand-drawn content | Gaegu (Bold) | Sticker handwriting only (word stickers, captions) |
| Lock Screen clock | Nunito (Black) | Lock Screen frames |

- 2026-11-15: at the user's request, notification timers and stats moved from Gaegu to Inter Bold. Don't use Gaegu for numbers in UI.

- Gaegu stays the hand-drawn font. The in-house Seukku Hand font (`design/fonts/`) does not replace it unless the user asks.
- The design rulebook is `design/MTA_DESIGN_GUIDE.md`. `design/SWISS_DESIGN_GUIDE.md` is background only.

## Sticker rule grid

Every sticker uses the "Sticker/Rule grid" component in Figma (page "v0.3 MTA · Goals · Stickers", frame "A2 · Sticker rule grid"):

- The artboard is 280 and the sticker is 220.
- The module is 20pt, 11 × 11.
- The main text is centred on both axes.
- Ring text sits on r86.
- Content stays inside the safe area, r70.

## Holographic stickers: standard is H2–H4

- The only approved holo styles are **H2 glitter edge**, **H3 holo film + black ink** and **H4 foil rim** (the default).
- Holo goes in one zone only. The print stays solid and readable.
- The full rules are in `design/MTA_DESIGN_GUIDE.md` §8.2.
- The all-over holo sample (H) was deleted and must not be brought back.
