# Seukku — project rules for Claude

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
