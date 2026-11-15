import Foundation

public struct Template: Hashable, Sendable, Identifiable {
    public let id: String
    public let name: String
    /// Two hex colors for the background gradient (top → bottom).
    public let gradient: (String, String)
    public let showsGrid: Bool
    public let categories: Set<CountdownCategory>

    public static func == (l: Template, r: Template) -> Bool { l.id == r.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

/// Offline, rule-based suggestions (MVP). Foundation Models can replace `words` later.
public enum Recommendations {
    public static let templates: [Template] = [
        Template(id: "exam-countdown", name: "Exam Countdown", gradient: ("B9A6E0", "F4A7B9"), showsGrid: true, categories: [.exam]),
        Template(id: "cozy-planner", name: "Cozy Planner", gradient: ("FFE9C7", "F7D9B5"), showsGrid: false, categories: [.work, .exam]),
        Template(id: "film-strip", name: "Film Strip", gradient: ("2B2622", "5A514A"), showsGrid: false, categories: [.event]),
        Template(id: "seasonal-winter", name: "Seasonal", gradient: ("C9DDF7", "F3F6FB"), showsGrid: false, categories: [.holiday, .event]),
        Template(id: "minimal-mono", name: "Minimal Mono", gradient: ("EDEAE6", "D9D4CE"), showsGrid: false, categories: [.work]),
        Template(id: "cute-doodle", name: "Cute Doodle", gradient: ("FFF8EE", "FFE08A"), showsGrid: true, categories: [.holiday, .event, .exam]),
    ]

    public static func template(id: String) -> Template { templates.first { $0.id == id } ?? templates[0] }

    /// Templates for a category first, then the rest.
    public static func templates(for category: CountdownCategory) -> [Template] {
        templates.filter { $0.categories.contains(category) } + templates.filter { !$0.categories.contains(category) }
    }

    public static func words(for category: CountdownCategory, daysLeft: Int) -> [String] {
        let dday = daysLeft > 0 ? "D-\(daysLeft), let's go!" : "today's the day!"
        switch category {
        case .exam: return ["one page at a time ✿", "you've got this", "coffee first ☕", dday]
        case .work: return ["small steps count", "focus mode on", "ship it ✿", dday]
        case .event: return ["can't wait!", "save the date ♡", "almost there", dday]
        case .holiday: return ["cozy days ahead", "rest is productive", "see you soon ♡", dday]
        }
    }
}
