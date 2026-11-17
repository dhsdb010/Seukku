import SwiftUI
import SeukkuKit

/// 01 Home — Swiss layout (Figma "v0.2 Proposals", frame C):
/// Display title at column 1, preview on columns 1–4, big numbers on columns 5–6,
/// a rule with the sync status, then one full-width primary action.
struct HomeView: View {
    @Environment(AppModel.self) private var model
    var openStudio: () -> Void
    var openCountdown: () -> Void
    var openStickerBook: () -> Void
    var openCamera: () -> Void
    var openSync: () -> Void
    var openFocus: () -> Void
    var openFriends: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text("Seukku").font(.swissDisplay).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                NavIconButton(systemImage: "person.2", label: "Friends' shows", action: openFriends)
                NavIconButton(systemImage: "book.closed", label: "Sticker Book", edge: .trailing, action: openStickerBook)
            }
            .padding(.top, Theme.Space.s8)

            HStack(alignment: .top, spacing: Grid.gutter) {
                Button(action: openStudio) {
                    LockScreenView()
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Active Lock Screen preview. Opens Studio.")
                .containerRelativeFrame(.horizontal) { w, _ in Grid.span(4, in: w) }

                stats
                    .containerRelativeFrame(.horizontal) { w, _ in Grid.span(2, in: w) }
            }
            .padding(.top, Theme.Space.s16)

            Rectangle().fill(Theme.line).frame(height: 1).padding(.top, Theme.Space.s24)

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(syncedLabel).swissLabel()
                    Text("\(model.countdown.title) · \(model.countdown.targetDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))")
                        .swissLabel()
                }
                Spacer(minLength: Theme.Space.s16)
                NavTextButton(title: "Sync now", action: openSync)
            }
            .padding(.top, Theme.Space.s12)

            Spacer(minLength: Theme.Space.s16)

            PrimaryButton(title: "Edit in Studio", action: openStudio)
                .padding(.bottom, Theme.Space.s8)
        }
        .padding(.horizontal, Grid.margin)
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Columns 5–6: the numbers are the design (one pink accent: countdown progress).
    private var stats: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s24) {
            Button(action: openCountdown) {
                StatBlock(label: "Countdown", value: "\(max(0, model.countdown.daysLeft()))", unit: "days left") {
                    ProgressRule(progress: model.countdown.progress())
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit countdown")

            Button(action: openCamera) {
                StatBlock(label: "Daily Snap", value: "\(model.snapStreak)", unit: "day streak")
            }
            .buttonStyle(.plain)
            .accessibilityHint("Open camera")

            Button(action: openFocus) {
                TimelineView(.periodic(from: .now, by: 1)) { t in
                    if let s = model.focus, s.isRunning(at: t.date) {
                        StatBlock(label: "Focus", value: FocusSession.clockText(s.remaining(at: t.date)), unit: "left")
                    } else {
                        StatBlock(label: "Focus", value: "25", unit: "min · start")
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Open the focus timer")

            VStack(alignment: .leading, spacing: 4) {
                Text("Snap window").swissLabel()
                Text(snapWindow).font(.headline).foregroundStyle(Theme.ink)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var snapWindow: String {
        let s = model.snapSettings
        func h(_ m: Int) -> String { let hr = m / 60 % 12 == 0 ? 12 : m / 60 % 12; return "\(hr)" }
        let pm = s.windowEndMinute >= 12 * 60 ? "PM" : "AM"
        return "\(h(s.windowStartMinute))–\(h(s.windowEndMinute)) \(pm)"
    }

    /// "Synced" only once the Shortcut has put the design on the Lock Screen.
    private var syncedLabel: String {
        let time: (Date) -> String = { $0.formatted(date: .omitted, time: .shortened) }
        if let applied = model.lastApplied, applied > (model.lastSynced ?? .distantPast) {
            return "Saved \(time(applied)) · not on Lock Screen yet"
        }
        if let synced = model.lastSynced { return "Synced \(time(synced))" }
        return "Not on your Lock Screen yet"
    }
}
