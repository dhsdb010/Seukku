import SceneKit
import UIKit

/// 3D collectibles (design/FOCUS_PLAN.md §4). The Lock Screen only takes a flat wallpaper image, so a 3D
/// object goes on it as a rendered sticker: the user turns it to the pose they like in the app, and that
/// view is rendered to a transparent PNG like any other sticker layer.
public enum Collectible3D: String, Codable, CaseIterable, Sendable {
    case knight

    public enum Finish: String, Codable, CaseIterable, Sendable {
        case chrome, matteBlack, porcelain
        public var title: String {
            switch self {
            case .chrome: "Chrome"
            case .matteBlack: "Matte black"
            case .porcelain: "Porcelain"
            }
        }
    }

    /// Renders the object on a transparent background. `yaw` turns it around its vertical axis (degrees).
    @MainActor
    public func render(finish: Finish, yaw: Double = 35, pitch: Double = -8, size: CGSize = CGSize(width: 512, height: 512)) -> UIImage? {
        let scene = SCNScene()
        scene.background.contents = UIColor.clear
        scene.lightingEnvironment.contents = Self.studioEnvironment()
        scene.lightingEnvironment.intensity = finish == .chrome ? 1.6 : 1.1

        let model = SCNNode(geometry: geometry())
        model.geometry?.firstMaterial = material(finish)
        model.pivot = SCNMatrix4MakeTranslation(50, 80, 0)          // centre of the 100 × 160 profile
        let holder = SCNNode()
        holder.addChildNode(model)
        holder.eulerAngles = SCNVector3(Float(pitch * .pi / 180), Float(yaw * .pi / 180), 0)
        scene.rootNode.addChildNode(holder)

        let key = SCNNode(); key.light = SCNLight(); key.light?.type = .directional; key.light?.intensity = 900
        key.eulerAngles = SCNVector3(-0.7, 0.6, 0)
        scene.rootNode.addChildNode(key)
        let fill = SCNNode(); fill.light = SCNLight(); fill.light?.type = .ambient; fill.light?.intensity = 250
        scene.rootNode.addChildNode(fill)

        let camera = SCNNode(); camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 30
        camera.camera?.zNear = 10
        camera.camera?.zFar = 1000              // the default (100) would clip a model 360 away
        camera.position = SCNVector3(0, 0, 360)
        scene.rootNode.addChildNode(camera)

        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        renderer.autoenablesDefaultLighting = false
        return renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
    }

    /// An original stylised knight: a side profile (100 × 160, facing left) extruded with a soft chamfer.
    private func geometry() -> SCNGeometry {
        let pts: [(CGFloat, CGFloat)] = [
            (8, 0), (92, 0), (92, 12), (82, 17),                               // base
            (84, 38), (91, 45), (86, 52), (92, 60), (87, 67), (92, 76),        // notched mane down the back
            (86, 84), (90, 94), (84, 102), (86, 112), (78, 122),
            (70, 134), (62, 152), (54, 140), (46, 150), (40, 134),             // two ears
            (26, 122), (10, 108), (6, 96), (18, 90),                           // forehead, nose, mouth
            (32, 94), (44, 86), (40, 68), (30, 50), (22, 30), (18, 17), (8, 12),  // jaw, chest, base
        ]
        let path = UIBezierPath()
        path.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
        for p in pts.dropFirst() { path.addLine(to: CGPoint(x: p.0, y: p.1)) }
        path.close()
        path.flatness = 0.2
        let shape = SCNShape(path: path, extrusionDepth: 34)
        shape.chamferRadius = 4
        shape.chamferMode = .both
        return shape
    }

    private func material(_ finish: Finish) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        switch finish {
        case .chrome:
            m.diffuse.contents = UIColor(white: 0.85, alpha: 1)
            m.metalness.contents = 1.0
            m.roughness.contents = 0.28
        case .matteBlack:
            m.diffuse.contents = UIColor(white: 0.04, alpha: 1)
            m.metalness.contents = 0.0
            m.roughness.contents = 0.75
        case .porcelain:
            m.diffuse.contents = UIColor(white: 0.96, alpha: 1)
            m.metalness.contents = 0.0
            m.roughness.contents = 0.35
        }
        return m
    }

    /// A soft studio gradient for reflections (light above, dark below), drawn so no image asset is needed.
    private static func studioEnvironment() -> UIImage {
        let size = CGSize(width: 512, height: 256)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(white: 1, alpha: 1).cgColor, UIColor(white: 0.55, alpha: 1).cgColor, UIColor(white: 0.08, alpha: 1).cgColor]
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 0.5, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            UIColor(white: 1, alpha: 0.9).setFill()
            ctx.cgContext.fill(CGRect(x: 300, y: 20, width: 120, height: 40))     // a softbox highlight
        }
    }
}
