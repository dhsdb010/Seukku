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
            VStack(spacing: 0) {
                HStack {
                    Text("✿ Today: \(prompt)").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(.white.opacity(0.16)))
                    Spacer()
                    Text(String(format: "%d:%02d", secondsLeft / 60, secondsLeft % 60))
                        .font(.numeral(15)).foregroundStyle(.white).monospacedDigit()
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.accentPink))
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)

                viewfinder
                    .frame(maxWidth: .infinity)
                    .frame(height: 560)
                    .clipped()
                    .padding(.top, 12)
                    .overlay { if step == .processing { ProgressView("Cutting it out…").tint(.white).foregroundStyle(.white) } }

                Text(errorText ?? "Center one object — Seukku cuts it out for you, right on your phone.")
                    .font(.system(size: 14)).foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)
                    .padding(.top, 16)

                Spacer(minLength: 8)

                HStack {
                    Button { dismiss() } label: {
                        RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.12)).frame(width: 48, height: 48)
                            .overlay(StickerView(.star, tint: Theme.butter).padding(6))
                    }
                    .accessibilityLabel("Close camera")
                    Spacer()
                    Button(action: shutter) {
                        Circle().stroke(.white, lineWidth: 4).frame(width: 78, height: 78)
                            .overlay(Circle().fill(.white).frame(width: 64, height: 64))
                    }
                    .accessibilityLabel("Take photo")
                    .disabled(step == .processing)
                    Spacer()
                    Circle().fill(.white.opacity(0.12)).frame(width: 48, height: 48)
                        .overlay(Image(systemName: "camera.rotate").foregroundStyle(.white))
                }
                .padding(.horizontal, 48)
                .padding(.bottom, 20)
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

    private func makeSticker(from image: UIImage) async {
        step = .processing
        do {
            cutout = try await StickerCutoutService().makeSticker(from: image)
            step = .cutout
        } catch {
            errorText = "Couldn't find one clear object. Try again with a plain background."
            step = .camera
        }
    }

    // MARK: 07 Sticker Cutout
    private var result: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.24, green: 0.2, blue: 0.3), Color(red: 0.12, green: 0.1, blue: 0.14)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { dismiss() } label: { Image(systemName: "xmark").font(.system(size: 18, weight: .medium)).foregroundStyle(.white).frame(width: 44, height: 44) }
                        .accessibilityLabel("Close")
                    Spacer()
                }
                .padding(.horizontal, 16)

                ZStack {
                    Circle().fill(Theme.accentPink.opacity(0.35)).frame(width: 300, height: 300).blur(radius: 60)
                    Group {
                        if let cutout {
                            Image(uiImage: cutout).resizable().scaledToFit()
                        } else {
                            StickerView(.mug, tint: Theme.snapBlue)
                        }
                    }
                    .frame(width: 240, height: 240)
                    .rotationEffect(.degrees(-6))
                    ForEach(Array([(-130.0, -100.0), (120.0, -60.0), (110.0, 120.0), (-115.0, 110.0)].enumerated()), id: \.offset) { i, p in
                        Text(i.isMultiple(of: 2) ? "✧" : "✦").font(.system(size: i.isMultiple(of: 2) ? 28 : 22)).foregroundStyle(Theme.butter).offset(x: p.0, y: p.1)
                    }
                }
                .frame(height: 380)
                .padding(.top, 40)

                VStack(spacing: 6) {
                    Text("Sticker #\(model.stickers.count + 1) ✿").font(.handwritten(36)).foregroundStyle(.white)
                    Text("\(Date.now.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())) · “\(prompt)”")
                        .font(.system(size: 15)).foregroundStyle(.white.opacity(0.75))
                    Label("Cut out on-device · never uploaded", systemImage: "lock.fill")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(.white.opacity(0.85))
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Capsule().fill(.white.opacity(0.12)))
                }
                Spacer()
                VStack(spacing: 12) {
                    PrimaryButton(title: "Place on my Lock Screen", fill: Theme.accentPink) { save(place: true) }
                    GhostButton(title: "Save to Sticker Book", onDark: true) { save(place: false) }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
    }

    private func save(place: Bool) {
        let sticker = CollectedSticker(shape: .mug, tint: "snapBlue", date: .now, prompt: prompt)
        model.stickers.insert(sticker, at: 0)
        model.snapStreak += 1
        if place {
            if let cutout, let data = cutout.pngData() {
                let id = UUID()
                try? data.write(to: SharedStore.shared.stickerURL(id))
                model.addLayer(.collected(stickerID: id), width: 0.27)
            } else {
                model.addLayer(.starter(.mug, tint: "snapBlue"), width: 0.27)
            }
        }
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
