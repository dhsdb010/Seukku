# Goals → focus plans → sticker packs (and 3D collectibles)

Started 2026-11-16. **Updated 2026-11-17:** the reward is a **sticker pack**, one sticker per planned block, instead of one sticker sliced into parts.
- **Figma:** page "v0.7 Goal · Plan · Parts". It builds on the existing goal screens (G1–G6, page "v0.3 MTA · Goals · Stickers"):
  - **G1+ · New goal:** adds the focus plan and the pack you'll earn.
  - **G2+ · Goal active:** the dot grid becomes the planned blocks, and the next-milestone card becomes the next block.
  - **P3 · Reminder:** the notification, and the locked planned block running.
  - **G6+ · Pack board:** the sticker board is the pack sheet. Earned stickers are shown, locked ones are ghosts with their number, and the newest pops out.
  - **P5:** how the sheet fills, block by block.
- **The pack sheet** is the Figma "Sticker kit" (v0.7 Make · Show · Swap). Its 12 stickers are `ShopCatalog.focusPacks[0]`, "Slow & Steady" by Hana Draws.
- **Model:** `SeukkuKit/FocusPlan.swift`, `FocusReward.swift` and `Collectible3D.swift`.
- **Tests:** `FocusPlanTests`, `Collectible3DTests`.
- **Not built yet:** the screens and the reminders (see §5).

## 1. The problem

A free focus block can be cut to 1 minute with the ruler, which would make the reward meaningless. Locking the ruler alone isn't enough, because people need to plan as well as run a timer. So the reward comes from **a plan you set up front**, not from whatever the timer says at the end.

## 2. Flow

1. **Set a goal (G1+).** Give it a title and pick "by when":
   - **This year, This month, This week, Today:** the deadline is the end of that period.
   - **D-day:** a date you pick (for example, an exam).
   - **By an hour:** a deadline later today.

   Then pick the sticker to collect.
2. **Get a plan (G1+).** Seukku suggests one, and you can change every part of it:

   | Horizon | Suggested plan |
   |---|---|
   | This year | Mon, Wed, Fri · 45 min · 7 PM |
   | This month | Weekdays · 1 h · 7 PM |
   | This week / D-day | Every day · 1 h · 7 PM ("1–2 h a day for 2 weeks" is 1 h or 2 × 1 h) |
   | Today | 2 × 50 min from the next full hour |
   | By an hour | 25-min blocks with 10-min breaks until the deadline |

3. **Be reminded (P3).** A notification comes 5 minutes before each planned block ("1 h block at 7:00 PM · sticker 5 of 12"). Tapping it starts that block.
4. **Run the block.** A planned block is **locked**: the ruler can make it longer but never shorter than the plan (`FocusSession.planned`, `minimumRemainingMinutes`).
5. **Collect the pack (G6+).** Each planned block run in full adds the pack's **next sticker** (in number order) to the Sticker Book. It pops onto the pack sheet in its own spot.
   - During a planned block, that next sticker is the one that develops on screen.
   - Seukku suggests the biggest focus pack the plan can complete (`PackProgress.suggestedPack`): 13 blocks → the 12-sticker pack. You can pick another.
   - Blocks after the pack is complete add holo copies (H4 foil rim), starting from sticker 1 again.
   - **Focus packs** are free and made by artists (`ShopCatalog.focusPacks`). They're a way for artists to be discovered, and the Shop links to their paid packs.

## 3. Rules (what counts)

We can't prove focus, so the rules make cheating pointless rather than impossible.

- **A sticker needs a planned block** that:
  - was started from the plan, from 15 min before its time up to 2 h after;
  - ran for its full length;
  - wasn't ended early.
  Free blocks never earn pack stickers. (`PackProgress.earnsSticker`)
- **Each block counts once** (stickers are keyed by the planned block's id).
- **Cutting any block short counts as ending early.** Every block, free blocks included, remembers the longest time it was set to (`committedMinutes`).
  - The sticker develops by time spent out of that time.
  - So setting a 25-min block to 1 min and letting it finish leaves an unfinished sticker, not a full one.
- The free-block rules still apply (§13.3 of `FOCUS_TIMER.md`): 10 min minimum, 4 full stickers a day.

## 4. 3D collectibles on the Lock Screen

**Can a 3D object go on the Lock Screen?** Yes, but only as a picture. Here's why:
- iOS gives apps no wallpaper API. Seukku's wallpaper is a flat image that the user's Shortcut sets.
- Widgets and Live Activities are static snapshots too, so a live, spinnable 3D model can't sit on the Lock Screen.
- What does work:
  - **In the app:** show the real 3D object (SceneKit or RealityKit). The user turns it to the pose they like and picks a finish.
  - **On the Lock Screen:** render that pose to a **transparent PNG** (`Collectible3D.render`) and place it like any sticker layer. It's lit like a real object, and it reads as a decoration over any wallpaper.
  - **Optional depth:** iOS can add depth and parallax to a photo wallpaper (Spatial scenes, iOS 26). The user has to set this in Photos; an app can't apply it.

**Proof (done):** an original stylised knight is extruded from a side profile, chamfered, and rendered with SceneKit in three finishes inspired by the references: chrome, matte black and porcelain.
- `design/samples/3d-knight-finishes.png`: the three finishes.
- `design/samples/3d-knight-lock-screen.png`: two knights placed on a Lock Screen-style wallpaper.

The proof is basic geometry. A real collectible needs a modelled `.usdz` asset with proper bevels and materials, plus a reflection map for chrome.

**How to earn them:** 3D collectibles are rarer than stickers. For example, finishing 3 plans unlocks one. Later they could also come from artist packs in the Shop.

## 5. Built 2026-11-17

- **Home (v0.9, 2026-11-24):** the calendar block replaced the TODAY list.
  - **This week:** a strip of days, each marked done, missed, today, planned or deadline. Tapping it, or "Month ›", opens the calendar.
  - **Today's agenda** (`AppModel.agenda(for:)`): the Daily Snap window, today's planned blocks (with Start when one can be started), "Focus · any time" when nothing is planned, and the deadline ahead.
  - Sticker Book, Friends and Shop sit below.
  - Home redraws every minute, so the D-count stays right when the day changes with the app open.
- **By when (G1 v2, 2026-11-24):** the horizon buttons were removed. A date card (left) opens a calendar; a time card (right) opens a time wheel with "Any time that day" (due by the end of that day). A red D-count sits next to the label, and the open card turns black.
  - The kind of plan now comes from how far away the deadline is (`GoalHorizon.inferred`):
    - later today, within 6 h → back-to-back 25-min blocks;
    - today → 2 × 50 min;
    - up to 2 weeks → every day;
    - up to 2 months → weekdays;
    - further → three days a week.
- **Calendar (G5 v2):** a slim black goal bar replaced the poster. Tap any day for its agenda: snap, blocks with their sticker number (done, missed or upcoming), and the deadline.
- **Home links:** the D-13 card opens **G1 · New goal**, the streak card opens **G5 · Calendar**, and the Sticker Book row opens **G6 · Pack board**. "All stickers" there leads to the old Sticker Book.
- **G1 (`GoalSetupView`):**
  - It starts from the countdown as a D-day goal; the horizon chips reset the deadline.
  - The suggested plan can be edited in `PlanEditor` (days, length, blocks a day, start time).
  - It suggests the biggest pack the plan can complete. "Start goal" saves everything to the App Group.
- **G6 (`PackBoardView`):**
  - Your Figma kit, drawn in SwiftUI (`KitSticker`) at the kit's positions (`SheetSpot.kit`).
  - Earned stickers sit in their spots, the rest are ghosts with their number, and the newest pops in with a NEW badge.
  - "Start block" is available from 15 minutes before a planned block.
- **G5 (`GoalCalendarView`):** marks each day done, missed, today, planned or deadline. With no goal, it shows Daily Snap days. Swipe or tap the arrows to change month.
- **Reminders and rewards:**
  - A reminder fires 5 minutes before each of the next 20 blocks. It opens `seukku://focus?block=<id>`, which starts that block locked.
  - A planned block finished in full adds the pack's next sticker (`AppModel.awardPackSticker`).

## 6. Next steps (to build)

1. Save goals, plans and pack progress in the App Group (like the focus session), and show them on Home under TODAY ("G" route bullet).
2. Build G1+, G2+, P3 and G6+ in SwiftUI, starting from Home → "+ New goal" (it's "Edit countdown" today).
3. Reminders: schedule local notifications for the next blocks, refilling up to iOS's limit of 64 like the Daily Snap scheduler. The notification's action starts that planned block (`AppModel.startFocus(planned:)` already exists).
4. Add the next pack sticker when a planned block finishes (`PackProgress.earnsSticker` / `add`), with the pop-in on the pack sheet.
   - The real pack art needs a sheet layout: a position and rotation for each sticker, exported from the Figma kit.
5. 3D: an in-app viewer for turning the object, a "Place on Lock Screen" button that renders and adds the layer, and the unlock rule.
