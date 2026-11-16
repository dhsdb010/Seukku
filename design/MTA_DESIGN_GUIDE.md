# Seukku Design Rulebook: MTA System

**Status: primary rulebook (from 2026-11-15).** It replaces the grid, type and color rules in [SWISS_DESIGN_GUIDE.md](SWISS_DESIGN_GUIDE.md). The Swiss guide stays as background philosophy (flush-left, objectivity, "frame vs content"). Where the two disagree, this file wins.

Source: *MTA UX/UI Design System* (Spring 2021 deck, `MTA design guide.pdf`, 39 pages). It's a modern, clean, transit-grade system descended from Vignelli's 1970 NYCTA manual. The deck opens with Vignelli's line: good design is *"a language, not a style."*

> **Seukku in one line:** a transit-clear frame (Helvetica, black and off-white, one New Blue, route-bullet circles, black cards) carrying playful, collectible stickers. The frame reads like a subway sign; the stickers feel like 다꾸.

---

## 1. Principles (MTA → Seukku)

| MTA principle | Meaning in the deck | Seukku rule |
|---|---|---|
| **Relate** | Empathy; design from rider scenarios | Every screen starts from a user moment: "I have an exam in 13 days", "I finished my run". Copy names the user's goal, not the feature. |
| **Adapt** | Flexible across sizes, colors, content | One component set across app, Lock Screen, Home Screen widgets and StandBy. Dynamic Type everywhere outside the canvas. |
| **Collect** | Leave room for feedback | Collecting is the core loop: snaps, goals and badges all end in the Sticker Book or Cabinet. |
| **Consolidate** | One cohesive platform for quick access | One place per job: Studio (decorate), Goals (commit), Cabinet (collect). No duplicate entry points. |
| **Calculate** | Visualize computations, schedules, delays | Time is data. Show countdowns, streaks and progress as numbers, dot rows and bars, never only as prose. |
| **Renovate** | Modernize through iteration | Ship small, measure, refine. Each screen version is kept in Figma ("v0.x" pages). |

---

## 2. Grid (mobile)

The MTA mobile app grid is **4 columns, 30 pt margins, 15 pt gutter**.

| iPhone 16/17 Pro, 402 pt wide | Value |
|---|---|
| Columns | **4** |
| Margins | **30 pt** |
| Gutter | **15 pt** |
| Column width | (402 − 60 − 45) ÷ 4 = **74.25 pt** |
| Column left edges | **30 · 119.25 · 208.5 · 297.75** |
| Spans | 1 = 74.25 · 2 = 163.5 · 3 = 252.75 · 4 = 342 |
| Vertical rhythm | 5 pt base (half of the 15 pt gutter), with stacks of 10 / 15 / 20 / 30 / 45 / 60 |

- **Figma:** Layout grid → Columns 4, Stretch, Margin 30, Gutter 15. Rows grid 5 pt (hidden by default).
- **SwiftUI:** `Grid.columns = 4`, `margin = 30`, `gutter = 15` (replaces 6 / 24 / 12).
- **Spacing scale:** `5 · 10 · 15 · 20 · 30 · 45 · 60`.
- **Lock Screen canvas:** still exempt (iOS zones decide), as before.

---

## 3. Typography

**Typeface: Helvetica Neue** (bundled on iOS), in Regular, Medium and Bold. One family only. Hero numbers also use Helvetica Neue Bold. They replace SF Rounded Black, because MTA numbers are tight and upright (the bus-pole time, the fare card).

The mobile scale is taken from the deck. Tracking is −1% throughout.

| Style | Size | Weight | Use in Seukku | SwiftUI (`relativeTo:`) |
|---|---|---|---|---|
| Display Large | 48 | Bold | Hero numbers (D-13, streak, timer) | `.largeTitle` |
| Display Medium | 30 | Bold | Screen title | `.title` |
| Headline | 26 | Bold | Card hero line ("Coney Island"-style) | `.title2` |
| Subhead Medium | 24 | Medium | Section title in sheets | `.title3` |
| Button 1 | 20 | Medium | Primary button label | `.headline` |
| Subhead Normal | 18 | Medium | Row title | `.headline` |
| Body 1 | 18 | Regular | Body text | `.body` |
| Button 2 | 16 | Medium | Secondary and text buttons, chips | `.callout` |
| Body 2 | 14 | Regular | Captions, metadata | `.footnote` |
| Label (Seukku addition) | 11 | Bold, UPPERCASE, +6% | Section labels, map-sign style | `.caption2` |

**Rules**
- Flush-left everywhere. Centered text only for the nav-bar title and single-object focus moments.
- At most 3 styles per screen, plus one Display Large number.
- Use `Font.custom("HelveticaNeue-Bold", size: 48, relativeTo: .largeTitle)` so sizes scale with Dynamic Type.
- **Figma:** use Helvetica Neue if it renders, otherwise Inter as the stand-in.
- **Handwriting (Gaegu)** is for sticker content only (word stickers, captions), unchanged.

---

## 4. Color

| Role | Name (deck) | Hex | Seukku use |
|---|---|---|---|
| Primary | **New Blue** | `#0050EA` | The single action color: primary buttons, links, today marker, selection |
| Primary | **Off White** | `#F5F5F5` | App background (replaces the warm `#F4F1EC`) |
| Primary | **Black** | `#000000` | Text, black cards, nav glyphs, dark screens |
| Status | **On Track** | `#139240` | Goal on schedule, completed days, success |
| Status | **Urgent** | `#FF0000` | Deadline ≤ 24 h, overdue, destructive |
| Status | **Obstacle** | `#FF6B00` | Warnings ("covers the clock"), missed check-in |
| Status | **Yellow** | `#FFD51F` (approx.) | Notice cards and highlight band (yellow alert card) |
| Tertiary | **Lifestyle** | `#FF0099` | Sticker and decoration accents (replaces pastel pink in chrome) |
| Tertiary | **Assistance** | `#8A05B9` | Help and onboarding sections |
| Tertiary | **Dark Blue** | `#0524C8` | Pressed state of New Blue |
| Neutral | **Gray 1** | `#404040` (approx.) | Secondary surfaces on dark |
| Neutral | **Gray 2** | `#969696` | Disabled; metadata on black only (not on Off White for small text) |

**Rules**
1. **One New Blue action per screen.** Status colors carry meaning only: green = on track, red = urgent, orange = obstacle. Never use them as decoration.
2. Text on Off White is Black (or `#555555` minimum for secondary, about 7:1). White on New Blue passes (about 5.6:1).
3. **Route-bullet rule:** a colored circle with white Helvetica Bold inside is the signature mark. Use it for calendar days, milestones, goal badges and category tags.
4. Pastel palettes (butter, mint, sky, lilac) are for **sticker content and templates only**. They never appear in chrome.

---

## 5. Iconography

- Line icons (Lucide-like, as in the deck), 1.5–2 pt stroke, on a **24 × 24 live area** with padding.
- Sizes: **48** (display large, buttons and menus), **40** (display standard), **32** (mobile standard), **16** (small).
- SF Symbols in the matching style (regular weight, outline) are allowed in code.
- **Route bullets** (circles with a letter or number) are a component, not an icon (§6).

---

## 6. Components

| Component | Spec (from deck) | Seukku use |
|---|---|---|
| **Primary button** | Pill, New Blue fill, white Button 1 | One per screen: "Start goal", "Edit in Studio" |
| **Secondary button** | Pill, 1.5 pt black outline, Black text | "Save to Sticker Book", "Later" |
| **Icon button** | Circle, outline (default) or New Blue fill (pressed or primary) | Add (+), camera, check-in |
| **Value tile** | Rounded square, black outline, big number ("$5" tile; green or red fills for states) | Days-left tile, count tiles |
| **Text button** | Small dot + Button 2 text | Inline actions ("● Sync now") |
| **Route bullet** | Circle, solid color, white bold numeral or letter. Sizes 24 / 32 / 44 | Calendar days, milestones, category tags, widget marks |
| **Black card** | Black fill, radius 20–24, 1.5 pt white inner keyline optional, white text: Headline + Body 2 | Goal cards, Live Activity preview, announcements |
| **Alert card** | Yellow fill, black text | Notices ("Live Activity expires in 1 h") |
| **Profile tile** | Small colored square, big number + label ("59° SUNNY", "M22 13 min") | Widgets, Home stats |
| **Segmented / list rows** | Pill outlines on black (map inputs) | Filters on dark screens |

Corner radii: pills fully rounded; cards 20; tiles 14; route bullets are circles.

---

## 7. Layout patterns (from the deck's mobile and kiosk modules)

- **Header band:** small UPPERCASE metadata line at the top (the deck's "METROPOLITAN TRANSPORTATION AUTHORITY · UX/UI DESIGN SYSTEM · SPRING 2021"). In Seukku this is the Label style: "GOAL · 13 DAYS LEFT".
- **Big number + label:** the bus-pole clock ("9:27" above the STOPS / TIME / DISTANCE tiles). Hero number above a row of value tiles.
- **Black card grid:** two or three cards per row on the 4-column grid (spans 2 + 2, or 4).
- **Section dividers:** full-bleed color pages (purple, blue) with a large index number. Use these for onboarding chapters and empty states.

---

## 8. Stickers and holographic style

The frame is transit-plain; stickers are where the play goes. These rules keep stickers consistent with each other.

### 8.1 Sticker rule grid

Figma: the "Sticker/Rule grid" component, documented in frame A2.

- **Size:** 280 artboard with a 220 sticker in the middle. The 30 pt margin is for the shadow and the peel.
- **Module:** 20 pt, 11 × 11. The odd count gives a true centre module.
- **Text position:** the main text is centred on both axes. Rotate only around the centre.
- **Die-cut edge:** r110, with an 8 pt white cut margin.
- **Ring text:** on r86, starting at 12 o'clock, evenly spaced.
- **Safe area:** content stays inside r70, so no more than 140 wide.
- **Type:** Archivo Black for hero words and ring text, Gaegu for handwriting, Inter for small caps lines.
- **Clusters:** 64 pt circles with an 8 pt gutter, centred as a group.
- **Silhouettes:** centred on the subject's main mass.
- **Regular stickers:** a 6 pt white die-cut edge with rounded joins (never mitred spikes), and a soft shadow at 16% black, y 3, blur 8.

### 8.2 Holographic: "holo frames the print"

Holo is a finish, not a fill. It sits in **one zone** of the sticker, and the printed artwork stays solid and readable. A sticker that is holo all over is not allowed.

**The standard is H2–H4.** They are the only approved holo styles, and their Figma samples are the reference: page "v0.3 MTA · Goals · Stickers", frame "H · Holographic standards". The earlier all-over holo sample (H) was retired on 2026-11-15.

| Style | Holo zone | Print | Use for | Figma |
|---|---|---|---|---|
| **H4 · Foil rim** (default) | The die-cut rim, 14 pt, plus the peel | Rich MTA gradients, black or white type | Goal badges and milestones | H4 |
| **H2 · Glitter edge** | The die-cut margin, as glitter | Flat MTA colours, Gaegu letters | Daily Snap and streak stickers | H2 |
| **H3 · Holo film + black ink** | The base film, showing through knocked-out letters and the margin | Black ink only | Word stickers and limited drops | H3 |

**Recipes.** These match the H2–H4 samples.
- **Foil rim (H4):**
  - Linear silver base `#B9BCC8 → #F2F2F6 → #A9ADBB`.
  - Angular iridescent layer at 75%: pink `#FF8FD8`, butter `#FFE98F`, mint `#8FFFD0`, sky `#8FCBFF`, lilac `#C29BFF`.
  - One diagonal white sheen streak (Screen blend, peak 80–85%).
- **Glitter (H2):**
  - A silver gradient base, masked to the die-cut.
  - About 700 dots of 3–9 pt in pastel iridescent colours plus white, at 55–100% opacity.
- **Film (H3):**
  - Pearl `#EEF0F5`.
  - An angular pastel layer at 70%.
  - One sheen streak.
- **Print faces:** MTA hues only.
  - Gradients run diagonally between two related hues, for example Yellow→Obstacle or Lifestyle→Urgent.
  - Add a soft white radial highlight of 22–28% at the centre.
- **Glints:** 4-point stars. They sit on the rim or the film, never over text, and there are 7 at most.
- **Peeled corner (optional, one per sticker):**
  - On the top-right corner, folded along a 45° line, 80–85 pt.
  - The flap shows the silver-holo back, with a white fold line at 85% and a drop shadow (x −6, y 8, blur 10).

**Rules**
1. Keep the holo in one zone. Don't put holo type on a holo base.
2. Type sits on print or ink and never directly on busy holo. The exception is knocked-out letters on film, which must be Archivo Black at least 60 pt.
3. Text is centred per §8.1. Contrast between print and type is at least 4.5:1.
4. Holo is a reward, not decoration:
   - Foil rim for goals of 30 or more days.
   - Glitter edge for 7-day streaks.
   - Film for special drops.
   - Everyday stickers stay non-holo.
5. In the app, the sheen streak and glints move with device tilt (CoreMotion, at most ±12°). The print never moves. With Reduce Motion on, the holo stays static.
6. Show stickers on dark or saturated backgrounds (black, New Blue, slate), not on Off White, so the edge reads.

---

## 9. Accessibility (the deck includes braille kiosks: treat this as first-class)

- Contrast is at least 4.5:1 for text under 18 pt and at least 3:1 for 18 pt+ bold and icons.
- Touch targets are at least 44 pt. Icon buttons are 48 pt.
- Never rely on color alone: route bullets pair color with a number or letter, and status uses a word ("ON TRACK").
- VoiceOver labels on every bullet and badge ("Day 14, completed").
- Dynamic Type on all UI text.

---

## 10. Migration from the Swiss v0.2 frame

| Token or rule | v0.2 (Swiss) | MTA rulebook |
|---|---|---|
| Grid | 6 col · 24 / 12 | **4 col · 30 / 15** |
| Typeface | SF Pro + SF Rounded Black numbers | **Helvetica Neue** (all), Bold numbers |
| Background | `#F4F1EC` warm paper | **`#F5F5F5` Off White** |
| Ink | `#2B2622` | **`#000000`** |
| Accent | Pastel pink `#FF8FAB` (one per screen) | **New Blue `#0050EA`** (one per screen) + status colors with meaning |
| Toggle on | Ink | **New Blue** |
| Cards | White, radius 16 | White on Off White, **or black cards** for goals and hero content |
| Marks | none | **Route bullets** |

Unchanged: `GridNavBar` behavior (centered title, controls on the margins), flush-left content, the Lock Screen canvas exemption, and Gaegu for content only.

---

## 11. Dieter Rams' ten principles (design test)

Added on 2026-11-15. MTA tells us *how things look*. Rams' ten principles of good design tell us *whether a design should exist at all*. Every new feature passes this test before it reaches Figma, starting with the Focus timer (`FOCUS_TIMER.md`). Below, each principle gets one line in our own words, plus what it means in Seukku.

| # | Principle | In our words | In Seukku |
|---|---|---|---|
| 1 | **Innovative** | New technology is a chance, never the goal. | Use iOS where it truly helps: Live Activity in StandBy, Screen Time shields, on-device cutout. No gimmicks. |
| 2 | **Useful** | It must work, and feel good to use. | Every screen has one job. The Focus timer sets, runs and ends a session. Nothing else. |
| 3 | **Aesthetic** | We live with daily things, so their beauty matters, and it comes from careful execution. | Grid, centre line and type scale are checked on every frame (§2, §3, §12). |
| 4 | **Understandable** | The product explains itself. | A dial that shows time as a shrinking shape. The knob position *is* the setting. No tutorial needed. |
| 5 | **Unobtrusive** | Tools are neutral, so the user's own expression shows. | The chrome stays plain (off-white, black, one accent). Colour and play live in the user's stickers. |
| 6 | **Honest** | Never promise more than it does. | Say "blocks the apps you choose", not "locks your phone". Say "made on your phone" only when it's true. |
| 7 | **Long-lasting** | Avoid trends, so it never looks dated. | Geometry, Helvetica-style type and real-object metaphors (dials, knobs, segments). No glassy fads. |
| 8 | **Thorough** | Nothing arbitrary; accuracy is respect. | Every size sits on the grid and type scale. Every state is designed: set, running, paused, done, blocked. |
| 9 | **Environmentally friendly** | Save resources, avoid visual pollution. | Dark StandBy faces, low-frequency updates, at most 2 notifications a day, no infinite feeds. |
| 10 | **As little design as possible** | Less, but better. | Take one more thing off before shipping. One accent per screen, one primary action. |

**How to use it:**
- **Before designing:** write one sentence for #2 (what job does this screen do?) and one for #6 (what can it honestly do on iOS?).
- **Reviewing:** if an element serves none of #2, #4 or #8, delete it (#10).
- **Physical metaphors are allowed** when they make the product talk (#4): dials, knobs, segment displays and stickers. Copy how they behave, never a brand's logo or exact product.

### 11.1 Haptics (the knob rule)

- One light **selection tick per minute** as the knob turns.
- A firmer **impact at every 5 minutes**.
- A **rigid stop** at 0 and at 60 (or 120).
- A **success pattern** on Start.
- Haptics follow the system setting and can be turned off in Settings.
- Never more than one tick per 30 ms while spinning fast.

---

## 12. Review checklist

- [ ] The Figma frame has the 4-column 30 / 15 grid, and left edges sit at 30 / 119.25 / 208.5 / 297.75.
- [ ] Only Helvetica Neue (or the Inter stand-in) in the UI. At most 3 styles plus one Display Large number.
- [ ] One New Blue action. Status colors only where they carry meaning.
- [ ] Route bullets have a numeral or letter and an accessibility label.
- [ ] Black cards use white text at 4.5:1 or better.
- [ ] Touch targets are at least 44 pt, and text uses Dynamic Type.
- [ ] Stickers and templates keep their playful palette; the chrome stays transit-plain.
- [ ] Stickers sit on the sticker rule grid (§8.1): text centred, white edges with rounded joins.
- [ ] Holo matches one of the H2–H4 standards: one zone only (rim, glitter edge or film), and the print stays readable (§8.2).
- [ ] Passes the Rams test (§11): one job (#2), honest about what iOS allows (#6), nothing arbitrary (#8), one more thing removed (#10).
