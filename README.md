# Seukku (스꾸)

Decorate your iPhone Lock Screen like a diary (다꾸): countdowns, calendar and to-dos, photos and words, and a random **Daily Snap** that turns an object into a collectible sticker.

- Plan and schedule: [PLAN.md](PLAN.md) (TestFlight beta target: Jan 31, 2027)
- Design: [Figma: Seukku UI v0.1](https://www.figma.com/design/O4aRlNJyraSc752v9goyOh) · rules: [design/MTA_DESIGN_GUIDE.md](design/MTA_DESIGN_GUIDE.md) (primary) · [Swiss background](design/SWISS_DESIGN_GUIDE.md)
- Next features (proposal): [design/GOALS_STICKERS_WIDGETS.md](design/GOALS_STICKERS_WIDGETS.md) · sample: [holographic sticker](design/samples/holo-dog-sticker-preview.png)

## Setup

Requires Xcode 16+ (built with Xcode 27) and [XcodeGen](https://github.com/yonaskolb/XcodeGen). The `.xcodeproj` is generated, not committed.

```bash
brew install xcodegen
xcodegen generate
open Seukku.xcodeproj
```

To run on a device, set your team in `project.yml` (`DEVELOPMENT_TEAM`) and register the App Group `group.app.seukku`.

## Layout

| Path | What |
|---|---|
| `Seukku/` | App: Home, Studio, Templates, Countdown, Snap camera and cutout, Sticker Book, Sync onboarding, services |
| `SeukkuWidgets/` | Lock Screen widgets (countdown, next event, interactive to-dos) and the countdown Live Activity |
| `Shared/` | Views and App Intents compiled into both the app and the widget extension |
| `Packages/SeukkuKit/` | Models, design tokens, sticker shapes, safe zones, Daily Snap scheduler, Vision cutout, App Group store, plus tests |

## How it reaches the Lock Screen

1. **Wallpaper:** Studio renders the free-form design to `wallpaper.png` in the App Group. The Shortcut action **Get Today's Seukku Wallpaper** passes it to **Set Wallpaper Photo**. iOS has no wallpaper API.
2. **Widgets:** the app writes `widget-snapshot.json` to the App Group. The widgets only read that file.
3. **Live Activity:** a color countdown banner. It can be restarted from the countdown widget because Live Activities expire after about 8 hours.

## Checking screens in the Simulator

`-screen <home|studio|templates|countdown|camera|cutout|stickerBook|sync>` opens a screen directly and skips permission prompts:

```bash
xcrun simctl launch booted app.seukku.Seukku -screen studio
```

## Tests

```bash
cd Packages/SeukkuKit && xcodebuild test -scheme SeukkuKit -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```
