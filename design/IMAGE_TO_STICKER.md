# Image → sticker: research and direction

This is the research for Seukku's photo-to-sticker pipeline: the Daily Snap and "make a sticker from a photo".
Status: **decided on 2026-11-15. The beta uses on-device Vision** (§5). Server and AI options wait until after the beta.

**Built so far (2026-11-15):** `StickerCutoutService` does steps 2, 3, 5 and 6 of §3: subject pick (tap point, else the biggest), person and document modes, the shape fallback, matte clean-up, and the smooth die-cut fitted to the grid. The Snap result screen shows how the sticker was made and has Circle, Stamp and Ticket chips for the fallback. **Still to build:** the tap-to-pick UI on the photo, the refine brush (step 4), and the finishes (step 7). It also hasn't been tested on a real iPhone yet.

**Editing zone (built 2026-11-16, Figma v0.7 E1–E3):** Daily Snap now goes Camera / Photos → edit zone → result.
- The cutout is split in two. `StickerCutoutService.source(from:)` is the slow Vision step and returns the lifted subject. `StickerStyler.render(_:style:)` is fast and adds the border width and colour, smooth edge, finish (Plain, Mono, Puffy; holo locked), words, rotation and size, all fitted to the sticker grid.
- In the edit zone, Cutout (Auto, Object, Person, Paper) and Shape (Cutout, Circle, Stamp, Ticket) re-run the cutout. Every other tool only re-styles. Every change can be undone and redone.
- Tested in the Simulator with a library photo: Vision fell back to a circle crop there, which is expected.

## 1. How others do it (use cases and references)

| Product | What it does | What to learn |
|---|---|---|
| **iOS Messages Live Stickers** (iOS 17+) | Long-press a subject → **Add Sticker**. The effects are **Outline** (white border), **Comic** (drawn look), **Puffy** (3D plastic) and **Shiny** (holographic). Live Photos become animated stickers. | Users already know this gesture and these finishes. Reviewers say the Shiny effect makes many pictures hard to see, which supports our "holo in one zone" rule. |
| **Instagram Cutouts** (2024) | From the sticker tray, pick a photo or video and the main subject is cut out automatically. You can also cut out other people's posts if their owner allows it. | Cutouts from video and a consent setting for other people's content. |
| **WhatsApp sticker maker** (iOS) | "Create sticker" lets you use a photo or **generate with AI**. | AI generation is offered as a separate path, next to the photo cutout. |
| **Samsung Gallery** | Auto-clips the subject. A lasso works around it for parts that aren't the main subject, such as text or a second person. One UI 7 adds Drawing Assist, which makes stickers from sketches. | Automatic cutout isn't enough on its own: people need a **manual fallback**. |
| **Pinterest Shuffles** | Snap or pick a photo, the subject becomes a cutout, and each cutout is a layer with borders, filters and animation. | The closest match to a 다꾸 collage. Cutouts behave like normal layers. |
| **ChatGPT sticker maker** | Makes a sticker pack from a photo or a text prompt and exports it to WhatsApp or iMessage. | Generative stylising is becoming normal, but it runs on a server. |

## 2. Technical options

| Option | Quality | Cost and privacy | Fit |
|---|---|---|---|
| **Vision `VNGenerateForegroundInstanceMaskRequest`** (iOS 17+) | Good, and works on any kind of subject. Returns a soft mask per object instance, so the user can tap to pick one. | Free, on-device, offline. | ✅ **Beta default.** It's already used in `StickerCutoutService`. |
| **VisionKit `ImageAnalysisInteraction`** | Same quality, with the system long-press UI. | On-device, but runs in a separate process, so images are size-limited and we have less control. | Optional, for "lift from any photo" in the photo picker. |
| **`VNGeneratePersonSegmentationRequest`** | Better hair and edges for people. | On-device. | Use it when the main subject is a person. |
| **`VNDetectDocumentSegmentationRequest`** | Flat items: tickets, receipts, notes, labels | On-device. | Use for "paper" stickers. Subject-lift often misses flat items. |
| **BiRefNet** (server) | Best edges on hair and fur in published comparisons | Server GPU, and the photo leaves the phone | After the beta, as an opt-in "HD cutout" only. |
| **SAM 2** | Interactive (tap or box), strong for video | Heavy, and it has a Meta-specific licence | Not needed: Vision instances already cover the tap-to-pick case. |
| **rembg / U²-Net** | OK; softer on hair | Easy to run on a server or in Core ML | Possible small Core ML refine model, if measured to help. |
| **Generative stylise** (AI "illustrate") | Can be charming, but changes the photo | Server, costs per image, privacy questions | After the beta, opt-in, clearly labelled as AI. |

**A known gap:** Vision treats a hand and the object it holds as one subject. The Snap prompt says "set it down", and hand-pose detection can subtract the hand if needed.

## 3. Recommended pipeline (beta)

1. **Capture:** Daily Snap camera with guidance: "one object, centred, plain background". The photo picker is also available.
2. **Cut out on-device:** run the Vision instance mask.
   - If there are several subjects, the user taps one.
   - If the subject is a person, use person segmentation.
   - If the subject is flat paper, use document segmentation.
3. **Fallback when nothing is found:** offer a **shape sticker** (circle, stamp, ticket or fruit label) that crops the photo. It never fails silently.
4. **Refine (optional):** an add/erase brush plus lasso, following Samsung's lesson.
5. **Clean the matte:**
   - Close small holes and drop tiny islands.
   - Feather the edge by 1 px.
   - Smooth the contour (dilate → blur → threshold, already in the prototype).
6. **Die-cut:** a white edge with rounded joins, scaled into the 220 sticker box and centred on the main mass (MTA guide §8.1).
7. **Finish:** the user chooses one. These map to Apple's familiar effects in our own style:
   - **Plain** (white edge), the default.
   - **Mono die-cut**: posterised to 2–3 tones, like Apple's Comic.
   - **Puffy**: inner bevel and shadow.
   - **Holo H2 / H3 / H4**: these are rewards, so they unlock (§8.2).
8. **Save:** a PNG with transparency, plus metadata (source date, prompt, `placements` for wear). The photo is never uploaded. This keeps the existing promise "Cut out on-device · never uploaded".

## 4. What to measure before committing

- **Time to cut out** on an iPhone XR-class phone and on a recent iPhone. The target is under 1 s at 1024 px.
- **Edge quality** on a small test set of 30 photos: pets and fur, hair, a hand holding a cup, glossy objects, flat paper, low light.
- **Failure rate:** how often the app falls back to a shape sticker.
- **User preference** across the finish options. Watch whether the holo finishes reduce readability.

## 5. Decision (confirmed 2026-11-15)

- **Beta:** on-device Vision with a shape-sticker fallback, a manual refine brush, and our own finishes. Free, private, offline and fast.
- **After the beta:** an opt-in HD cutout on a server (BiRefNet) and an opt-in AI "illustrate" style. Both are labelled, and neither is required.

## Sources

- [How to make stickers from photos on iPhone (Cult of Mac)](https://www.cultofmac.com/how-to/how-to-make-stickers-from-photos-on-iphone)
- [Turn photo subjects into Messages stickers (MacRumors)](https://www.macrumors.com/how-to/turn-photo-subjects-into-message-stickers/)
- [How to create Live Stickers in iOS 17 (Trusted Reviews)](https://www.trustedreviews.com/how-to/create-live-stickers-in-ios-17-4371272)
- [New stickers in Instagram Stories (Meta, May 2024)](https://about.fb.com/news/2024/05/new-stickers-in-instagram-stories)
- [Instagram cut-out stickers from photos (gHacks)](https://www.ghacks.net/2023/10/23/instagram-cut-out-stickers-from-photos/)
- [WhatsApp for iOS sticker maker (WABetaInfo)](https://wabetainfo.com/whatsapp-for-ios-gets-a-sticker-maker-tool-to-convert-images-to-stickers/)
- [How to use WhatsApp's new sticker tool (Tech.co)](https://tech.co/news/how-to-whatsapp-new-sticker-tool)
- [Create custom stickers on Samsung (Guiding Tech)](https://www.guidingtech.com/create-delete-and-send-custom-stickers-on-samsung/)
- [Drawing Assist stickers in One UI 7 (SamMobile)](https://www.sammobile.com/news/drawing-assist-in-one-ui-7-really-creative-with-stickers/)
- [Shuffles collage app (TechCrunch)](https://techcrunch.com/2022/08/01/pinterest-debuts-a-new-app-shuffles-for-collage-making-and-moodboards/)
- [Lift subjects from images in your app, WWDC23 notes](https://wwdcnotes.com/notes/wwdc23/10176)
- [Background removal model evaluation (Cloudflare)](https://blog.cloudflare.com/background-removal/)
- [Background removal benchmark (Runflow)](https://www.runflow.io/blog/background-removal-benchmark)
- [BiRefNet vs rembg vs U2Net (DEV Community)](https://dev.to/om_prakash_3311f8a4576605/birefnet-vs-rembg-vs-u2net-which-background-removal-model-actually-works-in-production-d2f)
