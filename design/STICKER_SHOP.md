# Sticker Shop

Built on 2026-11-16. People buy single stickers or packs from artists. Artists can run a banner ad, and later upload their own stickers, which Seukku reviews before they go on sale.

Figma, page "v0.5 MTA":
- **16 Sticker Shop:** search, the artist ad banner, Packs, Artists, and a "Sell them here" entry.
- **17 Artist page:** avatar, Follow, stats, and Packs/Stickers tabs.
- **18 Pack detail:** cover, artist link, stickers you can buy one at a time, and "Buy pack".
- **19 Sell your stickers:** three steps, your submissions with review status, and the rules.
- **Local components:** `Shop/Pack card` and `Shop/Sticker tile`.

## What works in this build

| Area | Status |
|---|---|
| Catalog | Sample artists, packs and ads (`ShopCatalog.sample`). There's no server yet. |
| Search | Matches artists, packs and stickers by name, handle, word and tag (Korean tags too). It ignores case and accents, and every word you type has to match. |
| Ad banner | A banner shows only during its dates, and only when the pack belongs to the artist running the ad. |
| Buying | **Test purchases only.** Nothing is charged, and what you own is saved on this phone. Bought stickers go to the Sticker Book. Singles you already own come off the pack price. |
| Follow | Saved on this phone. |
| Uploads | You make a submission from stickers in your Sticker Book: a name, the stickers, and a price. "Send for review" sets it to **In review**, but no review service exists yet, so it stays there. |

The code:
- `SeukkuKit/Shop.swift`: the model, plus tests in `ShopTests`.
- `Seukku/Features/Shop/ShopViews.swift`: the screens.
- `Seukku/Services/ShopPurchases.swift`: the payment stub.
- `AppModel`: `buy`, `toggleFollow` and `saveSubmission`.

## Rules (in `StickerSubmission`)

- A single sticker costs ₩500 or more, and a pack ₩1,500 or more. Either can also be free.
- A pack has 1–24 stickers.
- Statuses: Draft → In review → Approved, or Needs changes (fix it and send again), or Not accepted.
- Artists keep 70% of each sale. This is stated on screen 19, but nothing calculates payouts yet.

## Next steps

1. **Payments.** Create the products in App Store Connect; the product IDs are already the catalog IDs (`app.seukku.pack.*`, `app.seukku.sticker.*`). Swap `ShopPurchases.purchase` for StoreKit 2 `Product.purchase()`, and add Restore and `Transaction.updates`. A `.storekit` file lets you test locally first.
2. **Catalog server.** Fetch `ShopCatalog` as JSON (it's already `Codable`), with real sticker PNGs instead of `StickerArt`.
3. **Artist uploads and admin review.** Real PNG upload, a moderation queue (rights, quality, transparency), and reasons sent back as `needsChanges` or `rejected`.
4. **Ads.** Booking, payment, and reporting impressions and taps.
5. **Fonts.** Bundle Archivo Black. It's the locked sticker-display face, and the shop words fall back to system Black until it's added.
