# Sticker wear: showing how loved a sticker is

**Figma:** page "v0.3 MTA · Goals · Stickers", frame "S · Sticker wear (uses + age)".
**Related:** `GOALS_STICKERS_WIDGETS.md` (reuse rule B) and `MTA_DESIGN_GUIDE.md` §8.

## Idea

A real sticker that you peel off and stick back down picks up dust and creases, and its corner starts to lift. Seukku uses the same thing as a **memory**: you can see how many times a sticker has been placed on the Lock Screen and how old it is.

- Wear never breaks a sticker and never blocks its use.
- It's a sign the sticker is loved, not damage.

## What counts

| Signal | Source | Weight |
|---|---|---|
| **Placements** | Each peel → stick onto the Lock Screen board (Studio "Apply" with the sticker on it). Re-arranging inside one session doesn't count. | Main driver |
| **Age** | Days since the sticker was earned or made | Nudges the level up by 1 at most: 30 days → +½ level, 365 days → +1 level |

`wearLevel = min(4, stage(placements) + ageBonus)`, where `stage` is 0 → 0, 1 → 1, 3 → 2, 6 → 3 and 10+ → 4.

## Stages

| Level | Name | Placements | What you see |
|---|---|---|---|
| 0 | **New** | 0 | Crisp, bright white edge |
| 1 | **Used** | 1–2 | Small lifted corner (12 pt), a few specks of dust |
| 2 | **Loved** | 3–5 | Corner 18 pt, more dust, 1 crease, face 8% faded, warm edge `#F2EEE6` |
| 3 | **Well-loved** | 6–9 | Corner 24 pt, 2 creases, 14% fade, edge `#E8E1D3`, light yellowing |
| 4 | **Vintage** | 10+ | Corner 30 pt, 3 creases, 22% fade (the cap), edge `#DDD2BC`, warm yellowing; earns a ★ in the Cabinet |

**Effect order.** Effects build up in this order: lifted corner → dust → creases → fade → yellowed edge.

**Readability.** Text and the main face always stay readable:
- Fade is capped at 22%.
- Creases are 1 pt hairlines at no more than 22% dark and 55% light.

## Holo stickers (H2–H4)

- **H4 foil rim:** the shine streak dims to 60% at Vintage, and the peel flap scuffs.
- **H2 glitter edge:** the glitter thins, losing up to 40% of the dots.
- **H3 film:** the film turns hazy (+10% white).
- The print follows the same fade cap as other stickers.

## Choices for the user

- **Laminate** keeps a favourite sticker mint by freezing its wear. It's a small reward, for example after 7 Daily Snaps in a row.
- **Wear on/off** in Settings, for people who want stickers that always look clean. The placement count is still kept.
- **Sticker detail sheet:** "Placed 6× · first used Nov 2 · 42 days", with the 4-dot wear meter (route bullets).

## How it fits reuse rule B

Rule B gives each badge 3 placements, and refills turn it into an unlimited badge.

Wear is the visible side of that counter. A badge that has been refilled and used a lot naturally ends up **Vintage**, which turns heavy use into status.

## Implementation notes

- **Data:** add `placements: Int`, `firstPlacedAt: Date?` and `laminated: Bool` to `CollectedSticker`. Count a placement in `AppModel` when a board containing the sticker is applied.
- **Rendering:** add a `StickerWearOverlay(level:seed:)` view drawn over `StickerView`.
  - Seed the dust and crease positions with the sticker ID so they stay put between renders.
  - Draw the lifted corner as a clip of the top-right corner plus a flap with a gradient and shadow.
  - Do all of this in SwiftUI `Canvas`, with no images.
- **Wallpaper:** the rendered Lock Screen wallpaper (`WallpaperRenderer`) includes the wear. Widgets show it too.
- **Accessibility:** the VoiceOver label says, for example, "Hello I'm sticker, placed 6 times, well-loved".
