import SwiftUI
import SeukkuKit

// The day agenda and week strip (Figma "01 Home · v0.9 · calendar block", "G5 v2 · Calendar").

struct AgendaList: View {
    var items: [AgendaItem]
    var onStart: (AgendaItem) -> Void
    var onOpen: (AgendaItem) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                Button { onOpen(item) } label: {
                    HStack(alignment: .center, spacing: 0) {
                        Text(item.time).font(.system(size: 13, weight: .bold)).foregroundStyle(MTA.ink)
                            .lineLimit(1).minimumScaleFactor(0.8)
                            .frame(width: 72, alignment: .leading)
                        RoundedRectangle(cornerRadius: 2).fill(item.state == .missed ? Color(hex: "BDBDBD") : item.tint)
                            .frame(width: 4, height: 36)
                            .padding(.trailing, 10)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(MTA.ink)
                            Text(item.subtitle).font(.system(size: 13)).foregroundStyle(MTA.inkSoft)
                        }
                        .lineLimit(1)
                        Spacer(minLength: 8)
                        if item.state == .startable {
                            Button { onStart(item) } label: {
                                Text("Start").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                                    .padding(.horizontal, 14).frame(height: 30).background(Capsule().fill(MTA.newBlue))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 60)
                    .overlay(alignment: .top) { if i > 0 { Rectangle().fill(MTA.divider).frame(height: 1).padding(.horizontal, 16) } }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

/// One day circle, coloured by what the day holds (done, missed, today, planned, deadline, selected).
struct DayDot: View {
    var day: Date
    var mark: AppModel.DayMark
    var selected = false
    var size: CGFloat = 36

    var body: some View {
        let (fill, ring, ink) = colors
        Text("\(Calendar.current.component(.day, from: day))")
            .font(.system(size: 14, weight: .semibold)).foregroundStyle(ink)
            .frame(width: size, height: size)
            .background(Circle().fill(fill))
            .overlay(Circle().stroke(ring, lineWidth: mark == .deadline && !selected ? 2 : 1))
    }

    private var colors: (Color, Color, Color) {
        if selected { return (.black, .black, .white) }
        return switch mark {
        case .done: (Color(hex: "1F8F3A"), Color(hex: "1F8F3A"), .white)
        case .missed: (Color(hex: "D9D9D9"), Color(hex: "D9D9D9"), MTA.inkSoft)
        case .today: (MTA.newBlue, MTA.newBlue, .white)
        case .deadline: (.white, MTA.red, MTA.red)
        case .planned: (.white, .black, .black)
        case .none: (.white, Color(hex: "E0E0E0"), MTA.inkSoft)
        }
    }
}

/// The colour key under the calendar.
struct DayLegend: View {
    var body: some View {
        HStack(spacing: 10) {
            item(Color(hex: "1F8F3A"), Color(hex: "1F8F3A"), "done")
            item(Color(hex: "D9D9D9"), Color(hex: "D9D9D9"), "missed")
            item(MTA.newBlue, MTA.newBlue, "today")
            item(.white, .black, "planned")
            item(.white, MTA.red, "deadline")
            item(.black, .black, "selected")
        }
        .font(.system(size: 11, weight: .medium))
        .foregroundStyle(MTA.inkSoft)
        .lineLimit(1).minimumScaleFactor(0.8)
    }

    private func item(_ fill: Color, _ ring: Color, _ label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(fill).overlay(Circle().stroke(ring, lineWidth: 1.5)).frame(width: 10, height: 10)
            Text(label)
        }
    }
}
