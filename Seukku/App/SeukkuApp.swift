import SwiftUI
import SeukkuKit

@main
struct SeukkuApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .tint(Theme.ink)
                .task {
                    // Screenshot / design-review mode: no permission prompts over the UI.
                    guard !ProcessInfo.processInfo.arguments.contains("-screen") else { return }
                    // Keep the Daily Snap queue topped up (random times, rolling 14 days).
                    SnapNotificationScheduler.registerCategory()
                    if await SnapNotificationScheduler.requestAuthorization() {
                        await SnapNotificationScheduler.refill(settings: model.snapSettings)
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Bring in to-dos checked on the Lock Screen, push them to Reminders, then refresh widgets.
            model.pullWidgetChanges()
            model.refreshFocus()
            model.refreshSyncState()
            Task { await FocusController.finishIfDue() }
            Task { await CountdownActivityController.refresh() }
            Task { await CalendarSnapshotService.refresh(model: model) }
        }
    }
}

/// Which screen to open. `-screen <name>` launch argument jumps straight to one
/// (used to compare each screen against its Figma frame in the Simulator).
enum Route: String, Hashable, CaseIterable {
    case home, studio, templates, countdown, camera, cutout, stickerBook, sync, focus, friends, show, closeFriends, shop, focusSheet, goal, goalCalendar, packBoard
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    /// Full-screen flows. Options travel inside the case so the cover never reads stale state.
    enum Cover: Identifiable, Hashable {
        case studio(showTemplates: Bool)
        case snap(startAtCutout: Bool)
        case focus
        var id: Self { self }
    }

    @State private var path: [Route] = []
    @State private var cover: Cover?
    @State private var syncOpen = false
    @State private var focusSheet = false
    /// Set when the half-sheet started a block, so the timer screen opens once the sheet is gone.
    @State private var focusStarted = false
    /// An invite link that was just opened (seukku://invite?c=…&n=…).
    @State private var invite: FriendCard?

    var body: some View {
        NavigationStack(path: $path) {
            HomeView(
                openStudio: { cover = .studio(showTemplates: false) },
                openCountdown: { path.append(.countdown) },
                openStickerBook: { path.append(.stickerBook) },
                openCamera: { cover = .snap(startAtCutout: false) },
                openSync: { syncOpen = true },
                openFocus: {
                    // A running block opens the timer; otherwise the compact ruler half-sheet.
                    if model.focus?.isRunning() == true { cover = .focus } else { focusSheet = true }
                },
                openFriends: { path.append(.friends) },
                openShop: { path.append(.shop) },
                openGoal: { path.append(.goal) },
                openCalendar: { path.append(.goalCalendar) },
                openPack: { path.append(.packBoard) }
            )
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .countdown: CountdownEditorView()
                case .stickerBook: StickerBookView(openCamera: { cover = .snap(startAtCutout: false) })
                case .friends: FriendsShowsView()
                case .show: ShowComposerView()
                case .closeFriends: CloseFriendsView()
                case .shop: ShopHomeView()
                case .goal: GoalSetupView()
                case .goalCalendar: GoalCalendarView(openGoal: { path.append(.goal) },
                                                     openCamera: { cover = .snap(startAtCutout: false) },
                                                     openPack: { path.append(.packBoard) },
                                                     openFocus: { if model.focus?.isRunning() == true { cover = .focus } else { focusSheet = true } })
                case .packBoard: PackBoardView(openGoal: { path.append(.goal) },
                                               openAllStickers: { path.append(.stickerBook) },
                                               onStarted: { cover = .focus })
                default: EmptyView()
                }
            }
        }
        .fullScreenCover(item: $cover) { which in
            switch which {
            case .studio(let showTemplates):
                StudioView(showTemplatesOnAppear: showTemplates, onApply: { syncOpen = true })
            case .snap(let startAtCutout):
                SnapFlowView(startAtCutout: startAtCutout) { path = [.stickerBook] }
            case .focus:
                FocusView()
            }
        }
        .sheet(isPresented: $syncOpen) { SyncOnboardingView() }
        .sheet(isPresented: $focusSheet, onDismiss: {
            if focusStarted { focusStarted = false; cover = .focus }
        }) {
            FocusQuickSheet { focusStarted = true; focusSheet = false }
        }
        .sheet(item: $invite) { card in
            FriendAddedView(card: card, via: .link) { invite = nil }
                .background(Theme.studioBackground.ignoresSafeArea())
        }
        .onAppear(perform: applyLaunchRoute)
        .onOpenURL { url in
            // seukku://snap from the Daily Snap notification / widgets
            if url.host == "snap" { cover = .snap(startAtCutout: false) }
            if url.host == "studio" { cover = .studio(showTemplates: false) }
            if url.host == "focus" {
                // A plan reminder (seukku://focus?block=<id>) starts that planned block first.
                if let block = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "block" })?.value {
                    Task { await model.startPlannedBlock(id: block); cover = .focus }
                } else {
                    cover = .focus
                }
            }
            if let card = InviteLink.card(from: url) { invite = card }
        }
    }

    private func applyLaunchRoute() {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screen"), i + 1 < args.count, let route = Route(rawValue: args[i + 1]) else { return }
        switch route {
        case .home: break
        case .studio: cover = .studio(showTemplates: false)
        case .templates: cover = .studio(showTemplates: true)
        case .countdown: path = [.countdown]
        case .stickerBook: path = [.stickerBook]
        case .camera: cover = .snap(startAtCutout: false)
        case .cutout: cover = .snap(startAtCutout: true)
        case .sync: syncOpen = true
        case .focus: cover = .focus
        case .friends: path = [.friends]
        case .show: path = [.friends, .show]
        case .closeFriends: path = [.friends, .closeFriends]
        case .shop: path = [.shop]
        case .focusSheet: focusSheet = true
        case .goal: path = [.goal]
        case .goalCalendar: path = [.goalCalendar]
        case .packBoard: path = [.packBoard]
        }
    }
}
