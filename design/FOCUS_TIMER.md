# Focus timer: research, honest scope and samples

**Figma:** page "v0.6 Focus timer". Samples A, B, C and C2 are set screens, with a StandBy, night and timer-only row below; F is the blocked-app shield. (D Tuner and E StandBy were removed on 2026-11-16.)
**Rules:** `MTA_DESIGN_GUIDE.md` §11 (Dieter Rams test and the knob haptics rule).

## 1. The job (Rams #2)

Help someone focus for a short block (15–60 min).
1. Turn a knob to set the time.
2. Start.
3. The phone becomes a calm desk clock, and the distracting apps they chose are paused until the time is up.

## 2. What iOS honestly allows (Rams #6)

| Want | Possible? | How |
|---|---|---|
| Timer visible while locked | ✅ | **Live Activity** on the Lock Screen and Dynamic Island. |
| "StandBy mode" | ✅ *when the phone is charging on its side and locked* | The Live Activity shows in StandBy, and tapping it fills the screen with its Lock Screen layout. **An app can't turn StandBy on by itself.** |
| Desk-clock screen inside the app | ✅ | Landscape full-screen face with the screen kept awake (`isIdleTimerDisabled`) while the app is open. |
| Block distracting apps | ✅ *apps the user picks* | Screen Time API (iOS 16+). Individual `FamilyControls` authorization → the user picks apps in `FamilyActivityPicker` → `ManagedSettingsStore.shield` for the session (a `DeviceActivity` schedule ends it on time, even if Seukku is closed). We design a custom **shield** (F) with two buttons. |
| "Lock the whole phone" | ❌ | No public API can stop someone using their phone. Calls, Settings and anything not picked stay usable, and the shield can be ended early. Copy must say **"blocks the apps you choose"**, never "locks your phone". |
| Knob with haptics | ✅ | SwiftUI `.sensoryFeedback(.selection, trigger: minute)` for ticks, `.impact(weight: .medium)` every 5 minutes, and a rigid stop at the limits (Core Haptics for the end stop). |

**Limits to design around:**
- A shield set can't list more than 50 app tokens; use categories for anything larger.
- Seukku itself can't be shielded.
- If the user revokes Screen Time access while the app is in the background, the app isn't told. Check access again on every launch.

## 3. Design research (references)

- **Visual timer with a shrinking red disc** (classic classroom and ADHD tool). Remaining time is a shape you read at a glance, with no maths. The red is chosen to be visible, and turning the dial works as a small "commit" ritual. Most effectiveness claims come from the maker, so we use it for **legibility**, not as a medical promise. → Sample **A**.
- **Square analog alarm clocks** (Rams-era Braun). A coloured square body, a recessed round face, thin hands, one accent. → Sample **B**.
- **Segment / VFD desk clocks.** Big green numerals on black are calm at night and work for StandBy. → Sample **C**, and the StandBy alt face.
- **Smart-home hub tiles.** A clock on one side, big status tiles on the other: a good layout for landscape StandBy. → the StandBy row (§9).

All samples copy *behaviour and proportion*, never a brand's logo or exact product (Rams #7, rulebook §11).

## 4. The samples

| | Name | Set screen | Strength | Risk |
|---|---|---|---|---|
| **A** | **Disc** | White dial with 60 ticks, a red disc for the minutes set, a cream knob in the centre with a pointer | Most self-explanatory (Rams #4). Reads from across a desk. | Familiar look; needs our own type and ticks to feel like Seukku |
| B | Square clock | Orange square body, recessed face, white "minutes left" hand, dark sector | Warm, object-like, good as a widget | Two ideas at once (hands and sector); less precise |
| C | Segment | Black device with green 7-segment "25:00", big orange knob on a 270° scale | Best at night / in StandBy; the knob is huge and easy to turn | The digits say "clock", not "time left" |

Every set screen shares the same bottom: 15 / 25 / 45 / 60 presets (one column each), a "Block apps" row (shows the picked apps and has a toggle) and a New Blue "Start focus" button.

**Recommendation:**
- **Ship A** for the set screen and the running face.
- Use **C's segment face** as the dark StandBy / night option.
- Drop B. It's charming but makes you read two things at once (Rams #10).

## 5. Flow

1. Home or Studio → **Focus** → set the knob or tap a preset → (first time only) pick the apps to block → **Start**.
2. Start does three things:
   - Starts the Live Activity.
   - Applies the shield through a `DeviceActivity` schedule (start = now, end = now + minutes).
   - Shows the landscape StandBy face (§9) if the phone is turned on its side.
3. When the user opens a blocked app, they see shield **F**, "Focusing · Instagram is paused for 18 more minutes", with **Back to focus** or **End focus early** (asks once more).
4. At the end: a success haptic, the shield lifts, and a small **focus stamp** sticker drops into the Sticker Book. A streak of sessions counts toward Goals.
5. Ending early shows no guilt copy (rulebook N0). It says "Stopped at 12 min. Nice start."

## 6. Knob spec (rulebook §11.1)

| Setting | Value |
|---|---|
| Range and step | 1–60 min (Pro: 120), 1-minute steps |
| Turn | One full turn = 60 min |
| Haptics | Selection tick each minute, medium impact every 5, rigid stop at the ends |
| Drag | The knob follows the finger angle around its centre. There's no momentum past the end stop. |
| Accessibility | VoiceOver adjustable action ±1 min (swipe up/down) and ±5 with the rotor. Dynamic Type for the big number. |

## Sources

- [Time Timer: how it helps students with ADHD](https://www.timetimer.com/blogs/news/how-time-timer-helps-students-with-adhd)
- [Time Timer: timers as lifelines for adults with ADHD](https://www.timetimer.com/blogs/news/timers-as-lifelines-how-adults-with-adhd-use-them-to-thrive-at-work-and-home)
- [Time Timer review (Neurospicy Nom Noms)](https://neurospicynomnoms.beehiiv.com/p/time-timer-review)
- [WWDC22: What's new in Screen Time API](https://developer.apple.com/videos/play/wwdc2022/110336/)
- [Forum: ManagedSettingsStore 50-token limit](https://developer.apple.com/forums/thread/733361)
- [Forum: an app can't shield itself](https://developer.apple.com/forums/thread/783310)
- [Forum: revocation isn't observable in background](https://developer.apple.com/forums/thread/820796)
- [HIG: Live Activities (StandBy minimal presentation)](https://developer.apple.com/design/human-interface-guidelines/live-activities)
- [ActivityKit: displaying live data (StandBy expands to full screen)](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)
- [WWDC23: Bring widgets to new places (StandBy)](https://developer.apple.com/videos/play/wwdc2023/10194)
- [SwiftUI SensoryFeedback](https://developer.apple.com/documentation/swiftui/sensoryfeedback)
- [Use Your Loaf: SwiftUI sensory feedback](https://useyourloaf.com/blog/swiftui-sensory-feedback/)

## 7. Dial construction grid (sample A)

Figma frame: "A-grid · Dial construction" (shown at 2×). Preview: `previews/v0.6-focus-A-dial-grid.png`.

All values are radii from one centre: x = 201, y = 332 on the 402-wide screen.

| Ring | Radius | Notes |
|---|---|---|
| Face | 181 | 362 wide. It's the screen's one hero object, so it may reach 20 pt from the edge, always centred. |
| Ticks | 173 → 161 (major), 173 → 167 (minor) | 60 ticks, 6° apart. |
| Number centres | 145 | 13 pt Medium, every 5 min. |
| Number clear line | 134 | Nothing red crosses it. |
| Red disc | 129 | About 5 pt short of the nearest number box. |
| Lip | 59 → 0 (6°), 13 × 4, 7 pt fillet | Left edge on the 59 radial, 4 deep (r129 → r125), then a 7 pt sweep into the straight 0 edge. |
| Knob | 39 | 78 wide, same centre. |

**Rules:**
- The disc runs clockwise from the 0 radial.
- Only the disc and the knob pointer move; ticks and numbers are fixed.

## 8. Updates: sample B face and sample C2 control panels

**B · Square clock face.** We tried a seconds sub-dial at 6 o'clock and an hour window at 3, then **reverted on 2026-11-15: too much for a focus timer** (Rams #10). B keeps one white minutes-left hand over the dark sector, a thin seconds hand and the FOCUS label.

**C2 · Segment + control panels** (frame "C2 · Segment + control panels"). It keeps C's green segment display and adds two hardware-style panels in light grey:

| Control | Where | What it does |
|---|---|---|
| **Mode slide** | Panel 1, left | 3 detents: **BRIGHT · TIME · COLOR**. It picks what the knob changes. A medium haptic at each detent. |
| **0 → 1 knob** | Panel 1, right | 270° travel from 0 to 1. TIME: 0 → 60 min (1 tick per min, firmer every 5). BRIGHT: display 0 → 100%. COLOR: the segment colour moves through green, white, orange and red (MTA palette); it snaps to each one with a firm tick. |
| **MIN +1** | Panel 2 | Adds 1 minute. Hold to repeat. |
| **HOUR +1** | Panel 2 | Adds 1 hour, up to 2 h. Hold to repeat. |

**Rams check (#10):** C2 has the most parts. The mode slide makes the knob do three jobs instead of adding three knobs. If testing shows people never touch BRIGHT or COLOR, drop the slide and keep C.

## 9. StandBy views for every style

There's one landscape view (874 × 402, black) per style, in the row "… — StandBy" below the dial grid. Preview: `previews/v0.6-focus-standby-all.png`.

| Style | StandBy layout |
|---|---|
| **A · Disc** | Dark dial with the red disc on the left; "18:42 left · ends 10:07" and two tiles (apps blocked, sessions today) on the right. |
| **B · Square clock** | The orange square clock is the only colour on the left; the same time and tiles on the right. |
| **C · Segment** | The whole screen is the display: green 7-segment "18:42", with a small FOCUS label and an info line. |
| **C2 · Segment night** | Same layout, dimmed to 30% and red, set with C2's mode slide + knob (BRIGHT, COLOR). iOS also tints StandBy red at night. |

All of these are the Live Activity's Lock Screen layout, which StandBy scales to full screen when the phone charges on its side.


## 10. Night mode StandBy (red only)

Two night faces in their own row below the StandBy views, inspired by red night-mode watch faces (behaviour and proportion only; no brand faces copied). Preview: `previews/v0.6-focus-standby-night.png`.

| Frame | Layout |
|---|---|
| **N1 · Night dial** | Left: a bezel dial (240 fine ticks, numbers every 5 min) with a thick red arc for the time left (0 → 18:42) and one hand to its end. Right: "18:42" (Inter Bold 88), "left · ends 10:07", two gauges (apps paused, sessions today) and a dotted 9:42 → 10:07 track with a dot at now. |
| **N2 · Night edge** | 125 ticks run around the screen edge, one per 12 s of the 25-min session. They start at 12 o'clock and go clockwise, and each tick dims as its time passes. The centre holds "18:42", a gauge in each top corner, and the same dotted track. |

**Rules:**
- One colour: MTA red (`#FF0000`) on black. Dim parts are the same red at 16–45% opacity; there is no white or second colour, so the face stays dark-adapted.
- Fonts are unchanged: Inter Bold for the numbers, Inter Semi Bold/Medium for labels.
- Use these when StandBy switches to its night tint, or when C2's COLOR is set to red.

## 11. Timer-only screens (running, not StandBy)

A portrait screen per style that shows only the timer: no title, presets, Block apps row or Start button. Only the status bar stays. Frames "A · Timer only", "B · Timer only" and "C · Timer only" sit in the row at y = 3100. Preview: `previews/v0.6-focus-timer-only.png`.

- The timer object is copied unchanged from its set screen (same fonts, sizes and colours) and centred on the screen: x = 201, y = 437.
- A: the 362 dial with the red disc and knob. B: the orange square clock (342). C: the segment display (342 × 200).
- C2 has no separate timer-only screen. With its control panels removed it's the same as C.

## 12. Built: Phase 1 (2026-11-16)

Connected to the app through the same pieces the countdown uses:

| Piece | Where |
|---|---|
| Session model, dial maths, haptic ticks | `SeukkuKit/Focus.swift` (tests in `FocusTests.swift`) |
| Live Activity attributes | `SeukkuKit/FocusActivity.swift` |
| Start / end intents, `FocusController` (session file, Live Activity, "Focus done" alert) | `Shared/Intents.swift` |
| Lock Screen banner (also used by StandBy) | `Shared/FocusViews.swift` → `FocusBannerView` |
| Lock Screen widget (tap to start 25 min; shows time left while running), Live Activity + Dynamic Island | `SeukkuWidgets/SeukkuWidgets.swift` |
| Set screen (disc dial A with knob haptics and presets), timer-only screen, done screen with the focus stamp | `Seukku/Features/Focus/FocusView.swift` |
| Entry points | Home "Focus" card, `seukku://focus`, the "Focus done" notification, `-screen focus` |

**Turning the knob while it runs** (added 2026-11-16):
- On the timer-only screen, turning the knob sets a new time left (1–60 min). It doesn't restart the block.
- The haptics follow §11.1 while a finger is on the knob, and the dial is silent while it just runs down.
- A real turn (more than 6 pt) is needed, so a tap can't change the time; a tap still shows the controls.
- When the finger lifts, the new end time is saved, and the "Focus done" alert and the Live Activity are updated.

**Faces B and C** (added 2026-11-16): the set screen has a Disc / Clock / Segment picker (chips under the title).
- The picked face is remembered in the App Group, and the Lock Screen widget starts with it too.
- **B · Clock:** the orange square body. A white hand and a darker sector show the minutes left, and a thin hand sweeps the seconds. You turn it around the face.
- **C · Segment** is built as **C2** (updated 2026-11-16).
  - The set screen has the display and two panels:
    - The mode slide (BRIGHT · TIME · COLOR) picks what the green 0 → 1 knob sets.
    - MIN +1 and HOUR +1 add time. Hold to repeat. A block can be up to 2 h; the knobs still stop at 60.
  - The colour and brightness are kept in the App Group.
  - While a block runs there's **no knob**. The display is drawn sideways and fills the screen, as in the frame "C · Segment — StandBy".
    - It's turned to match how the phone is held (`Sideways` in `SegmentPanels.swift`).
    - The app itself stays portrait. Truly rotating it left Home laid out in landscape after the block.
  - Tap to show "End focus early", then tap it again within 5 s to end. A system dialog would appear in portrait across the sideways display.

**Set screen grid** (2026-11-16): the set screen uses the MTA grid (4 columns, 30 margins, 15 gutters).
- The close glyph and the chips start on the margin.
- The face is centred between the chips and the readout.
- The number takes columns 1–2 and the hint columns 3–4, centred on each other.
- Each preset fills one column.

**D · Ruler** (Figma "D · Ruler (sample)" and the component "Focus/Ruler band"). It's built as the fourth face, in `RulerFace.swift`.
- **The band:** black, 76 pt tall, with orange minute ticks 11.6 pt apart, fading toward both ends.
  - The numbers sit above the ticks with a 6 pt gap, and a fixed pointer sits below.
  - A taller tick marks every 5 minutes.
- **Set screen:** a big orange time and "MIN : SEC" above the band, the hint below it, then the presets. Everything sits on the centre axis.
  - Dragging left adds minutes (`FocusDial.minutes(rulerStart:dragX:pointsPerMinute:)`).
  - The haptics match the knobs: a tick each minute, a firmer one every 5, and a rigid stop at 1 and 60.
- **Running:** the band glides as the time runs down. A real swipe (more than 6 pt) sets a new time left.
- **Not built yet:** the compact version, with "Start focus" and the time inside the band, for a half-sheet.
- All three faces use the same knob rules (`KnobControl` in `FocusFaces.swift`), so the haptics and the "turn to change the time" behaviour match.

**Not in Phase 1:**
- Blocking apps (Screen Time); this needs Apple's Family Controls entitlement.
- The in-app landscape face (the app is portrait-only, so StandBy comes from the Live Activity).
- The grip lip on the dial.

## 13. Flows in Figma: user flow, wireflow, UI flow

These are on the "v0.6 Focus timer" page, below the timer-only row.

| Frame | What it shows | Preview |
|---|---|---|
| **FF1 · Focus user flow** | Five lanes (A start in the app, B start from the Lock Screen, C while it runs, D finish, E block apps in Phase 2) as steps and decisions. Black boxes happen outside the app. | `previews/v0.6-focus-FF1-user-flow.png` |
| **FF2 · Focus wireflow** | Low-fi grey wireframes in three rows (start → stamp, while it runs, outside the app), with the action on each arrow. | `previews/v0.6-focus-FF2-wireflow.png` |
| **FF3 · Focus UI flow** | The hi-fi screens end to end in four rows (pick a face, start and run, end early, finish and stamp). | `previews/v0.6-focus-FF3-ui-flow.png` |

FF3 also adds the hi-fi frames that were missing:
- The Lock Screen banner.
- The tap controls and the confirm sheet.
- Stopped.
- The "Focus done" alert.
- Done with the focus stamp.

Its set screens show the face picker, matching the app.

## 12. Focus v2: ruler first, swipe the look (built 2026-11-16)

| Where | What it does |
|---|---|
| Home → Focus timer | A **half-sheet** with the compact ruler band (Figma "D · Ruler band · compact"). Swipe to set, then press **Start focus**. The sheet closes and the timer screen opens. If a block is already running, the timer screen opens straight away. |
| Set screen | **Only the ruler** (D is the default way to set the time). The face chips and presets are gone. |
| Running | **Only the time.** The ruler face shows it at 120 pt (200 pt in landscape). |
| Swipe left/right | Changes the look: Ruler → Disc → Clock → Segment. It's saved as the default for next time, and the Lock Screen widget uses it too. |
| Tap | Shows the page dots, the **ruler** (swipe it to set a new time left) and **End focus early** (tap twice). They **hide again after 10 s**, counting from the last touch. |
| Turn the phone | Any look turns to landscape (drawn sideways; the app stays portrait, so Home is never affected). Segment fills the screen. |

Parked: C2's control panels (brightness and colour) are no longer on the set screen. The code is kept for the day/night mode below.

## 13. Ideas (not built)

### 13.1 Day / night mode

| | Day | Night |
|---|---|---|
| When | From sunrise, or when the system is in light mode | From sunset, or system dark mode. Optionally "always at night while charging", like StandBy |
| Background | Off White F5F5F5 | Pure black (OLED pixels off, less glow in a dark room) |
| Time colour | Orange FF6B00 (Ruler) / face colours | **Red only**, dimmed to about 30–40% (§10). Red keeps night vision and doesn't wake a sleeping roommate |
| Ruler | Orange ticks on black | Red ticks, and only the 5-minute ticks |
| Segment | Chosen colour | Red, with brightness capped. C2's BRIGHT and COLOR come back here as night settings |
| Motion | Smooth glide | No animation; the time changes once a minute (no seconds) to cut light flicker |

The rule: night mode never adds colour, it only takes it away. A small sun/moon toggle sits in the controls, set to Auto by default.

### 13.2 Hours and seconds on the ruler

- **Hours:** past 60 the ruler keeps going, but the spacing halves and the labels read **1h, 1h15, 1h30…** up to 2 h (the block limit). Pinching the band could switch between a minute scale (0–60) and an hour scale (0–2 h).
- **Seconds:** only for short timers (under 5 min, for example a breathing break). Long-press the band to switch to a fine scale with a tick every 5 s. Normal focus doesn't need seconds.
- **Time display:** stays "MM:SS" under 100 min and switches to "H:MM" above it (`SegmentClock` already does this).

### 13.3 Rewards: what counts as focusing, and which sticker

**We can't prove someone focused, so the reward is for showing up honestly, not for proof.** The rules keep gaming boring:

1. **A stamp needs a finished block.** Running the block to the end gives the stamp; ending early gives none, and no guilt copy either (N0).
2. **Minimum 10 minutes.** Shorter blocks still run, but give no sticker.
3. **Bigger blocks, bigger stamps, with a daily cap.** For example: 10–24 min = small stamp, 25–49 = standard, 50+ = big. At most 4 stamps a day, so a 2-hour "focus while asleep" earns the same as a real day.
4. **Leaving the app is OK.** You might be studying on paper. Optional honesty signals for a bonus, never a punishment:
   - Screen Time: the blocked apps weren't opened during the block (DeviceActivity can report this once blocking is built).
   - The phone stayed face-down or in StandBy (the Live Activity was the last thing on screen).
   - Changing the time left with the ruler midway is fine, but the stamp uses the time actually spent.
5. **Streaks are forgiving.** One skip day per week doesn't break a focus streak.

**Which sticker?** The best options:
- **Pick your reward before you start (recommended).** On the set screen or half-sheet, a small "Working for: ⭐" slot. The chosen sticker **develops like an instant photo** as the block runs (blank → outline → colour → holo rim at the end). Ending early leaves an "unfinished" sticker in the book, half-developed, kept as a memory rather than a penalty.
- **Goal-themed stamps.** Tie the stamp to the countdown: while "Final exam · Calculus" is the goal, stamps are exam-themed (A+, pencil, D-13 star). This is a natural link to the countdown and goals.
- **Collect-to-unlock.** Every 5 stamps unlocks a holo version (H4 foil rim is the default; §8.2 holo rules), and every 25 unlocks a rare sticker. That gives a reason to keep going without paying.
- **Artist reward packs (ties to the Shop).** Artists can offer "focus reward" packs where one sticker is unlocked per finished block. The artist gets exposure, and the user can buy the rest of the pack. The ads in the Shop could promote these.
- **Shareable proof.** Each focus stamp records the date and minutes (like the sticker pass), so a friend's Show can display "3 × 50 min this week" honestly.

To decide next: which of the sticker options to build first. The develop-as-you-focus sticker plus goal-themed stamps fits Seukku's 다꾸 identity best.

**Built 2026-11-16: develop-as-you-focus** (`SeukkuKit/FocusReward.swift`, tested in `FocusRewardTests`).
- "Working for" on the set screen and the half-sheet picks a star, heart, cloud or mug. The choice is kept for next time, and widget starts use it too.
- **Stages** (share of the block passed):
  - 0–25%: a dashed blank;
  - 25–50%: an outline;
  - 50–100%: the colour fills in;
  - done: full colour with the H4 holo foil rim.
- The running controls (tap) show the sticker and "NN% developed".
- **Rules** (`FocusReward.outcome`):
  - A finished block of 10 min or more gives the full holo sticker. There's a cap of 4 a day; after that, blocks still count but give no new sticker.
  - Ending early after 5 min or more keeps the sticker as far as it developed. Anything shorter gives nothing, with no guilt copy.
- The Sticker Book draws focus stickers at their stage (`CollectedSticker.developed`, `.holo`).
- **Not yet:** goal-themed stamps, collect-to-unlock, artist reward packs, and showing the developing sticker in the Live Activity.

**Fix 2026-11-16:** B's seconds hand now counts the seconds that have passed. It turns clockwise and steps one tick per second; before, it ran backwards and stopped between ticks.
