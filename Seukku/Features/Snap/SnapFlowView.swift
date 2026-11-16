import Combine
import SwiftUI
import SeukkuKit

/// 06 Quick Camera → 07 Sticker Cutout.
/// The camera is a system picker for now; in the Simulator (no camera) the shutter uses a sample object.
struct SnapFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var startAtCutout = false

    @State private var step: Step

    init(startAtCutout: Bool = false) {
        self.startAtCutout = startAtCutout
        _step = State(initialValue: startAtCutout ? .cutout : .camera)
    }
    @State private var showPicker = false
    @State private var cutout: UIImage?
    @State private var photo: UIImage?
    @State private var cutoutKind: StickerCutout.Kind?
    @State private var subjectCount = 0
    @State private var errorText: String?
    @State private var secondsLeft = 5 * 60
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    enum Step { case camera, processing, cutout }

    private var prompt: String { SnapScheduler.prompt(for: .now) }

    var body: some View {
        Group {
            switch step {
            case .camera, .processing: camera
            case .cutout: result
            }
        }
        .onReceive(timer) { _ in if secondsLeft > 0 { secondsLeft -= 1 } }
        .sheet(isPresented: $showPicker) {
            CameraPicker { image in Task { await makeSticker(from: image) } }
                .ignoresSafeArea()
        }
    }

    // MARK: 06 Quick Camera
    private var camera: some View {
        ZStack {
            Color(red: 0.04, green: 0.04, blue: 0.05).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                // ✕ on column 1, timer on column 6 (the one accent on this screen).
                GridNavBar(title: "", tint: .white) {
                    NavIconButton(systemImage: "xmark", label: "Close camera", tint: .white) { dismiss() }
                } trailing: {
                    Text(String(format: "%d:%02d", secondsLeft / 60, secondsLeft % 60))
                        .font(.numeral(15)).monospacedDigit().foregroundStyle(.white)
                        .padding(.horizontal, 12).frame(minHeight: 32)
                        .background(Capsule().fill(Theme.accentPink))
                        .accessibilityLabel("\(secondsLeft / 60) minutes \(secondsLeft % 60) seconds left")
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("Today's prompt").swissLabel(onDark: true)
                    Text(prompt).font(.swissTitle).foregroundStyle(.white)
                }
                .padding(.horizontal, Grid.margin)
                .padding(.top, Theme.Space.s8)

                viewfinder
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: 520)
                    .clipped()
                    .padding(.top, Theme.Space.s16)
                    .overlay { if step == .processing { ProgressView("Cutting it out…").tint(.white).foregroundStyle(.white) } }

                Text(errorText ?? "Center one object. Seukku cuts it out on your phone.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, Grid.margin)
                    .padding(.top, Theme.Space.s12)

                Spacer(minLength: Theme.Space.s8)

                // Shutter centered (focus moment); flip camera on column 6.
                ZStack {
                    Button(action: shutter) {
                        Circle().stroke(.white, lineWidth: 4).frame(width: 78, height: 78)
                            .overlay(Circle().fill(.white).frame(width: 64, height: 64))
                    }
                    .accessibilityLabel("Take photo")
                    .disabled(step == .processing)
                    HStack {
                        Spacer()
                        Image(systemName: "camera.rotate").font(.system(size: 20)).foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .accessibilityLabel("Flip camera")
                    }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.bottom, Theme.Space.s16)
            }
        }
    }

    /// Placeholder scene standing in for the live camera feed (matches the Figma frame).
    private var viewfinder: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.42, green: 0.36, blue: 0.32), Color(red: 0.2, green: 0.17, blue: 0.15)], startPoint: .top, endPoint: .bottom)
            VStack { Spacer(); Color(red: 0.55, green: 0.42, blue: 0.3).frame(height: 200) }
            StickerShape(.mug).fill(Theme.snapBlue, style: FillStyle(eoFill: true)).frame(width: 200, height: 200).offset(y: 30)
            FocusBrackets().stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round)).padding(.horizontal, 60).padding(.vertical, 30)
        }
    }

    private func shutter() {
        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            showPicker = true
        } else {
            // Simulator: no camera and Vision masks are unreliable — use the sample cutout.
            step = .processing
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                cutout = nil
                step = .cutout
            }
        }
    }

    /// On-device cutout. It always returns a sticker: an object, a person, straightened paper, or a shape crop.
    private func makeSticker(from image: UIImage, mode: StickerCutoutService.Mode = .auto) async {
        photo = image
        if step != .cutout { step = .processing }   // switching shapes stays on the result screen
        do {
            let result = try await StickerCutoutService().cutout(from: image, options: .init(mode: mode))
            cutout = result.image
            cutoutKind = result.kind
            subjectCount = result.subjectCount
            errorText = nil
            step = .cutout
        } catch {
            errorText = "Couldn't read that photo. Try taking it again."
            step = .camera
        }
    }

    /// One line under the sticker that says how it was made.
    private var cutoutNote: String? {
        switch cutoutKind {
        case .shape(let style): "No clear object, so it's a \(style.displayName.lowercased()) sticker. Pick a shape:"
        case .document: "Paper spotted. Straightened it for you."
        case .person, .subject: subjectCount > 1 ? "Found \(subjectCount) things. Used the biggest one." : nil
        case nil: nil
        }
    }

    private var currentShape: StickerShapeStyle? {
        if case .shape(let style) = cutoutKind { return style }
        return nil
    }

    // MARK: 07 Sticker Cutout
    private var result: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.24, green: 0.2, blue: 0.3), Color(red: 0.12, green: 0.1, blue: 0.14)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                GridNavBar(title: "", tint: .white) {
                    NavIconButton(systemImage: "xmark", label: "Close", tint: .white) { dismiss() }
                }

                // The sticker stays centered: this is the screen's single focus moment.
                ZStack {
                    Circle().fill(Theme.accentPink.opacity(0.3)).frame(width: 300, height: 300).blur(radius: 60)
                    Group {
                        if let cutout {
                            Image(uiImage: cutout).resizable().scaledToFit()
                        } else {
                            StickerView(.mug, tint: Theme.snapBlue)
                        }
                    }
                    .frame(width: 240, height: 240)
                    .rotationEffect(.degrees(-6))
                    .accessibilityLabel("Your new sticker")
                }
                .frame(maxWidth: .infinity)
                .frame(height: 360)
                .padding(.top, Theme.Space.s24)

                // Text block goes back to flush-left on the grid.
                VStack(alignment: .leading, spacing: 6) {
                    Text("Sticker #\(model.stickers.count + 1)").swissLabel(onDark: true)
                    Text(prompt.prefix(1).uppercased() + prompt.dropFirst()).font(.swissDisplay).foregroundStyle(.white)
                    Label("\(Date.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · Cut out on your phone, never uploaded",
                          systemImage: "lock.fill")
                        .font(.footnote).foregroundStyle(.white.opacity(0.75))
                    if let cutoutNote {
                        Text(cutoutNote).font(.footnote).foregroundStyle(.white.opacity(0.9))
                            .padding(.top, Theme.Space.s8)
                    }
                    if let currentShape, let photo {
                        HStack(spacing: Theme.Space.s8) {
                            ForEach(StickerShapeStyle.allCases, id: \.self) { style in
                                ChipView(title: style.displayName, isSelected: style == currentShape) {
                                    Task { await makeSticker(from: photo, mode: .shape(style)) }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Grid.margin)

                Spacer()

                VStack(spacing: Theme.Space.s12) {
                    PrimaryButton(title: "Place on Lock Screen", fill: .white, foreground: Theme.ink) { save(place: true) }
                    GhostButton(title: "Save to Sticker Book", onDark: true) { save(place: false) }
                }
                .padding(.horizontal, Grid.margin)
                .padding(.bottom, Theme.Space.s16)
            }
        }
    }

    private func save(place: Bool) {
        // Always keep the real cutout in the Sticker Book; placing reuses the same image.
        let imageID = model.addSnapSticker(image: cutout, prompt: prompt)
        if place {
            model.addLayer(imageID.map { .collected(stickerID: $0) } ?? .starter(.mug, tint: "snapBlue"), width: 0.27)
        }
        model.publishToWidgets()
        dismiss()
    }
}

struct FocusBrackets: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let l: CGFloat = 22
        for (corner, dx, dy) in [(CGPoint(x: r.minX, y: r.minY), 1.0, 1.0), (CGPoint(x: r.maxX, y: r.minY), -1.0, 1.0),
                                 (CGPoint(x: r.minX, y: r.maxY), 1.0, -1.0), (CGPoint(x: r.maxX, y: r.maxY), -1.0, -1.0)] {
            p.move(to: CGPoint(x: corner.x, y: corner.y + dy * l))
            p.addLine(to: corner)
            p.addLine(to: CGPoint(x: corner.x + dx * l, y: corner.y))
        }
        return p
    }
}

/// Minimal UIKit camera wrapper. A custom AVFoundation camera replaces this at T-39.
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { parent.dismiss() }
    }
}
