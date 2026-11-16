# Seukku Design Guide: Swiss Frame, Playful Content

> **Superseded for grid, type and color by [MTA_DESIGN_GUIDE.md](MTA_DESIGN_GUIDE.md) (2026-11-15).** Keep this file for the philosophy (frame vs content, flush-left, objectivity).

This is the rulebook for every Seukku screen, in both Figma and SwiftUI. It adapts Swiss Style (International Typographic Style) to an iOS app built around 다꾸 decoration.

> **Core idea:** the app's frame (navigation, controls, text, layout) follows Swiss rules: grid, flush-left type, one typeface, objective labels. The user's canvas (wallpaper, stickers, handwriting, washi tape) is free and playful. The frame stays quiet so the user's decoration is the loudest thing on screen.

---

## 1. Principles (from the references)

| Swiss principle | What it means | How Seukku applies it |
|---|---|---|
| **Grid as the organizing system** | Every element sits on a modular grid. A grid can be flexible, such as 3 columns, then a full-width block, then 2 columns on one poster (Müller-Brockmann, *Musica Viva*). | One 6-column grid for every screen. Sections may span 6, 3 or 2 columns, but nothing sits off-grid. |
| **Asymmetric layout** | Balance comes from proportion and contrast, not mirror symmetry. | Left-anchored headers and content. Centered layouts only for single-focus moments (§5). |
| **Flush-left, ragged-right** | Left alignment is the central typographic technique. | All UI text is left-aligned. No justified text, and no centered paragraphs. |
| **One sans serif family** | Akzidenz-Grotesk, Univers and Helvetica were chosen for neutrality and readability. Univers proved a single family could cover every size and weight. | **SF Pro** only. It is iOS's neo-grotesque, in the same family line. Hierarchy comes from size and weight, never from a second UI face. |
| **Type does the work** | Typography alone can carry a design, so decoration is rarely needed (Hofmann, Ruder). | No decorative illustration in the UI chrome. Big type is the entry point of each screen. |
| **White space is structure** | Fewer elements, generous space, nothing ornamental. | Spacing comes only from the scale in §3. Every screen gets the "remove one more thing" pass. |
| **Photography over drawing** | Photos show reality objectively. | The only imagery is the user's own: photos and Daily Snap cutouts. Starter stickers are content, not UI art. |
| **Objectivity** | Present information without persuasion. | Labels state facts ("D-14", "Window 1–6 PM"). No hype copy, and emoji only in user content. |
| **Color as a signal** | Use few colors and use them hard, for example one red for emphasis. | Neutral paper and ink, plus **one** accent (pink) for the single most important signal on a screen. |
| **Integral typography** (Gerstner) | Type form and message work as one unit. | Numbers that matter, such as countdowns and streaks, are set very large. The number is the design. |
| **Tension through scale** | Contrast extreme sizes, crop and bleed (Gerstner's *Citroën*, the rotated grid in *Weniger Lärm*). | Allowed in one place per screen, usually the hero number or the lock screen preview. The rest stays calm. |

---

## 2. The grid (iPhone frame 402 × 874 pt)

```
|24|  c  |12|  c  |12|  c  |12|  c  |12|  c  |12|  c  |24|
     49        49        49        49        49        49      (pt, rounded)
```

| Token | Value | Notes |
|---|---|---|
| Frame | 402 × 874 pt | iPhone 16 / 17 Pro. Design here first, then check the 375 pt width (SE / mini). |
| Columns | **6** | Spans allowed: 6 (full), 3 + 3, 2 + 2 + 2, 4 + 2. |
| Outer margin | **24 pt** | `Theme.Space.s24`. Content never touches the edge except full-bleed imagery. |
| Gutter | **12 pt** | `Theme.Space.s12`. |
| Column width | ≈ 49 pt | (402 − 48 − 60) ÷ 6. |
| Baseline unit | **4 pt**, layout rhythm **8 pt** | Every height, padding and gap is a multiple of 4. Prefer 8. |
| Safe areas | Top 54 pt (status bar), bottom 34 pt (home indicator) | Grid rows start below the status bar. |

**Figma setup (every screen frame):**
- Layout grid 1: Columns, Count 6, Stretch, Margin 24, Gutter 12.
- Layout grid 2: Rows, Size 8, Gutter 0, which is the baseline rhythm.
- Every container uses auto layout with spacing from the scale below. No free x/y positioning inside screens.

**SwiftUI:** use `Theme.Space` tokens only. If a value isn't in the scale, the design is wrong, not the scale.

**Exception, the canvas:** the Lock Screen canvas (Studio, previews) uses the system's own zones (clock, widgets, Live Activity) instead of this grid. Inside it the user has free placement. It is the "playful content" zone.

---

## 3. Spacing scale

`4 · 8 · 12 · 16 · 24 · 32 · 48 · 64`

| Use | Value |
|---|---|
| Inside a control (icon to label) | 4–8 |
| Between rows in a group | 12 |
| Card padding | 16 |
| Screen margin, between groups | 24 |
| Between major sections | 32–48 |
| Hero breathing room | 64 |

Add `space/32`, `space/48` and `space/64` to the Figma **Seukku Tokens** collection and to `Theme.Space`.

---

## 4. Typography

**Typeface:** SF Pro (Text and Display come automatically through `Font.system`). **SF Pro Rounded Black** is allowed only for hero numerals (clock, D-day, timer), following Gerstner's idea of the number as the image. In Figma, use Inter as the stand-in for SF Pro and Nunito Black for SF Rounded, because SF Pro doesn't render through the Figma connector.

**Handwriting (Gaegu)** belongs to the content layer only: word stickers, photo captions, and the Sticker Book's collectible titles. It is never used for navigation, buttons, labels or section headers.

### Type scale (a 1.25 ratio, snapped to whole points)

| Style | Size / line height | Weight | Tracking | Use |
|---|---|---|---|---|
| Hero numeral | 64–104 / 1.0 | Rounded Black | −2% | Countdown, clock, streak number |
| Display | 34 / 40 | Bold | −1% | Screen title (one per screen) |
| Title | 22 / 28 | Bold | 0 | Sheet and section titles |
| Headline | 17 / 22 | Semibold | 0 | Card titles, buttons |
| Body | 15 / 20 | Regular | 0 | Descriptions |
| Caption | 13 / 18 | Medium | 0 | Secondary info |
| Label | 11 / 14 | Semibold, UPPERCASE | +6% | Section labels, metadata tags |

### Rules
1. **Flush left, ragged right.** Line length is about 35–60 characters on a 6-column span.
2. **Hierarchy comes from size and weight, then color.** Never italics, underline or a second typeface.
3. **No more than 3 sizes on one screen, not counting the hero numeral.**
4. Uppercase only for the 11 pt label style, with positive tracking.
5. Use scaling text styles (`.largeTitle`, `.title2`, `.headline`, `.body`, `.footnote`, `.caption2`) so text grows with the user's iOS text-size setting. Fixed sizes are allowed only inside the Lock Screen canvas, which must match the real Lock Screen.
6. Numbers use tabular figures (`.monospacedDigit()`) wherever they change: timers, counts, dates.

---

## 5. Alignment and composition

- **Default anchor is top-left.** The screen title sits at column 1 under the status bar, the primary content follows down the left edge, and the primary action sits at the bottom across all 6 columns.
- **Asymmetric balance.** When two blocks share a row, weight them unequally (4 + 2 or 3 + 3 with different content density) rather than mirroring them.
- **Centered layouts are allowed only for single-object focus moments:** the cutout reveal (07) and the camera viewfinder (06). Even there, the text block below goes back to flush-left.
- **Navigation bars are the one centered-title exception** (iOS convention). Use `GridNavBar`:
  - The title (17 pt Semibold, `.headline`) sits on the screen's center axis, x = 201. It is overlaid, never placed between spacers, so unequal side controls can't push it off-center.
  - The leading control (✕ or ‹) has its glyph edge on the 24 pt margin, inside column 1.
  - The trailing action is **plain Semibold ink text** ("Apply", "Save", "Done") with its right edge on the 24 pt margin, inside column 6. No filled pill in nav bars, because the screen's primary filled button lives at the bottom.
  - Every nav control has a hit area of at least 44 pt, extended inward rather than outward, so glyphs stay on the margin.
  - Root screens (Home, Sticker Book) use a flush-left Display title at column 1 instead of a nav bar.
- **One focal tension per screen:** a big number, a full-bleed preview or a rotated sticker. Never two.
- **Alignment check:** every left edge on a screen must line up with a column edge. In Figma, select all and check the X values are 24, 85, 146, 207, 268 or 329.

---

## 6. Color

| Role | Token | Rule |
|---|---|---|
| Ground | `color/studio-bg` #F4F1EC, `color/paper` #FFF8EE | Background planes only. |
| Ink | `color/ink` #2B2622 | All primary text and the primary button. |
| Muted ink | `color/ink-muted`, **change to #6F6760** | Secondary text. The current #8A817A fails contrast (3.4:1). |
| Signal | `color/accent-pink` #FF8FAB | **One** signal per screen: active state, progress or a warning badge. Never body text, because it's 1.9:1 on paper. Use a deeper pink (#D64F79) when it must be text. |
| Surface | `color/surface` #FFFFFF | Cards, sheets, the toolbar. |
| Pastels | butter, mint, sky, lilac | **Content only:** stickers, tape, templates. Never UI chrome or state. |

- Contrast: at least 4.5:1 for text under 17 pt, at least 3:1 for 17 pt+ bold, icons and control outlines.
- Lock Screen templates must keep the clock zone legible against a white clock (at least 3:1). Darken the top 30% of light gradients, or tell the user to pick a dark clock color.
- No gradients in UI chrome. Gradients are allowed in content and templates only.

---

## 7. Imagery and icons

- **Imagery is the user's.** Photos, Daily Snap cutouts and their stickers. The UI has no decorative illustration, mascots or spot art.
- Empty states use type plus one outline icon, for example "No stickers yet", a ⊕ icon, and "Snap now".
- **Icons:** SF Symbols, regular weight, one size per context (20 pt in toolbars, 17 pt inline). Stroke style only (no filled variants), except the active tab or state.
- Full-bleed (edge-to-edge) is reserved for imagery: the camera viewfinder and the cutout background.

---

## 8. Components (Swiss rules applied)

| Component | Rule |
|---|---|
| **Primary button** | Spans all 6 columns, 52 pt tall, ink fill, Headline text, centered label (controls are the one exception to flush-left). One per screen. |
| **Secondary button** | Outline 1.5 pt ink, same size. Never two filled buttons side by side. |
| **Chip** | 36 pt tall minimum (44 pt hit area), Caption-size Medium weight, 12 pt horizontal padding. Selected = ink fill, not accent. |
| **Card** | Surface fill, 16 pt padding, radius 16. Content inside is flush-left, with a Label → Headline → Caption stack. |
| **Section label** | 11 pt UPPERCASE Semibold + 6% tracking, muted ink, 24 pt above its group and 8 pt below. |
| **List row** | 52 pt minimum height, a 1 pt `line` divider that starts at the text's left edge (not the card edge). |
| **Toolbar** | Equal-width cells across 6 columns. Icon 20 pt + Label 11 pt. |
| **Hero number** | Rounded Black, at least 64 pt, flush-left on the grid, with an UPPERCASE Label above it ("COUNTDOWN"). |

Corner radius: 10 (small controls), 16 (cards), 24 (sheets, toolbar). Never mix radii inside one component.

---

## 9. Copy (objectivity)

- State facts. Write "D-14 · Final exam", not "Only 14 days to go, you can do it!". Encouragement belongs in the user's own word stickers, not in UI copy.
- Labels are nouns, and buttons are verbs plus an object ("Add Shortcut", "Place on Lock Screen").
- Sentence case everywhere except the 11 pt labels.
- Emoji appear only in user content and suggested word stickers, never in UI labels.

---

## 10. What this changes in the current v0.1 screens

> **Status (v0.2): applied to all screens in SwiftUI.** Shared pieces: `Grid`, `GridNavBar`, `NavIconButton`, `NavTextButton`, `HeroNumber`, `StatBlock`, `ProgressRule`, `SwissToggleStyle`, `FlowLayout` and `.swissLabel()` in `Seukku/DesignSystem/Components.swift`. The Figma screens 01–09 still show v0.1. The reference is the "v0.2 Proposals" page.

| Screen | Current | Swiss fix |
|---|---|---|
| 01 Home | Title in Gaegu; centered "Synced…" line; two equal cards | Title in SF Pro Display 34 Bold, flush-left. Sync line left-aligned under the preview. Cards as a 4 + 2 split, with the countdown as a hero number. |
| 02 Studio | ✅ v0.2: `GridNavBar` (centered title, ✕ on the margin, text "Apply"); 5-tool toolbar on cols 1–6; zone labels only while dragging; selection box fitted to the sticker | Done. See Figma page "v0.2 Proposals", frame B. |
| 03 Templates | Words stacked vertically; "Picked for…" muted at 3.4:1 | Words flow in a wrapping row on the grid. Fix the muted color. Template cards as a 2 + 2 + 2 span. |
| 04 Countdown | Pink "Save" text | Use an ink Save button. The D-day becomes a flush-left hero number above the form. |
| 06 Camera | Star thumbnail acts as close | Add a ✕ at column 1. The prompt chip is flush-left, with the timer at column 6. |
| 07 Cutout | Everything centered | Keep the sticker centered (focus moment), but put the title, date and privacy note flush-left in columns 1–6. |
| 08 Sticker Book | Title in Gaegu | The screen title moves to SF Pro. Gaegu stays only on sticker names and dates inside cells (collectible content). |
| 09 Sync | Mostly aligned | Already Swiss. Check that every left edge sits at x=24. |

---

## 11. Review checklist (use before marking any frame or screen done)

- [ ] Figma frame has the 6-column (24 / 12) and 8 pt row layout grids.
- [ ] Every left edge lands on a column edge, and every spacing value is on the scale.
- [ ] One typeface in the UI (SF Pro / Inter stand-in), with no more than 3 text sizes plus one hero numeral.
- [ ] All UI text is flush-left (exceptions: controls, focus moments).
- [ ] One accent use per screen, and pastels appear only in content.
- [ ] Text contrast is at least 4.5:1 (small) or 3:1 (large), and touch targets are at least 44 pt.
- [ ] Nothing decorative in the chrome. Any imagery is the user's.
- [ ] Copy states facts, with no emoji in UI labels.
- [ ] Text sizes scale with the iOS text-size setting (outside the canvas).
- [ ] The canvas content (stickers, Gaegu, tape) is still free and playful: the frame got quieter, not the content.

---

## References

- PRINT, [Swiss Style: Principles, Typefaces & Designers](https://www.printmag.com/featured/swiss-style-principles-typefaces-designers/): cleanliness, readability, objectivity, grid plus asymmetry, the typeface lineage.
- [swiss-design.fun](https://swiss-design.fun/): less is more, modular grids, type as the main visual, size as hierarchy.
- Wikipedia, [Swiss Style (design)](https://en.wikipedia.org/wiki/Swiss_Style_(design)): left alignment as the central technique, objectivity, the modular grid.
- Poster House, [The Swiss Grid](https://swissgrid.posterhouse.org/): flexible grids (Hofmann, Gerstner's "programmes"), Zurich versus Basel, integral typography, color as force.
- [Designspiration: Swiss Design](https://www.designspiration.com/topics/swiss-design/): visual mood board only (no written principles).
- Further reading: Josef Müller-Brockmann, *Grid Systems in Graphic Design*; Emil Ruder, *Typographie*.
