# Seukku: concept, targets and strategy

Written 2026-11-16. Covers the concept, the target users, market research, and how three new features fit: posting, friend sharing and the sticker editing zone.

## 1. The concept, reconsidered

**Before:** Seukku grew into a lot of features: Lock Screen 다꾸, Daily Snap stickers, countdowns, goals and the focus timer. Each one is good on its own, but together they don't say what Seukku *is*.

**One sentence:**

> **Seukku turns your day into stickers, lets you wear them on your Lock Screen, and swap them only with close friends.**

The four things the app does follow the life of a sticker:

| Stage | What happens | Features |
|---|---|---|
| **Make** | A real thing from your day becomes a sticker | Camera / photo → **editing zone** (new), Daily Snap |
| **Earn** | Doing things you care about gives you stickers you can't buy | Focus stamp, goal badges, countdown D-day sticker |
| **Wear** | Stickers go on the screen you see 100× a day | Studio, Lock Screen, widgets; wear shows how loved a sticker is |
| **Swap** | Close friends give each other copies, face to face or by invite | **Friend sharing / tap to give** (new), **Show page** (new) |

**Implications:**
- The countdown, goals and focus timer stay, but as *sticker sources*, not separate products. Each one ends in a sticker.
- The Lock Screen is the stage; the Sticker Book is the collection.
- Social stays small and private (close friends), never a public feed.

## 2. Who it's for

| | Primary | Secondary |
|---|---|---|
| **Who** | Korean students and young adults, about 15–24, who already do 다꾸 / 폰꾸 / 스꾸 | Gen Z / Gen Alpha iPhone users abroad who use friend-photo widgets (Locket-style) |
| **Why now** | 꾸미기 has spread from diaries to phones, bags and keyrings ("별다꾸"); 2025's "토핑경제" trend is about personalising what you own | Friends-only, low-pressure sharing apps are growing while public feeds tire people out |
| **Job** | "Make my phone feel like mine, and show it to my friends" | "Stay close to a few friends without performing for everyone" |
| **Moments** | Exam season (countdown + focus), new semester, a friend's birthday, a trip | Daily glance at the Lock Screen, hanging out in person |

**Safety by design:** Locket says nearly half its US users are 13–17. Seukku will draw a similarly young crowd, so:
- There's no public profile, search or follower count.
- Friends are added only by invite link, QR or tapping phones.
- Photos never leave the phone unless the user sends a sticker. The cutout stays on-device (IMAGE_TO_STICKER.md).

## 3. Market research

### 3.1 Signals

- **꾸미기 culture is broadening.** Korean press describes it spreading from 다꾸 to 스꾸, 폰꾸, 데꾸 and 폴꾸, and since 2024 to "별다꾸" (bags, shoes, tumblers). 29CM reported keyring sales up 178% year on year (Oct 2024 – Jan 2025). Digital stationery on tablets is growing too. I found no reliable 2025 figure for the size of the 다꾸 market itself. The often-quoted "100억" comes from a 2020 headline.
- **Lock Screen customisers make money, but they're commodities.** Widgetsmith is estimated at roughly $200–250K a month, mostly from ads. WidgetClub (KR) claims 7M+ downloads. Theme apps like iFancy and Themify compete on templates and wallpapers. They're all one-player tools: none has friends, making or collecting.
- **Friends-only apps are the growth story.** Locket reports 90M+ downloads and about 9M daily users, and says it's profitable with 14 people. Retro reached about 1M users with 45.7% using it daily, grew through "invite 5 friends → 1 year Premium", and has no ads. BeReal turned to ads in 2025, and commentators say compromising its identity hurt it.
- **Collecting and trading stickers appeals to Gen Z.** Physical sticker and pin "flex" is popular because it's cheap and visible. Digital collectibles (Quidd, VeVe Stickerverse on Telegram) exist, but they're licensed or crypto-based, not made by the user. Football-album apps prove that "find a friend to swap with nearby" works.
- **Tapping phones together is available to us.** Since iOS 17, apps that adopt SharePlay (GroupActivities) can start a session when two iPhones are brought together, the same gesture as NameDrop. Both people need the app installed. There's no public API for "NameDrop for any data", so a QR / invite link is needed for anyone who doesn't have the app yet.

### 3.2 Competitor map

| | Make your own stickers | Lock Screen | Friends | Collect / swap | Utility (focus, D-day) |
|---|---|---|---|---|---|
| Widgetsmith, WidgetClub, iFancy | – | ✅ | – | – | some widgets |
| Locket, Retro | – | widget (Locket) | ✅ | – | – |
| iOS Messages Live Stickers | ✅ (cutout) | – | via chat | – | – |
| Quidd / VeVe Stickerverse | – (licensed) | – | some | ✅ | – |
| Focus timers (Forest etc.) | – | Live Activity | some | trees, not stickers | ✅ |
| **Seukku** | ✅ on-device | ✅ | ✅ close friends | ✅ wear + swap | ✅, ends in a sticker |

**The gap:** nobody joins *making* and *wearing* to *swapping with real friends*. Theme apps are lonely, friend apps don't let you make or decorate anything, and sticker collectibles are someone else's IP.

## 4. Strategy

### 4.1 Positioning
- **KR:** "내 하루로 만든 스티커로 폰꾸하고, 찐친이랑만 바꿔 붙이는 앱" ("Decorate your phone with stickers made from your day, and swap them only with your real friends").
- **Global:** "Stickers from your day, on your Lock Screen, swapped with your closest friends."

### 4.2 Growth loops
1. **Swap loop:** to swap you need a friend, so inviting is the feature, not a nag. Sending your *first* sticker unlocks after one friend joins. A sticker that arrives says "from Mina", which brings people back to the app.
2. **Tap loop:** at school or a café, two friends hold their phones together to give a sticker. That's a visible, physical moment people talk about, like trading physical stickers.
3. **Show loop:** the Show page exports a 9:16 story card of your Lock Screen with "made with Seukku". Instagram Stories is where 폰꾸 is shown off today.
4. **Season loop:** exam countdowns and focus stamps peak twice a year. Limited holo finishes (H2–H4) arrive in those seasons.

### 4.3 Money
- **Free:** making, the editing zone, wear, the Lock Screen, close friends (up to 20) and the focus timer.
- **Seukku+ subscription:** holo finishes, unlimited Sticker Book, all focus faces, premium templates and laminate.
- **Referral instead of ads:** invite 3 friends who join to get a holo pack, or 10 for a year of Seukku+ (the Retro playbook).
- **No ads.** The audience is young, and trust is the product (the BeReal lesson).

### 4.4 What to measure

| KPI | Target for beta |
|---|---|
| Users with ≥1 friend by day 7 | 40% |
| Stickers made per weekly active user | ≥3 |
| Lock Screen applies per week | ≥1 |
| Invite → install conversion | 25% |
| D30 retention | 20% |

### 4.5 Risks
- **The empty-friend problem** (Retro): the app must be fun alone first. Making, wearing and earning all work solo, and swapping is the bonus.
- **Tap-to-give needs both phones on iOS 17+ with the app.** The fallback is a QR or invite link that opens an App Clip (a small version of the app that runs without installing).
- **Safety for under-16s:** no public discovery, a block and report button on every friend, and stickers can be revoked by their maker.
- **Commodity theme apps copying the Lock Screen part:** Seukku's moat is the friend graph and the user-made collection, not templates.

## 5. The three new features (designed in Figma, page "v0.7 Make · Show · Swap")

| Feature | Screens | Notes |
|---|---|---|
| **Editing zone** (before the sticker is created) | E1 Capture (Camera / Photos), E2 Edit zone (cutout, shape, border, finish, text, adjust), E3 Border & finish sheet | One screen between the photo and the sticker. Every tool can be undone. Holo finishes are locked until earned. |
| **Show page** | P1 Show composer, P2 Friends' gallery, P3 Story card export | Friends only. Reactions are stickers, with no like counts. Export makes a 9:16 card. |
| **Swap with friends** | S1 Friends & invite, S2 Sticker pass (Wallet-style), S3 Hold near a friend, S4 Received | Sending unlocks after the first friend joins. Tap uses SharePlay proximity, with QR / link as the fallback. A gift is a copy marked "from …", and it counts toward wear. |

Previews: `previews/v0.7-make-editing-zone.png`, `previews/v0.7-show-page.png`, `previews/v0.7-swap-friends.png`.

**Built in the app (2026-11-16):**
- **Editing zone:** E1–E3.
- **Show page:**
  - **P1:** composer that saves a picture of your current Lock Screen.
  - **P2:** Friends gallery, with sticker reactions and no counts. It shows an invite card when you have no friends.
  - **P3:** a 1080 × 1920 story card shared through the system share sheet.
- **Tap to give, like NameDrop:**
  - **Screens:** Sticker Book → sticker pass (S2) → hold near (S3, the two phones meet top to top) → received (S4, with a "from …" stamp).
  - **Connection:** the phones find each other with MultipeerConnectivity (encrypted, local Wi-Fi or Bluetooth).
  - **Touch:** the distance comes from Nearby Interaction (UWB, iPhone 11 or later). A touch is three readings in a row of 12 cm or less. Phones without UWB get a "Give to …" button.
  - **Tested between two Simulators:** a gift was sent and received. The UWB touch itself needs two real iPhones.

- **Close friends with invite links:**
  - **Identity:** each phone gets a 6-character friend code and a name.
  - **Joining:** "Share invite link" sends `seukku://invite?c=CODE&n=Name`. "Show my QR" shows the same link as a QR code, which the iPhone Camera opens. "Or hold your iPhones together" swaps friend cards face to face.
  - **Opening a link:** it adds the friend and offers "Send them your link" so they can add you back.
  - **Rules:** up to 20 friends, remove or block, and blocked people can't be re-added. Invite rewards show progress (3 → holo pack, 10 → a year of Seukku+).
  - **Tested in the Simulator:** opening a link, the friend list and the QR code. Adding friends face to face wasn't tried.

**Still to build:**
- Invite links use the `seukku://` scheme, which only opens when Seukku is installed. A web link (Universal Link) needs a domain.
- Shows and gifts only travel phone to phone for now. A real friend graph (CloudKit shared zones and invite links) is next.
- An App Clip for the QR fallback.

**Earlier note:** the remaining items below were designs only when this was written.
- The editing zone can reuse `StickerCutoutService` and the shape fallback.
- Show and Swap need an account-free friend graph, for example CloudKit shared zones plus an invite link, and an App Clip for the QR fallback.

## Sources

- [Locket: 90M installs, profitable (Social Samosa)](https://www.socialsamosa.com/news-2/locket-91-mn-installs-10622388)
- [Locket celebrity feature, teen share (TechCrunch, Aug 2025)](https://techcrunch.com/2025/08/06/photo-sharing-app-locket-is-banking-on-a-new-celebrity-focused-feature-to-fuel-its-growth)
- [Locket and Gen Alpha (TechCrunch, Nov 2025)](https://techcrunch.com/2025/11/03/lockets-social-app-is-picking-up-steam-with-gen-alpha)
- [Locket estimates (AppGoblin)](https://appgoblin.info/apps/1600525061)
- [Retro: how it works and grew (viral.app)](https://viral.app/blog/insights/retro-app)
- [Friends-only apps and posting fatigue (TechNews)](https://technews.tw/2026/04/19/social-posting-fatigue-drives-rise-of-three-real-friends-apps/)
- [BeReal comeback strategy (Marketing Brew)](https://www.marketingbrew.com/stories/2025/07/16/bereal-comeback-strategy)
- [Widgetsmith estimates (AppTail)](https://apptail.io/app/widgetsmith-dXv/south-korea)
- [iOS 16 widgets top the App Store (Appfigures)](https://appfigures.com/resources/insights/20220916?f=1)
- [WidgetClub on the KR App Store](https://apps.apple.com/kr/app/widgetclub-%EC%9C%84%EC%A0%AF-%EB%B0%B0%EA%B2%BD%ED%99%94%EB%A9%B4-%EC%95%84%EC%9D%B4%EC%BD%98-%ED%85%8C%EB%A7%88-%EA%BE%B8%EB%AF%B8%EA%B8%B0/id1580284904)
- [꾸미기 열풍 (아시아경제, 2020)](https://view.asiae.co.kr/article/2020063007535901632)
- [별다꾸와 디지털 문구 (헤럴드경제, 2024)](https://heraldk.com/2024/08/29/%ec%82%b4-%ea%b8%b8%ec%9d%80-%ea%be%b8%eb%af%b8%ea%b8%b0-%e2%80%98%eb%b3%84%eb%8b%a4%ea%be%b8%e2%80%99-%ec%a7%80%ea%b0%91-%ec%97%b4%ea%b3%a0-%e2%80%98%eb%94%94%ec%a7%80%ed%84%b8%eb%ac%b8%ea%b5%ac/)
- [Topping economy (Asia Economy, 2025)](https://www.asiae.co.kr/en/article/2025050214513447589)
- [Gen Z sticker and pin flex (Licensing Radar)](https://thelicensingradar.beehiiv.com/p/pocket-pride-why-gen-z-is-trading-jerseys-for-drops-pins-and-sticker-flex)
- [VeVe Stickerverse](https://www.veve.me/blog/veve/updates/welcome-to-stickerverse/)
- [WWDC23: SharePlay and bringing devices together](https://developer.apple.com/videos/play/wwdc2023/10239/)
- [iOS 17 AirDrop, NameDrop and proximity sharing (MacRumors)](https://www.macrumors.com/guide/ios-17-airdrop)
