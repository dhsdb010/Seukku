import Combine
import PhotosUI
import SwiftUI
import SeukkuKit

/// 06 Quick Camera (E1 Capture: Camera / Photos) → E2 Edit zone → 07 Sticker result.
/// The camera is a system picker for now; in the Simulator (no camera) the shutter uses a sample photo.
struct SnapFlowView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    var startAtCutout = false
    /// Called after "Save to Sticker Book", so the flow ends on the Sticker Book (wireflow lane C).
    var onSavedToBook: (() -> Void)? = nil

    @State private var step: Step

    init(startAtCutout: Bool = false, onSavedToBook: (() -> Void)? = nil) {
        self.startAtCutout = startAtCutout
        self.onSavedToBook = onSavedToBook
        _step = State(initialValue: startAtCutout ? .cutout : .camera)
    }
    @State private var showPicker = false
    @State private var cutout: UIImage?
    @State private var photo: UIImage?
    @State private var cutoutKind: StickerCutout.Kind?
    @State private var subjectCount = 0
    @State private var source: StickerSource?
    @State private var tab: CaptureTab = .camera
    @State private var photoItem: PhotosPickerItem?
    @State private var errorText: String?
    @State private var secondsLeft = 5 * 60
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    enum Step { case camera, processing, edit, cutout }
    enum CaptureTab: String, CaseIterable { case camera = "Camera", photos = "Photos" }

    private var prompt: String { SnapScheduler.prompt(for: .now) }

    var body: some View {
        Group {
            switch step {
            case .camera, .processing: camera
            case .edit:
                if let photo, let source {
                    StickerEditorView(photo: photo, source: source, onBack: { step = .camera }) { image, kind, count in
                        cutout = image
                        cutoutKind = kind
                        subjectCount = count
                        step = .cutout
                    }
                } else {
                    camera
                }
            case .cutout: result
            }
        }
        .onReceive(timer) { _ in if secondsLeft > 0 { secondsLeft -= 1 } }
        .sheet(isPresented: $showPicker) {
            CameraPicker { image in Task { await makeSticker(from: image) } }
                .ignoresSafeArea()
        }
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            // Show "Cutting it out…" straight away: loading a full-size photo can take several seconds.
            step = .processing
            Task {
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await makeSticker(from: image)
                } else {
                    errorText = "Couldn't open that photo. Try another one."
                    step = .camera
                }
                photoItem = nil
            }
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

                captureTabs
                    .frame(maxWidth: .infinity)
                    .padding(.top, Theme.Space.s12)

                Group {
                    if tab == .camera {
                        viewfinder
                    } else {
                        // The system picker as a sheet: the inline style dismissed this whole cover on selection.
                        PhotosPicker(selection: $photoItem, matching: .images, photoLibrary: .shared()) {
                            VStack(spacing: Theme.Space.s12) {
                                Image(systemName: "photo.on.rectangle.angled").font(.system(size: 40, weight: .light))
                                Text("Choose a photo").font(.headline)
                                Text("Seukku only sees the photo you pick.").font(.footnote).foregroundStyle(.white.opacity(0.6))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(RoundedRectangle(cornerRadius: 20).fill(.white.opacity(0.08)))
                            .padding(.horizontal, Grid.margin)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(maxHeight: 480)
                .clipped()
                .padding(.top, Theme.Space.s12)
                .overlay { if step == .processing { ProgressView("Cutting it out…").tint(.white).foregroundStyle(.white)
                    .padding(12).background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 12)) } }

                Text(errorText ?? "One object, plain background. You can fix the edges on the next screen.")
                    .font(.footnote).foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, Grid.margin)
                    .padding(.top, Theme.Space.s12)

                Spacer(minLength: Theme.Space.s8)

                // Shutter centered (focus moment); flip camera on column 6.
                if tab == .camera { ZStack {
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
                .padding(.bottom, Theme.Space.s16) }
            }
        }
    }

    /// Camera / Photos segmented control (E1).
    private var captureTabs: some View {
        HStack(spacing: 2) {
            ForEach(CaptureTab.allCases, id: \.self) { t in
                Button { tab = t } label: {
                    Text(t.rawValue).font(.footnote.weight(.semibold))
                        .foregroundStyle(tab == t ? .black : .white)
                        .frame(width: 96, height: 30)
                        .background(Capsule().fill(tab == t ? .white : .clear))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == t ? .isSelected : [])
            }
        }
        .padding(2)
        .background(Capsule().fill(.white.opacity(0.14)))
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
            // Simulator: no camera, so the shutter "takes" the placeholder scene.
            Task { await makeSticker(from: samplePhoto()) }
        }
    }

    /// The viewfinder placeholder as a photo, for the Simulator's shutter.
    private func samplePhoto() -> UIImage {
        let renderer = ImageRenderer(content: viewfinder.frame(width: 600, height: 760))
        renderer.scale = 1
        return renderer.uiImage ?? UIImage()
    }

    /// On-device cutout (the slow, Vision step). The edit zone styles the result.
    /// It always finds something: an object, a person, straightened paper, or a shape crop.
    private func makeSticker(from image: UIImage) async {
        photo = image
        step = .processing
        do {
            source = try await StickerCutoutService().source(from: image)
            errorText = nil
            step = .edit
        } catch {
            errorText = "Couldn't read that photo. Try taking it again."
            step = .camera
        }
    }

    /// One line under the sticker that says how it was made.
    private var cutoutNote: String? {
        switch cutoutKind {
        case .shape(let style): "A \(style.displayName.lowercased()) sticker, made from your photo."
        case .document: "Paper spotted. Straightened it for you."
        case .person, .subject: subjectCount > 1 ? "Found \(subjectCount) things. Used the biggest one." : nil
        case nil: nil
        }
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
        if !place { onSavedToBook?() }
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
