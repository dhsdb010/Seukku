# User flow, wireflow and the v0.5 MTA redesign

**Figma page:** "v0.5 MTA · Core screens + Flow"

- Screens 01–09 sit in the top row.
- **F1 · User flow** is below them.
- **F2 · Wireflow** is to the right of F1.

**Previews:** `previews/v0.5-core-screens-01-09.png`, `previews/v0.5-F1-user-flow.png`, `previews/v0.5-F2-wireflow.png`

## 1. Does v0.1 fit the MTA rulebook? No.

| Rule (MTA guide) | v0.1 | Fits? |
|---|---|---|
| 4-column grid, 30 / 15 | No layout grid; 24 pt margins; content starts at 24 and 48 | ✗ |
| Off White `#F5F5F5` and Black | Warm paper `#FFF8EE`, brown ink `#2B2622` | ✗ |
| One New Blue action | Pastel pink `#FF8FAB` and dark ink pill buttons | ✗ |
| Helvetica (Inter stand-in) for UI; Gaegu only on stickers | Gaegu in titles ("Seukku 스꾸", "Sticker Book"); Nunito Black for UI numbers | ✗ |
| Status colours only with meaning | Pastels used as decoration across the chrome (mint, butter, lilac, sky) | ✗ |
| Route bullets and black cards | None | ✗ |
| Big number + label | Partly (the D-14 tiles), but in Nunito | ~ |

**Verdict:** all nine screens needed a redesign. The structure and features carried over; the visual system didn't.

## 2. What changed in v0.5 (01–09)

- **01 Home:**
  - "Seukku" title in Inter Bold 30.
  - Lock Screen preview in columns 1–2, with two black stat cards in columns 3–4 (D-13 exam, 12-day streak).
  - A "Today" list with route bullets (Goal, Sticker Book, Cabinet).
  - New Blue "Edit in Studio" button.
- **02 Studio:**
  - Centred title with "Apply" as text (Option A).
  - Dashed safe zones and the selection chrome.
  - A black hint pill.
  - A 6-tool toolbar with 22 pt line icons and 11 pt labels.
- **03 Templates:**
  - The sheet slides over the dimmed canvas.
  - Black-selected chips and 3-up template cards on the grid.
  - Word stickers keep Gaegu, because they're sticker content.
- **04 Countdown:**
  - Hero "D-13" in Inter Bold 88, with a live preview of the ring widget.
  - White grouped cards and black category chips.
  - New Blue toggles.
- **05 Lock Screen + Snap alert:** the same as N1.
- **06 Camera:**
  - Black background with a Lifestyle-pink timer (the Daily Snap colour).
  - The prompt is the screen title, inside a 342 pt viewfinder.
  - Shutter in the centre, the last sticker in column 1, flip camera in column 4.
- **07 Cutout:**
  - The sticker is the single focus.
  - "STICKER #7" label and title.
  - A Finish chip row: Plain, Mono, Puffy, Holo (locked until earned).
  - New Blue "Place on Lock Screen" and an outline "Save to Sticker Book".
- **08 Sticker Book:**
  - Large title and a black streak card with pink day dots.
  - A segmented control.
  - A **4-up grid that matches the 4 columns exactly**, ending in a dashed "Snap now" cell.
- **09 Sync:**
  - Step label and title.
  - A black card that previews the 2-step Shortcut.
  - Steps 1–2–3 as route bullets.
  - New Blue "Add Shortcut" and an outline "I'll do it later".

All nine are 402 × 874 with the 4 / 30 / 15 grid attached, colours bound to the "MTA Tokens" variables, and Inter for the interface text.

## 3. User flow (F1): six journeys

| Lane | Journey | Path |
|---|---|---|
| A | **First run** | Install → allow notifications (+ calendar) → 09 Shortcut setup (or later) → 01 Home |
| B | **Decorate** | 01 → 02 Studio → 03 add templates, stickers, words → *clear of the clock?* (no → "Move it" back to 02) → Apply renders the wallpaper → ⇢ the Shortcut sets the Lock Screen → 05 |
| C | **Daily Snap** | ⇢ random alert (N1, 2-min timer) → *long-press?* → ⇢ N2 expanded → 06 Camera → 07 on-phone cutout → *place now?* → 02 Studio, or 08 Sticker Book (streak +1) |
| D | **Countdown** | 01 card → 04 editor → ⇢ widgets + Live Activity → ⇢ D-7 / D-1 banners → ⇢ N4 D-day alarm |
| E | **Goals** | G1 New goal → G2 Goal active → ⇢ N3 check-in (works without the app) → *done by the deadline?* → G3 Badge → G4 Cabinet; if not, it stays a grey outline |
| F | **Collect & wear** | 08 / G4 → place on the Lock Screen → placements +1 → wear (Used → Loved → Vintage ★), with optional Laminate |

⇢ marks steps outside the app (notifications, widgets, Shortcuts). Settings → Reminders (N5) controls every notification, with a limit of 2 a day.

## 4. Wireflow (F2)

There's one row of real screens per journey, with the trigger written on each arrow. Dashed arrows are outside the app.

- **Decorate:** 09 → 01 → 02 → 03 → 05.
- **Daily Snap:** 05 → N2 → 06 → 07 → 08.
- **Countdown:** 01 → 04 → N4.
- **Goals:** 01 → G1 → G2 → N3 → G3 → G4 → G6.
- **Plan and settings:** G2 → G5 (year view), and 01 → N5 (settings).

## 5. Gaps the flow exposed, now designed (screens 10–15)

| Gap | Screen | What it does |
|---|---|---|
| Welcome and permissions | **10 Welcome** | A full-bleed New Blue section page with a sticker cluster, "Seukku" at 48 pt and a white "Get started" button. Step 1 of 3. |
| | **11 Permissions** | Two cards, Notifications (recommended, never more than 2 a day) and Calendar & Reminders (optional). Each has its own Allow button. "Continue". Step 2 of 3, and 09 Sync is step 3. |
| Goal entry on Home | **01 Home** (updated) | A New Blue "+ New goal" on the right of the TODAY label, which leads to G1. |
| Studio sticker picker | **12 Studio · Sticker picker** | A sheet over the canvas with Sticker Book · Cabinet · Starter tabs and a 4-up grid. Each cell shows placements used (0/3 → 3/3 "Refill"), the 4-dot wear meter, ∞ Vintage and Laminated, and locked holo badges. |
| Settings root | **13 Settings** | Groups for Notifications (Reminders → N5), Lock Screen (Shortcut connected, Widgets), Stickers (wear toggle, Laminated, on-device cutout) and About. |
| Cutout tap-to-pick | **14 Cutout · Pick subject** | "2 things found". The chosen subject gets a New Blue outline and a check, the others a dashed white outline. "Use this one" or "Refine edge". |
| Refine brush | **15 Cutout · Refine brush** | A transparency checkerboard, an Add / Erase switch, a size slider, Undo and "Save sticker". The Add stroke shows in New Blue. |

The F1 user flow now names these screens: lane A uses 10 and 11, lane B uses 12, lane C uses 14 and 15, and Settings is 13. They aren't in the F2 wireflow rows yet.
