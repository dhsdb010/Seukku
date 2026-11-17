import SwiftUI
import SeukkuKit

// G6+ · Pack board (Figma "v0.7 Goal · Plan · Parts"): the goal's focus pack laid out like the Figma
// "Sticker kit". Earned stickers sit in their spot, locked ones are faint ghosts with their number, and the
// newest pops out. Stickers are drawn in SwiftUI after the kit (`KitSticker`), in the pack's number order.

/// Where each sticker sits on the 342 × 560 sheet (from the Figma kit), in the order they're earned.
struct SheetSpot {
    var x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, rotation: Double
    var center: CGPoint { CGPoint(x: x + w / 2, y: y + h / 2) }

    static let sheet = CGSize(width: 342, height: 560)
    // Figma rotates counter-clockwise; SwiftUI clockwise, so the angles are negated.
    static let kit: [SheetSpot] = [
        SheetSpot(x: 17, y: 34, w: 76, h: 52, rotation: -6),       // 1 eyes
        SheetSpot(x: 131, y: 33, w: 176, h: 84, rotation: -8),     // 2 slow and steady
        SheetSpot(x: 4, y: 219, w: 104, h: 94, rotation: -10),     // 3 day 7
        SheetSpot(x: 288, y: 214, w: 48, h: 48, rotation: 0),      // 4 bullet 14
        SheetSpot(x: 14, y: 425, w: 150, h: 44, rotation: -4),     // 5 week 2 done
        SheetSpot(x: 265, y: 110, w: 74, h: 94, rotation: 8),      // 6 streak flame
        SheetSpot(x: 102, y: 104, w: 200, h: 124, rotation: 7),    // 7 hello, I'm
        SheetSpot(x: 189, y: 411, w: 150, h: 104, rotation: 7),    // 8 leg day
        SheetSpot(x: 4, y: 307, w: 96, h: 96, rotation: -12),      // 9 D-32
        SheetSpot(x: 188, y: 249, w: 150, h: 100, rotation: 4),    // 10 I love my run
        SheetSpot(x: 30, y: 466, w: 160, h: 76, rotation: 3),      // 11 personal best
        SheetSpot(x: 65, y: 255, w: 150, h: 150, rotation: 0),     // 12 keep going 5K
    ]
}

/// The kit's twelve stickers, drawn in SwiftUI (sticker 1…12 = index 0…11).
struct KitSticker: View {
    var index: Int

    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            sticker(w: w, h: h).frame(width: w, height: h)
        }
    }

    @ViewBuilder private func sticker(w: CGFloat, h: CGFloat) -> some View {
        switch index {
        case 0: // eyes
            Capsule().fill(.black).overlay(HStack(spacing: w * 0.1) { eye(w * 0.26); eye(w * 0.26) }).die(h * 0.08, Capsule())
        case 1: // slow & steady
            Ellipse().fill(MTA.newBlue).overlay(VStack(spacing: 0) {
                Text("slow & steady").font(.handwritten(h * 0.24)).foregroundStyle(.white)
                Text("STILL COUNTS").font(.stickerDisplay(h * 0.2)).foregroundStyle(.white)
            }).die(h * 0.06, Ellipse())
        case 2: // day 7
            StickerShape(.heart).fill(MTA.pink).overlay(Text("DAY 7").font(.stickerDisplay(h * 0.2)).foregroundStyle(.white).offset(y: -h * 0.04)).die(h * 0.06, StickerShape(.heart))
        case 3: // 14
            Circle().fill(MTA.newBlue).overlay(Text("14").font(.system(size: h * 0.38, weight: .bold)).foregroundStyle(.white)).die(h * 0.08, Circle())
        case 4: // week 2 done
            Capsule().fill(.white).overlay(Capsule().stroke(.black, lineWidth: 2))
                .overlay(Text("Week 2 done ✓").font(.system(size: h * 0.32, weight: .medium)).foregroundStyle(.black)).die(h * 0.06, Capsule())
        case 5: // streak flame
            StickerShape(.heart).fill(LinearGradient(colors: [Color(hex: "FFB21F"), Color(hex: "FF4B00")], startPoint: .bottom, endPoint: .top))
                .rotationEffect(.degrees(180))
                .overlay(Circle().fill(.white).frame(width: w * 0.42).overlay(Text("12").font(.system(size: w * 0.2, weight: .bold))).offset(y: h * 0.16))
                .die(h * 0.05, Ellipse())
        case 6: // hello, I'm a runner now
            VStack(spacing: 0) {
                Rectangle().fill(MTA.red).frame(height: h * 0.36)
                    .overlay(Text("HELLO, I'M").font(.stickerDisplay(h * 0.15)).foregroundStyle(.white))
                Rectangle().fill(.white).overlay(Text("a runner now").font(.system(size: h * 0.16, weight: .medium, design: .monospaced)).foregroundStyle(.black))
                Rectangle().fill(MTA.red).frame(height: h * 0.1)
            }
            .clipShape(RoundedRectangle(cornerRadius: h * 0.1)).die(h * 0.05)
        case 7: // leg day
            RoundedRectangle(cornerRadius: h * 0.1).fill(MTA.yellow).overlay(VStack(spacing: h * 0.03) {
                Text("PLEASE DON'T").font(.system(size: h * 0.12, weight: .bold))
                Text("skip leg day").font(.system(size: h * 0.2, weight: .bold, design: .monospaced))
                Text("→ 30:00 goal").font(.system(size: h * 0.12, weight: .medium, design: .monospaced))
            }.foregroundStyle(.black)).die(h * 0.05)
        case 8: // D-32
            StickerShape(.star).fill(MTA.yellow).overlay(Text("D-32").font(.stickerDisplay(h * 0.2)).foregroundStyle(.black)).die(h * 0.05, StickerShape(.star))
        case 9: // I love my run
            RoundedRectangle(cornerRadius: h * 0.1).fill(.white).overlay(VStack(spacing: 0) {
                HStack(spacing: 6) { Text("I").font(.stickerDisplay(h * 0.28)); Image(systemName: "heart.fill").font(.system(size: h * 0.26)).foregroundStyle(MTA.red) }
                Text("MY RUN").font(.stickerDisplay(h * 0.28))
            }.foregroundStyle(.black)).die(h * 0.05)
        case 10: // personal best
            Ellipse().fill(Color(hex: "1F8F3A")).overlay(VStack(spacing: 0) {
                Text("personal best").font(.handwritten(h * 0.2)).foregroundStyle(.white)
                Text("31:20").font(.system(size: h * 0.3, weight: .bold, design: .monospaced)).foregroundStyle(.white)
            }).die(h * 0.06, Ellipse())
        default: // keep going 5K seal
            ZStack {
                Circle().fill(.white)
                Circle().stroke(.black, style: StrokeStyle(lineWidth: 1.5, dash: [2, 3])).padding(w * 0.08)
                Text("5K").font(.stickerDisplay(w * 0.22)).foregroundStyle(.black)
                ForEach(0..<4, id: \.self) { i in
                    Text("KEEP GOING").font(.system(size: w * 0.06, weight: .bold)).tracking(1)
                        .offset(y: -w * 0.34).rotationEffect(.degrees(Double(i) * 90))
                }
            }
            .die(w * 0.03, Circle())
        }
    }

    private func eye(_ d: CGFloat) -> some View {
        Circle().fill(.white).frame(width: d, height: d).overlay(Circle().fill(.black).frame(width: d * 0.5).offset(x: d * 0.12, y: d * 0.08))
    }
}

private extension View {
    /// A white die-cut edge in the sticker's own shape, and a soft shadow, like the kit's stickers.
    func die(_ edge: CGFloat, _ shape: some Shape = RoundedRectangle(cornerRadius: 8)) -> some View {
        padding(edge).background(shape.fill(.white))
            .shadow(color: .black.opacity(0.15), radius: 3, y: 2)
    }
}

/// The sheet: `earned` stickers out (newest popping if `popNewest`), the rest ghosts with their number.
struct PackSheet: View {
    var earned: Int
    var popNewest = true
    @State private var popped = false

    var body: some View {
        GeometryReader { g in
            let k = min(g.size.width / SheetSpot.sheet.width, g.size.height / SheetSpot.sheet.height)
            ZStack(alignment: .topLeading) {
                ForEach(Array(SheetSpot.kit.enumerated()), id: \.offset) { i, spot in
                    let isEarned = i < earned, isNewest = popNewest && i == earned - 1
                    KitSticker(index: i)
                        .frame(width: spot.w * k, height: spot.h * k)
                        .rotationEffect(.degrees(spot.rotation))
                        .opacity(isEarned ? 1 : 0.07)
                        .scaleEffect(isNewest ? (popped ? 1.12 : 0.6) : 1)
                        .shadow(color: .black.opacity(isNewest ? 0.25 : 0), radius: 12, y: 8)
                        .overlay(alignment: .topTrailing) {
                            if isNewest {
                                Text("NEW").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                                    .fixedSize()
                                    .padding(.horizontal, 10).frame(height: 22).background(Capsule().fill(MTA.newBlue))
                                    .fixedSize()
                                    .offset(x: 8, y: -10)
                            }
                        }
                        .overlay {
                            if !isEarned {
                                Text("\(i + 1)").font(.system(size: 16, weight: .bold)).foregroundStyle(.black.opacity(0.35))
                            }
                        }
                        .position(x: spot.center.x * k, y: spot.center.y * k)
                        .accessibilityHidden(!isEarned)
                }
            }
            .frame(width: SheetSpot.sheet.width * k, height: SheetSpot.sheet.height * k)
            .frame(width: g.size.width, height: g.size.height)
        }
        .aspectRatio(SheetSpot.sheet.width / SheetSpot.sheet.height, contentMode: .fit)
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.2)) { popped = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(earned) of 12 stickers earned")
    }
}

/// Any other focus pack: its stickers on a simple sheet, with the same ghosts, numbers and pop-in as the kit.
struct GridPackSheet: View {
    var pack: StickerPack
    var earned: Int
    @State private var popped = false

    var body: some View {
        let cols = pack.stickers.count <= 4 ? 2 : 3
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: cols), spacing: 16) {
            ForEach(Array(pack.stickers.enumerated()), id: \.offset) { i, sticker in
                let isEarned = i < earned, isNewest = i == earned - 1
                StickerArtView(art: sticker.art, showsBackground: false)
                    .aspectRatio(1, contentMode: .fit)
                    .rotationEffect(.degrees(i.isMultiple(of: 2) ? -6 : 5))
                    .opacity(isEarned ? 1 : 0.07)
                    .scaleEffect(isNewest ? (popped ? 1.12 : 0.6) : 1)
                    .shadow(color: .black.opacity(isNewest ? 0.25 : 0), radius: 12, y: 8)
                    .overlay {
                        if !isEarned { Text("\(i + 1)").font(.system(size: 16, weight: .bold)).foregroundStyle(.black.opacity(0.35)) }
                    }
                    .overlay(alignment: .topTrailing) {
                        if isNewest {
                            Text("NEW").font(.system(size: 11, weight: .bold)).foregroundStyle(.white).fixedSize()
                                .padding(.horizontal, 10).frame(height: 22).background(Capsule().fill(MTA.newBlue))
                        }
                    }
            }
        }
        .frame(maxHeight: .infinity, alignment: .center)
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.2)) { popped = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(earned) of \(pack.stickers.count) stickers earned")
    }
}

/// G6+: the goal's pack board. With no goal yet it shows the pack you could earn.
struct PackBoardView: View {
    @Environment(AppModel.self) private var model
    var openGoal: () -> Void
    var openAllStickers: () -> Void
    var onStarted: () -> Void
    @State private var starting = false

    var body: some View {
        let pack = model.goalPack ?? ShopCatalog.focusPacks[0]
        let earned = model.packProgress?.collected ?? 0
        let next = model.nextPlannedBlock()
        VStack(alignment: .leading, spacing: 0) {
            Text(model.goal.map { "\($0.title) · \(earned) of \(pack.stickers.count) stickers" } ?? "\(pack.title) · earn it by focusing")
                .mtaLabel().lineLimit(1)
            Group {
                // The kit pack uses the Figma sticker-kit layout; other packs a simple sheet.
                if pack.id == ShopCatalog.focusPacks[0].id { PackSheet(earned: earned) }
                else { GridPackSheet(pack: pack, earned: earned) }
            }
                .padding(16)
                .background(RoundedRectangle(cornerRadius: MTA.cardRadius).fill(Color(hex: "E9E9E9")))
                .padding(.top, 12)
            HStack {
                Text(nextLine(next, pack: pack, earned: earned)).mtaLabel().lineLimit(1)
                Spacer()
                MTALinkButton(title: "All stickers", action: openAllStickers)
            }
            .padding(.top, 4)
            Spacer(minLength: 8)
            if model.goal == nil {
                MTAPrimaryButton(title: "Set a goal", action: openGoal)
            } else if let next {
                MTAPrimaryButton(title: model.canStart(next) ? "Start block · \(next.minutes) min" : "Next block \(next.start.formatted(.dateTime.weekday(.abbreviated).hour().minute()))") {
                    starting = true
                    Task { await model.startPlannedBlock(next); starting = false; onStarted() }
                }
                .disabled(!model.canStart(next) || starting)
            } else {
                MTAPrimaryButton(title: "Plan complete · new goal", action: openGoal)
            }
        }
        .padding(.horizontal, MTA.margin)
        .padding(.bottom, 8)
        .background(MTA.offWhite.ignoresSafeArea())
        .navigationTitle(pack.title)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func nextLine(_ next: PlannedSession?, pack: StickerPack, earned: Int) -> String {
        guard model.goal != nil else { return "\(pack.stickers.count) stickers · one per planned block" }
        guard let next, earned < pack.stickers.count else { return earned >= pack.stickers.count ? "Pack complete · next blocks give holo copies" : "No blocks left" }
        return "Next sticker: “\(pack.stickers[earned].name)” · \(next.start.formatted(.dateTime.weekday(.abbreviated).hour().minute()))"
    }
}
