import SwiftUI
import SeukkuKit

/// 04 Countdown — Swiss layout: grid nav bar, the D-day as a flush-left hero number,
/// then short labeled groups. Edits are applied live; Save publishes them to the Lock Screen.
struct CountdownEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var calendarStatus = CalendarSnapshotService.statusText

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            GridNavBar(title: "Countdown") {
                NavIconButton(systemImage: "chevron.left", label: "Back") { dismiss() }
            } trailing: {
                NavTextButton(title: "Save", action: save)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.s8) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Countdown").swissLabel()
                        HeroNumber(text: model.countdown.dLabel(), size: 72)
                        ProgressRule(progress: model.countdown.progress())
                            .containerRelativeFrame(.horizontal) { w, _ in Grid.span(3, in: w) }
                    }
                    .padding(.bottom, Theme.Space.s16)
                    .accessibilityElement(children: .combine)

                    CardStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Title").swissLabel()
                            HStack {
                                TextField("Title", text: $model.countdown.title)
                                    .font(.headline)
                                    .foregroundStyle(Theme.ink)
                                Image(systemName: "pencil").foregroundStyle(Theme.inkMuted).accessibilityHidden(true)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        RowDivider()
                        CardRow(title: "Date", subtitle: "\(model.countdown.daysLeft()) days left") {
                            DatePicker("Target date", selection: $model.countdown.targetDate, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                                .labelsHidden()
                        }
                    }

                    SectionLabel(text: "Category")
                    FlowLayout(spacing: 8, lineSpacing: 0) {
                        ForEach(CountdownCategory.allCases) { c in
                            ChipView(title: c.title, isSelected: model.countdown.category == c) { model.countdown.category = c }
                        }
                    }

                    SectionLabel(text: "On the Lock Screen")
                    CardStack {
                        CardRow(title: "Countdown ring", subtitle: "Widget under the clock") {
                            Toggle("Countdown ring", isOn: $model.showsCountdownRing).labelsHidden().toggleStyle(SwissToggleStyle())
                        }
                        RowDivider()
                        CardRow(title: "Live Activity", subtitle: "Color banner, up to 8 h") {
                            Toggle("Live Activity", isOn: $model.showsLiveActivity).labelsHidden().toggleStyle(SwissToggleStyle())
                        }
                        RowDivider()
                        CardRow(title: "Date line", subtitle: "Above the clock") {
                            Toggle("Date line", isOn: $model.showsInlineDate).labelsHidden().toggleStyle(SwissToggleStyle())
                        }
                    }

                    SectionLabel(text: "Calendar & Reminders")
                    CardStack {
                        CardRow(title: calendarStatus.title, subtitle: calendarStatus.detail) {
                            if calendarStatus.connected {
                                Image(systemName: "checkmark").foregroundStyle(Theme.ink).accessibilityLabel("Connected")
                            } else {
                                NavTextButton(title: "Connect") {
                                    Task {
                                        await CalendarSnapshotService.requestAccessAndRefresh(model: model)
                                        calendarStatus = CalendarSnapshotService.statusText
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s16)
                .padding(.bottom, Theme.Space.s32)
            }
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    private func save() {
        model.publishToWidgets()
        if model.showsLiveActivity {
            Task { await CountdownActivityController.start(countdown: model.countdown) }
        }
        dismiss()
    }
}
