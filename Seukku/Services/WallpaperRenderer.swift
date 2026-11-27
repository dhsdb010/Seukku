import AppIntents
import SwiftUI
import SeukkuKit
import UniformTypeIdentifiers

/// Renders the wallpaper layer (no clock / widgets — iOS draws those) at the device's native resolution.
@MainActor
enum WallpaperRenderer {
    @discardableResult
    static func renderAndSave(model: AppModel, store: SharedStore = .shared) -> URL? {
        let screen = UIScreen.main
        let size = screen.bounds.size
        let view = LockScreenView(showsSystemLayer: false)
            .environment(model)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: view)
        renderer.scale = screen.scale
        guard let image = renderer.uiImage, let data = image.pngData() else { return nil }
        do {
            try data.write(to: store.wallpaperURL, options: .atomic)
            return store.wallpaperURL
        } catch {
            return nil
        }
    }
}

/// Shortcuts action: "Get Today's Seukku Wallpaper" → feed into "Set Wallpaper Photo".
struct GetWallpaperImageIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Today's Seukku Wallpaper"
    static let description = IntentDescription("Returns your latest Seukku Lock Screen design as an image, ready for “Set Wallpaper Photo”.")

    func perform() async throws -> some IntentResult & ReturnsValue<IntentFile> {
        let url = SharedStore.shared.wallpaperURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw IntentError.noWallpaperYet
        }
        // The Shortcut is about to set this as the Lock Screen: that's what "Synced" means on Home.
        UserDefaults(suiteName: SharedStore.appGroupID)?.set(Date(), forKey: "wallpaperFetchedAt")
        // Runs once a day from the user's automation: also bring the countdown banner's D-count up to date.
        await CountdownActivityController.refresh()
        return .result(value: IntentFile(fileURL: url, filename: "seukku-wallpaper.png", type: .png))
    }

    enum IntentError: Error, CustomLocalizedStringResourceConvertible {
        case noWallpaperYet
        var localizedStringResource: LocalizedStringResource { "Open Seukku and tap Apply in Studio first." }
    }
}

struct SeukkuShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: GetWallpaperImageIntent(),
                    phrases: ["Get my \(.applicationName) wallpaper"],
                    shortTitle: "Seukku Wallpaper",
                    systemImageName: "photo.on.rectangle")
        AppShortcut(intent: StartCountdownActivityIntent(),
                    phrases: ["Show my \(.applicationName) countdown"],
                    shortTitle: "Countdown Banner",
                    systemImageName: "timer")
    }
}
