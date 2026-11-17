# Seukku: progress report

As of 2026-11-16. The target is a TestFlight build by 2027-01-31.

Seukku is a Lock Screen 다꾸 app. You decorate your iPhone Lock Screen with stickers, a countdown and a focus timer. You snap real things into stickers, show your screen to close friends and swap stickers by tapping phones. Artists sell sticker packs in the Shop.

## Built and working

| Area | What's there | Commit |
|---|---|---|
| Base | The app, Lock Screen widgets, and the SeukkuKit package (models + 67 tests incl. 8 for the shop, all passing) | bf7b922 |
| Design system | Swiss v0.2, then MTA v0.3/v0.5: 4 columns (30/15), New Blue, black cards, route bullets. The fonts are locked. | f285a2f, b5cd0d1, this change |
| Home | **v0.5 MTA.** The Lock preview sits beside the countdown and streak cards. The TODAY list has Focus, Sticker Book, Friends and Shop. "Edit in Studio" in New Blue. The sync label only says synced after the Lock Screen has actually changed. | this change |
| Studio | **v0.5 MTA.** Free canvas with safe zones, and one black hint pill (gesture tip or zone warning). Six tools: Templates, Stickers, Photos, Text, Widgets, Layers. | this change |
| Daily Snap → sticker | Camera or Photos → on-device cutout → editing zone (crop, brush, outline/holo styles) → Sticker Book. The streak counts once a day. | 2e8fe6e, 9f49a78, aa63a0b |
| Focus timer | Disc, Clock and Segment faces. Live Activity, Lock Screen widget, a stamp when you finish. | 442d8b3, 8e71812 |
| Show | Post your Lock Screen to close friends and react with a sticker. | cd3be67 |
| Tap to give | NameDrop-style sticker gift (MultipeerConnectivity + NearbyInteraction). Tested between two Simulators. | cd3be67 |
| Close friends | Invite links, QR code, add nearby, remove and block | 5de3bec |
| iCloud sharing | Friends see each other's shows via a CloudKit zone share. **Switched off:** it needs a paid developer team (design/ICLOUD_SHARING.md). | 8ec175a |
| Sticker Shop | **New.** Search, artist ad banner, artist page, packs and single stickers, buying (test mode), and Sell your stickers with review status (design/STICKER_SHOP.md). | this change |

## Designed in Figma, not built yet

- 10 Welcome and 11 Permissions (first run).
- 13 Settings.
- Goals G1–G6, the Cabinet of badges, and N5 Reminders.
- The v0.5 restyle of Countdown, Sticker Book, Templates and Sync. They still use v0.2.

## Known gaps

- **Persistence.** Stickers aren't saved between launches (only the board, shows, friends and shop ownership are). This is the biggest gap before TestFlight.
- **Streak.** It doesn't reset after a missed day.
- **Contrast.** The Cozy Planner template's white clock is hard to read on its light background.
- **Sticker pass.** It has no edition or wear fields yet (design/STICKER_WEAR.md).
- **Shop.**
  - Payments are a test stub. Next is StoreKit 2.
  - The catalog is local sample data.
  - There's no review backend.
  - Archivo Black isn't bundled.
- **Paid Apple Developer team.** iCloud sharing and App Store payments both need one.
- **Simulator.** Since the macOS update it's unstable: it hangs, drops taps and returns stale screenshots. Restarts and `simctl` screenshots work around it.

## Suggested order to TestFlight

1. Save stickers to disk (SwiftData or App Group JSON). Fix the streak reset.
2. Build first run: Welcome, Permissions, and the Shortcut sync setup.
3. Join the paid developer program. Switch on iCloud sharing, and wire StoreKit 2 for the Shop.
4. Restyle the remaining screens to v0.5 (Countdown, Sticker Book, Templates, Sync, Settings).
5. Goals and badges (G1–G6), if there's time before 2027-01-31. Otherwise move them to the next release.
