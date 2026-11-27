import SwiftUI
import SeukkuKit

// Plain SwiftUI views shared by the widget extension and the in-app Lock Screen preview,
// so what the Studio shows matches what WidgetKit draws. Sizes are in Lock Screen points.

/// accessoryCircular: countdown ring.
struct CountdownRingView: View {
    var value: String
    var label: String
    var progress: Double

    var body: some View {
        ZStack {
            Circle().stroke(.white.opacity(0.3), lineWidth: 5)
            Circle().trim(from: 0, to: progress)
                .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(value).font(.numeral(17)).minimumScaleFactor(0.6)
                Text(label).font(.system(size: 9, weight: .semibold)).opacity(0.8)
            }
            .foregroundStyle(.white)
        }
        .padding(4)
        .frame(width: 72, height: 72)
    }
}

/// accessoryRectangular: three short lines (next event / to-dos).
struct RectWidgetView<Content: View>: View {
    var header: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(header).font(.system(size: 11, weight: .semibold)).opacity(0.75)
            content
        }
        .foregroundStyle(.white)
        .lineLimit(1)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(width: 158, height: 72)
        .background(RoundedRectangle(cornerRadius: 14).fill(.white.opacity(0.18)))
    }
}

struct NextEventLines: View {
    var event: EventSnapshot?
    var body: some View {
        if let event {
            Text(event.title).font(.system(size: 15, weight: .bold))
            Text(event.detail).font(.system(size: 12)).opacity(0.75)
        } else {
            Text("No more events").font(.system(size: 15, weight: .bold))
            Text("Enjoy your day ✿").font(.system(size: 12)).opacity(0.75)
        }
    }
}

/// "NEXT · 2:00 PM"
func nextEventHeader(_ event: EventSnapshot?) -> String {
    guard let event else { return "TODAY" }
    return "NEXT · " + event.start.formatted(date: .omitted, time: .shortened)
}
