import SwiftUI
import SeukkuKit

/// 04 Countdown & Widgets — edit the countdown and choose what shows on the Lock Screen.
struct CountdownEditorView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var calendarStatus = CalendarSnapshotService.statusText

    var body: some View {
        @Bindable var model = model
        ScrollView {
            VStack(spacing: 10) {
                CardStack {
                    HStack {
                        TextField("Title", text: $model.countdown.title)
                            .font(.system(size: 16, weight: .medium))
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    RowDivider()
                    CardRow(title: "Target date", subtitle: "\(model.countdown.dLabel()) · \(model.countdown.daysLeft()) days left") {
                        DatePicker("", selection: $model.countdown.targetDate, in: Date.now..., displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                    }
                }

                SectionLabel(text: "CATEGORY  ·  drives template & word ideas").padding(.top, 6)
                HStack(spacing: 8) {
                    ForEach(CountdownCategory.allCases) { c in
                        ChipView(title: c.title, isSelected: model.countdown.category == c) { model.countdown.category = c }
                    }
                    Spacer(minLength: 0)
                }

                SectionLabel(text: "PREVIEW ON LOCK SCREEN").padding(.top, 6)
                HStack(spacing: 10) {
                    if model.showsCountdownRing {
                        CountdownRingView(value: model.countdown.dLabel(), label: model.countdown.category.title.uppercased(), progress: model.countdown.progress())
                    }
                    RectWidgetView(header: "TODAY · \(model.todos.filter { !$0.isDone }.count) left") {
                        ForEach(model.todos.prefix(2)) { t in
                            Text("\(t.isDone ? "◉" : "○")  \(t.title)").font(.system(size: 14, weight: t.isDone ? .regular : .semibold)).opacity(t.isDone ? 0.6 : 1)
                        }
                    }
                    CountdownRingView(value: "\(model.snapStreak)", label: "SNAPS", progress: Double(model.snapStreak % 7) / 7)
                }
                .frame(maxWidth: .infinity)
                .padding(14)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.examGradient))

                SectionLabel(text: "SHOW ON LOCK SCREEN").padding(.top, 6)
                CardStack {
                    CardRow(title: "Countdown ring widget", subtitle: "Small circle under the clock") {
                        Toggle("", isOn: $model.showsCountdownRing).toggleStyle(MintToggleStyle())
                    }
                    RowDivider()
                    CardRow(title: "Live Activity banner", subtitle: "Color countdown + today's sticker. Lasts up to 8 h — tap the widget to restart.") {
                        Toggle("", isOn: $model.showsLiveActivity).toggleStyle(MintToggleStyle())
                    }
                    RowDivider()
                    CardRow(title: "Inline date line", subtitle: "Above the clock") {
                        Toggle("", isOn: $model.showsInlineDate).toggleStyle(MintToggleStyle())
                    }
                }

                SectionLabel(text: "CALENDAR & REMINDERS").padding(.top, 6)
                CardStack {
                    CardRow(title: calendarStatus.title, subtitle: calendarStatus.detail) {
                        if calendarStatus.connected {
                            Image(systemName: "checkmark").foregroundStyle(Theme.ink)
                        } else {
                            Button("Connect") {
                                Task {
                                    await CalendarSnapshotService.requestAccessAndRefresh(model: model)
                                    calendarStatus = CalendarSnapshotService.statusText
                                }
                            }
                            .font(.system(size: 15, weight: .semibold))
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Theme.studioBackground.ignoresSafeArea())
        .navigationTitle("Countdown")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    model.publishToWidgets()
                    if model.showsLiveActivity {
                        Task { await CountdownActivityController.start(countdown: model.countdown) }
                    }
                    dismiss()
                }
                .fontWeight(.semibold)
                .foregroundStyle(Theme.accentPink)
            }
        }
    }
}
