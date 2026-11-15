import Foundation
import Observation
import SeukkuKit
import WidgetKit

/// A sticker in the Sticker Book. Starter shapes stand in for real cutouts until the camera pipeline lands (T-39).
struct CollectedSticker: Identifiable, Hashable {
    let id = UUID()
    var shape: StarterSticker
    var tint: String
    var date: Date
    var prompt: String
}

/// App-wide state. MVP keeps it in memory + App Group JSON; SwiftData arrives with the Sticker Book persistence task.
@Observable @MainActor
final class AppModel {
    var countdown: Countdown
    var board: Board
    var snapSettings = SnapSettings.default
    var snapStreak = 6
    var stickers: [CollectedSticker]
    var todos: [TodoSnapshot]
    var nextEvent: EventSnapshot?
    var showsCountdownRing = true
    var showsLiveActivity = true
    var showsInlineDate = false
    var lastSynced: Date?

    private let store = SharedStore.shared

    init() {
        let snapshot = WidgetSnapshot.placeholder
        countdown = snapshot.countdown!
        todos = snapshot.todos
        nextEvent = snapshot.nextEvent
        board = store.read(Board.self, from: store.boardURL) ?? Self.sampleBoard
        let cal = Calendar.current
        let items: [(StarterSticker, String, String)] = [
            (.mug, "snapBlue", "something blue"), (.cloud, "sky", "something soft"), (.heart, "pink", "something red"),
            (.star, "butter", "something shiny"), (.cloud, "sky", "a sky color"), (.heart, "pink", "something cute"), (.star, "butter", "something tiny"),
        ]
        stickers = items.enumerated().map { i, item in
            CollectedSticker(shape: item.0, tint: item.1, date: cal.date(byAdding: .day, value: -i, to: .now)!, prompt: item.2)
        }
        lastSynced = cal.date(bySettingHour: 8, minute: 2, second: 0, of: .now)
    }

    var template: Template { Recommendations.template(id: board.templateID) }

    /// Writes the widget snapshot and asks WidgetKit to refresh.
    func publishToWidgets() {
        let snapshot = WidgetSnapshot(countdown: countdown, nextEvent: nextEvent, todos: todos, snapStreak: snapStreak)
        try? store.saveSnapshot(snapshot)
        try? store.write(board, to: store.boardURL)
        WidgetCenter.shared.reloadAllTimelines()
    }

    func addLayer(_ kind: LayerKind, width: CGFloat) {
        board.layers.append(CanvasLayer(kind: kind, center: CGPoint(x: 0.5, y: 0.55), width: width))
    }

    func applyTemplate(_ t: Template) { board.templateID = t.id }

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
