# Spec: Goals → Badges, Sticker Styles, Widgets (v0.3 proposal)

Figma: page **"v0.3 MTA · Goals · Stickers"** (frames A, G1–G5, W). Rules: [MTA_DESIGN_GUIDE.md](MTA_DESIGN_GUIDE.md).
Status: design proposal. Nothing is built yet.

---

## 1. The idea in one loop

```
Set a goal ──▶ pick a badge (style) or snap one ──▶ countdown + check-ins ──▶ finish by the deadline
     ▲                                                                                 │
     └──── reuse the badge on the Lock Screen ◀── Cabinet (collector library) ◀── earn it
```

**Recommendation: a Goal is a Countdown with a reward.** Today's single Countdown becomes the first Goal, so this is an extension of existing code, not a new silo (MTA "Consolidate"). Daily Snap stays separate. Its stickers go to the Sticker Book, and both live in the Cabinet as two tabs (Badges · Snaps).

## 2. Goal model (SeukkuKit)

| Field | Type | Notes |
|---|---|---|
| `id`, `title` | UUID, String | "Run 5K under 30 minutes" |
| `startDate`, `deadline` | Date | Countdown and progress reuse `Countdown` math |
| `cadence` | `.daily` / `.weekly(n)` / `.none` | Drives check-ins and milestones |
| `milestones` | `[Milestone]` (day offset, title, done) | Route bullets 7 · 14 · 21 · 28 |
| `checkIns` | `[Date]` | One per cadence period, from the app, a widget button or Shortcuts |
| `badge` | `BadgeDesign` (style + text + color, or snap image ID) | §4 |
| `state` | `.active` / `.completed(date)` / `.missed` / `.archived` | Missed means the deadline passed without completion |
| `placements` | Int (used) / Int? (limit) | Reuse rule (§3) |

**Completion:** the user taps "Complete" (or all milestones are done) before the deadline, and the state becomes `completed`. G3 plays the reward animation and the badge goes to the Cabinet. **Missed:** the badge stays as a grey dashed outline ("locked"). It's visible but can't be placed, which is a gentle nudge, never a punishment.

## 3. Reuse rule options (the user isn't sure yet)

| Option | Rule | Pros | Cons |
|---|---|---|---|
| **A. Unlimited** | Earned badges can be placed anywhere, any number of times | Simplest, no friction | Badges feel less special |
| **B. Charges (proposal in G4)** | Each badge has 3 placements. Completing the same goal again refills it, and 3 refills make it ★ unlimited | Repetition becomes mastery (milestone feel), creates a return loop | Needs a counter and copy that explains it |
| **C. Tiers** | Bronze, Silver, Holo by streak or difficulty. Holo (photo pipeline) only for long goals of 30+ days | Holographic stickers get premium meaning | More rules to explain |

**Recommendation: B for the beta, with Holo from C as the reward for goals of 30+ days.** Both are easy to change later, because placement is just a counter.

## 4. Sticker styles (frame A): how each is made in code

| Style | Built from | Notes |
|---|---|---|
| 1 · Starburst | SwiftUI `Shape` (n-point star, inner radius 0.86) + text on a circle | Center text = D-day or the goal word. Default Urgent red |
| 2 · Ring seal | Circle + text on a circle + one SF Symbol | On Track green for streak and milestone badges |
| 3 · Mono die-cut | Vision subject mask → posterize to black → white dilated edge + Archivo Black text | The same pipeline as the snap cutout, with a "mono" filter |
| 4 · Fruit label | Ellipse + inner keyline + code number + small label, rotated −10° | One per completed day for long goals (calendar posters) |
| 5 · Route bullet | Circle + bold numeral (MTA) | Milestones, calendar days, widget marks |
| 6 · Holographic photo | Vision lift + Core Image holo border, sheen, bevel and peeled corner | Prototype: `design/samples/holo-sticker-generator.swift`. In the app, render at 1–2k and animate the sheen with device tilt (CoreMotion) · Finish rules: `MTA_DESIGN_GUIDE.md` §8.2 (holo in one zone) |

Text on a circle needs a small SwiftUI helper (characters placed by angle), so both the Starburst and the Ring seal can share it.

## 5. Screens

| Frame | Screen | Notes |
|---|---|---|
| G1 | New goal | Title, deadline (value tiles), cadence and milestones (route bullets), badge picker (styles + "snap your own"), yellow rule card, "Start goal" |
| G2 | Goal (active) | **Option A, recommended:** the empty spot right of "D-13" holds a 30-day dot matrix (done / missed / today / deadline). **Option B:** the goal's badge sits there instead. Then bus-pole tiles (days · hours · min · %), milestones, the next-milestone black card, and "Check in today" |
| G3 | Goal complete | Dark reward screen: the badge "DONE!", earned date, milestone bullets, "Put on Lock Screen", "View Cabinet" |
| G4 | Cabinet | Badges / Snaps tabs, shelves by season, placements left, in-progress badges as dashed locked outlines, reuse rule card |
| G5 | Long-term calendar | The fruit-calendar layout: a top "poster" half (big goal badge + weekly mini-stickers stuck on it) and a bottom route-bullet month grid. Swipe through 12 monthly posters; "Year" shows all 12 |

The current Countdown screen (04) becomes G2. Its empty area gets the dot matrix (Option A).

## 6. Widgets beyond the Lock Screen (frame W)

| Surface | Concept | iOS API | Priority |
|---|---|---|---|
| Home · Small | D-day + the badge to earn; tap opens the goal | WidgetKit `.systemSmall` | **P1** (shares code with Lock Screen widgets) |
| Home · Medium | 30-day dot strip + **Check in** button, no need to open the app | `.systemMedium` + `Button(intent:)` (iOS 17) | **P1**: the strongest retention driver |
| Home · Large | Month poster: route-bullet calendar | `.systemLarge` | P2 |
| StandBy | Huge countdown + today's sticker while charging | Small widget rendered in StandBy (iOS 17) with `.containerBackground` | P2 (nearly free once Small exists) |
| Control Center / Action button | "Snap now" opens Quick Camera | `ControlWidget` (iOS 18) | P2 (iOS 18+ only, optional) |
| Interactive Lock Screen | Check-in tap on the circular widget | Existing accessory + intent | P1 (already have `ToggleTodoIntent` pattern) |
| Apple Watch (later) | D-day complication + check-in | WidgetKit on watchOS | Post-beta |

Widgets read `WidgetSnapshot`, which needs `goals: [GoalSnapshot]` (id, title, deadline, progress, today's check-in state, badge style) and a `CheckInIntent`.

## 7. Schedule impact (T-0 = Jan 31, 2027, about 10 h/week)

The Goals + Cabinet core adds roughly **12–16 h**. That fits if it replaces the work already planned for Countdown, and if the rest stays scoped:

| Milestone | Change |
|---|---|
| T-46 (Dec 16): widgets + countdown | Build it as a **Goal** (model + G1/G2 + check-in), and Home Small + Medium widgets instead of only the Lock Screen ring |
| T-39 (Dec 23): sticker pipeline | Add Starburst, Ring seal and Route bullet badges (code shapes only, cheap) |
| T-28 (Jan 3): Daily Snap loop | Add G3 reward + the Cabinet (Badges tab) |
| T-21 (Jan 10) | MTA token migration (grid 4/30/15, Helvetica Neue, New Blue) across screens |
| **Post-beta** | G5 calendar posters, Fruit label and Mono die-cut styles, Holographic stickers with tilt, StandBy/Control/Watch |

**Cut order if time slips:** Large widget → reuse charges (fall back to Option A unlimited) → Ring seal style.
