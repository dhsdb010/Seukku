import Foundation
import Observation
import SeukkuKit
import UIKit
import WidgetKit

/// A sticker in the Sticker Book. `imageID` points at a real cutout PNG in the App Group;
/// starter shapes stand in when there is none (sample data, Simulator).
struct CollectedSticker: Identifiable, Hashable {
    let id = UUID()
    var shape: StarterSticker
    var tint: String
    var date: Date
    var prompt: String
    var imageID: UUID? = nil
}

/// App-wide state. MVP keeps it in memory + App Group JSON; SwiftData arrives with the Sticker Book persistence task.
@Observable @MainActor
final class AppModel {
    var countdown: Countdown
    var board: Board
    var snapSettings = SnapSettings.default
    var snapStreak: Int
    var stickers: [CollectedSticker]
    var todos: [TodoSnapshot]
    var nextEvent: EventSnapshot?
    var showsCountdownRing = true
    var showsLiveActivity = true
    var showsInlineDate = false
    var lastSynced: Date?
    /// The current or last focus block (shared with the widget button and Live Activity).
    var focus: FocusSession?

    private let store = SharedStore.shared
    /// When the app last wrote the snapshot; widget edits newer than this are pulled back in.
    @ObservationIgnored private var lastPublishedAt = Date.distantPast
    @ObservationIgnored private var imageCache: [UUID: UIImage] = [:]

    init() {
        // Start from what the user saved (falls back to sample data on first launch).
        let snapshot = store.loadSnapshot()
        countdown = snapshot.countdown ?? WidgetSnapshot.placeholder.countdown!
        todos = snapshot.todos
        nextEvent = snapshot.nextEvent
        snapStreak = snapshot.snapStreak
        board = store.read(Board.self, from: store.boardURL) ?? Self.sampleBoard
        let cal = Calendar.current
        let items: [(StarterSticker, String)] = [
            (.mug, "something blue"), (.cloud, "something soft"), (.heart, "something red"),
            (.star, "something shiny"), (.cloud, "a sky color"), (.heart, "something cute"), (.star, "something tiny"),
        ]
        stickers = items.enumerated().map { i, item in
            CollectedSticker(shape: item.0, tint: i == 0 ? "snapBlue" : item.0.defaultTintName,
                             date: cal.date(byAdding: .day, value: -(i + 1), to: .now)!, prompt: item.1)
        }
        lastSynced = cal.date(bySettingHour: 8, minute: 2, second: 0, of: .now)
        focus = store.loadFocus()
    }

    var template: Template { Recommendations.template(id: board.templateID) }

    /// Pulls changes the widgets made (to-do checks) since the app last published.
    func pullWidgetChanges() {
        let disk = store.loadSnapshot()
        guard disk.updatedAt > lastPublishedAt else { return }
        for i in todos.indices {
            if let d = disk.todos.first(where: { $0.id == todos[i].id }) { todos[i].isDone = d.isDone }
        }
    }

    /// Writes the widget snapshot and asks WidgetKit to refresh. Merges widget edits first so they are never overwritten.
    func publishToWidgets() {
        pullWidgetChanges()
        let snapshot = WidgetSnapshot(countdown: countdown, nextEvent: nextEvent, todos: todos, snapStreak: snapStreak)
        try? store.saveSnapshot(snapshot)
        try? store.write(board, to: store.boardURL)
        lastPublishedAt = snapshot.updatedAt
        WidgetCenter.shared.reloadAllTimelines()
    }

    func addLayer(_ kind: LayerKind, width: CGFloat) {
        board.layers.append(CanvasLayer(kind: kind, center: CGPoint(x: 0.5, y: 0.55), width: width))
    }

    func applyTemplate(_ t: Template) { board.templateID = t.id }

    /// Saves a Daily Snap to the Sticker Book (keeping the real cutout PNG) and returns its image ID.
    /// The streak counts days, not snaps.
    @discardableResult
    func addSnapSticker(image: UIImage?, prompt: String, now: Date = .now) -> UUID? {
        var imageID: UUID?
        if let image, let data = image.pngData() {
            let id = UUID()
            if (try? data.write(to: store.stickerURL(id))) != nil {
                imageID = id
                imageCache[id] = image
            }
        }
        let alreadySnappedToday = stickers.contains { Calendar.current.isDate($0.date, inSameDayAs: now) }
        stickers.insert(CollectedSticker(shape: .mug, tint: "snapBlue", date: now, prompt: prompt, imageID: imageID), at: 0)
        if !alreadySnappedToday { snapStreak += 1 }
        return imageID
    }

    /// Cached cutout image (avoids disk reads during canvas drags).
    func stickerImage(_ id: UUID) -> UIImage? {
        if let cached = imageCache[id] { return cached }
        let image = UIImage(contentsOfFile: store.stickerURL(id).path)
        imageCache[id] = image
        return image
    }

    // MARK: Focus timer

    /// Re-reads the session: it may have been started or ended from the Lock Screen.
    func refreshFocus() { focus = store.loadFocus() }

    func startFocus(minutes: Int, style: FocusStyle = .disc) async {
        focus = await FocusController.start(minutes: minutes, style: style)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func setFocusRemaining(minutes: Int) async {
        if let s = await FocusController.setRemaining(minutes: minutes) { focus = s }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func endFocusEarly() async {
        await FocusController.endEarly()
        refreshFocus()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Gives the focus stamp once per finished block. Returns true when a new stamp was added.
    @discardableResult
    func claimFocusStamp(now: Date = .now) -> Bool {
        refreshFocus()
        guard var session = focus, session.isComplete(at: now), !session.isRewarded else { return false }
        session.isRewarded = true
        try? store.saveFocus(session)
        focus = session
        stickers.insert(CollectedSticker(shape: .star, tint: "FF0000", date: now,
                                         prompt: "Focus · \(session.minutes) min"), at: 0)
        Task { await FocusController.finishIfDue(now: now) }
        WidgetCenter.shared.reloadAllTimelines()
        return true
    }

    static let sampleBoard = Board(name: "Exam week", templateID: "exam-countdown", layers: [
        CanvasLayer(kind: .photo(assetName: nil, caption: "study buddy ♡"), center: CGPoint(x: 0.28, y: 0.485), width: 0.37, rotationDegrees: 6),
        CanvasLayer(kind: .tape(tint: "mint"), center: CGPoint(x: 0.27, y: 0.375), width: 0.27, rotationDegrees: 8),
        CanvasLayer(kind: .starter(.star, tint: "butter"), center: CGPoint(x: 0.82, y: 0.39), width: 0.2, rotationDegrees: -10),
        CanvasLayer(kind: .starter(.heart, tint: "pink"), center: CGPoint(x: 0.585, y: 0.41), width: 0.15, rotationDegrees: 12),
        CanvasLayer(kind: .starter(.mug, tint: "lilac"), center: CGPoint(x: 0.73, y: 0.566), width: 0.27),
        CanvasLayer(kind: .starter(.cloud, tint: "sky"), center: CGPoint(x: 0.83, y: 0.704), width: 0.17),
        CanvasLayer(kind: .word("one page at a time ✿"), center: CGPoint(x: 0.3, y: 0.7), width: 0.5, rotationDegrees: -4),
    ])
}
