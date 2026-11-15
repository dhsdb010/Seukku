import Foundation

public struct EventSnapshot: Codable, Hashable, Sendable {
    public var title: String
    public var start: Date
    public var detail: String

    public init(title: String, start: Date, detail: String) {
        self.title = title
        self.start = start
        self.detail = detail
    }
}

public struct TodoSnapshot: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var title: String
    public var isDone: Bool

    public init(id: String, title: String, isDone: Bool) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

/// Everything the widgets and Live Activity need, written by the app into the App Group.
/// Widgets never touch EventKit or SwiftData directly — they only read this file.
public struct WidgetSnapshot: Codable, Hashable, Sendable {
    public var countdown: Countdown?
    public var nextEvent: EventSnapshot?
    public var todos: [TodoSnapshot]
    public var snapStreak: Int
    public var updatedAt: Date

    public init(countdown: Countdown?, nextEvent: EventSnapshot?, todos: [TodoSnapshot], snapStreak: Int, updatedAt: Date = .now) {
        self.countdown = countdown
        self.nextEvent = nextEvent
        self.todos = todos
        self.snapStreak = snapStreak
        self.updatedAt = updatedAt
    }

    public static let placeholder = WidgetSnapshot(
        countdown: Countdown(title: "Final exam · Calculus",
                             targetDate: Calendar.current.date(byAdding: .day, value: 14, to: .now)!,
                             startDate: Calendar.current.date(byAdding: .day, value: -23, to: .now)!,
                             category: .exam),
        nextEvent: EventSnapshot(title: "Calc study group",
                                 start: Calendar.current.date(bySettingHour: 14, minute: 0, second: 0, of: .now)!,
                                 detail: "Library 3F"),
        todos: [
            TodoSnapshot(id: "review-5", title: "Review ch. 5", isDone: false),
            TodoSnapshot(id: "flashcards", title: "Flashcards", isDone: true),
        ],
        snapStreak: 6
    )
}

/// File storage in the shared App Group container (falls back to Application Support when the
/// group is unavailable, e.g. unit tests or an unsigned simulator build).
public struct SharedStore: Sendable {
    public static let appGroupID = "group.app.seukku"
    public static let shared = SharedStore()

    public let rootURL: URL

    public init(rootURL: URL? = nil) {
        if let rootURL {
            self.rootURL = rootURL
        } else if let group = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroupID) {
            self.rootURL = group
        } else {
            self.rootURL = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("SeukkuShared", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.rootURL.appendingPathComponent("Stickers"), withIntermediateDirectories: true)
    }

    public var snapshotURL: URL { rootURL.appendingPathComponent("widget-snapshot.json") }
    public var boardURL: URL { rootURL.appendingPathComponent("board.json") }
    /// The latest rendered Lock Screen wallpaper, handed to Shortcuts by `GetWallpaperImageIntent`.
    public var wallpaperURL: URL { rootURL.appendingPathComponent("wallpaper.png") }
    public func stickerURL(_ id: UUID) -> URL { rootURL.appendingPathComponent("Stickers/\(id.uuidString).png") }

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; return e
    }()
    private static let decoder: JSONDecoder = {
        let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d
    }()

    public func write<T: Encodable>(_ value: T, to url: URL) throws {
        try Self.encoder.encode(value).write(to: url, options: .atomic)
    }

    public func read<T: Decodable>(_ type: T.Type, from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? Self.decoder.decode(type, from: data)
    }

    public func loadSnapshot() -> WidgetSnapshot { read(WidgetSnapshot.self, from: snapshotURL) ?? .placeholder }
    public func saveSnapshot(_ s: WidgetSnapshot) throws { try write(s, to: snapshotURL) }

    /// Flip a to-do in the snapshot (used by the interactive widget before the app syncs Reminders).
    @discardableResult
    public func toggleTodo(id: String) throws -> WidgetSnapshot {
        var s = loadSnapshot()
        if let i = s.todos.firstIndex(where: { $0.id == id }) { s.todos[i].isDone.toggle() }
        s.updatedAt = .now
        try saveSnapshot(s)
        return s
    }
}
