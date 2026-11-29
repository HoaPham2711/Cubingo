import RealityKit
import simd
import SwiftUI
import UIKit

/// Khối 3D bằng RealityKit (`RealityView`, camera ảo). Chỉ MỘT `Cube3DView` được sống trong một navigation stack:
/// `RealityView` thứ hai bị che (màn trước vẫn giữ trong stack) làm view trên cùng không vẽ. Luôn dừng ở `state`; có `animation` mới ⇒ dựng trạng thái
/// trước bước rồi quay lớp tới `state`. Góc nhìn chuẩn lệch 35° sang R, nâng 30° (thấy U, F, R); kéo để xoay xem,
/// thả ra tự về.
struct Cube3DView: View {
    let state: PuzzleState
    let palette: CubePalette
    let animation: PuzzleAnimation?
    let speed: PrefsSpeed
    let highlight: PuzzleMove?
    /// Tư thế cả khối (màn quét / quét kiểm tra); `nil` = góc nhìn chuẩn.
    let pose: Cube3DPose?
    /// Màu thô cho từng ô (đè bảng màu).
    let paint: Cube3DPaint?
    /// Mặt có viền phát sáng (khung khối).
    let glow: PuzzleFace?
    let effect: Cube3DEffect?
    /// Ô đánh dấu đỏ liên tục (ô lệch khi kiểm tra).
    let marked: Set<Int>
    let accessibilityText: String?
    /// Đổi ⇒ hoạt ảnh đang chạy dừng NGAY ở `state` (Pause của tự chạy).
    let stopToken: Int
    /// Kiểu màu của khối thật: carbon ⇒ ô đen viền màu.
    let style: ScanStyle
    let onAnimationEnd: () -> Void

    init(state: PuzzleState, palette: CubePalette, animation: PuzzleAnimation?, speed: PrefsSpeed,
         highlight: PuzzleMove?, pose: Cube3DPose? = nil, paint: Cube3DPaint? = nil, glow: PuzzleFace? = nil,
         effect: Cube3DEffect? = nil, marked: Set<Int> = [], accessibilityText: String? = nil, stopToken: Int = 0,
         style: ScanStyle = .solid, onAnimationEnd: @escaping () -> Void = {}) {
        self.style = style
        self.state = state
        self.palette = palette
        self.animation = animation
        self.speed = speed
        self.highlight = highlight
        self.pose = pose
        self.paint = paint
        self.glow = glow
        self.effect = effect
        self.marked = marked
        self.accessibilityText = accessibilityText
        self.stopToken = stopToken
        self.onAnimationEnd = onAnimationEnd
    }

    @State private var controller = Cube3DController()

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            controller.install(in: content)
            sync(animated: false)
        } update: { _ in
            sync(animated: true)
        }
        // Kéo đi thẳng vào controller (không qua @State) ⇒ không dựng lại body/RealityView mỗi khung hình khi kéo.
        .gesture(
            DragGesture()
                .onChanged { controller.setDrag($0.translation) }
                .onEnded { _ in
                    controller.setDrag(.zero)
                    controller.resetView(duration: 0.4)
                }
        )
        // Camera lùi theo tỉ lệ khung: khung cao hơn rộng không làm khối tràn hai bên.
        .onGeometryChange(for: CGSize.self) { $0.size } action: { controller.fit($0) }
        .accessibilityElement()
        .accessibilityLabel(accessibilityText.map { Text($0) } ?? (state.kind == .pyraminx ? Text("3D puzzle") : Text("3D cube")))
    }

    private func sync(animated: Bool) {
        controller.update(state: state, palette: palette, animation: animation, speed: speed,
                          highlight: highlight, paint: paint, glow: glow, marked: marked, style: style,
                          onEnd: onAnimationEnd)
        controller.finish(token: stopToken, state: state, palette: palette, highlight: highlight)
        controller.setPose(pose, animated: animated)
        controller.play(effect)
    }
}

/// Giữ entity của khối giữa các lần SwiftUI cập nhật.
@MainActor
final class Cube3DController {
    private let world = Entity()
    /// Cha của `cubeRoot`, chỉ để lắc (không đụng tư thế / kéo xoay).
    private let shakeRoot = Entity()
    private let cubeRoot = Entity()
    private var shownPaint: Cube3DPaint??
    private var paint: Cube3DPaint?
    private var flashing: Set<Int> = []
    private var marked: Set<Int> = []
    private var shownMarked: Set<Int>?
    private var dragging = false
    /// Hướng khối lúc bắt đầu kéo — kéo xoay quanh hướng đang thấy (kể cả khi khối đang trôi về chỗ).
    private var dragBase: simd_quatf?
    private let camera = PerspectiveCamera()
    private var lastStopToken: Int?
    /// Số lần diễn lại động tác (test).
    private(set) var replaysPlayed = 0
    private var shownRGB: [Int: CubeRGB] = [:]
    private var poseOrientation = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
    private var poseToken: Int?
    private var poseTask: Task<Void, Never>?
    private var effectToken: Int?
    private var shakeTask: Task<Void, Never>?
    private var flashTask: Task<Void, Never>?
    /// Màu đang vẽ trên từng entity ô — chỉ gán lại vật liệu khi màu thật sự đổi (màu sống cập nhật ~15 lần/giây).
    private var entityRGB: [ObjectIdentifier: CubeRGB] = [:]
    /// Số lần gán vật liệu ô (test).
    private(set) var materialAssignments = 0
    private var glowFace: PuzzleFace?
    private var glowEntities: [PuzzleFace: Entity] = [:]
    private var glowTask: Task<Void, Never>?

    /// Màu ô chưa có màu (mặt chưa quét) — sáng hơn thân khối chút để vẫn thấy lưới ô.
    static let blankRGB = CubeRGB(r: 0.16, g: 0.16, b: 0.17)
    static let flashRGB = CubeRGB(r: 0.898, g: 0.282, b: 0.302)

    /// Màu đang vẽ của ô `index` (test).
    func displayedStickerRGB(_ index: Int) -> CubeRGB? { shownRGB[index] }

    /// Hướng đích của khối (góc nhìn chuẩn × tư thế), chưa tính kéo tay.
    var targetOrientation: simd_quatf { rest * poseOrientation }
    private var viewYaw = Cube3DController.yaw
    /// Góc nhìn chuẩn theo loại khối (3×3: lệch 35° sang R, nâng 30°; Pyraminx: thấy f + một phần r).
    private var baseYaw = Cube3DController.yaw
    private var basePitch = Cube3DController.pitch
    private var rest: simd_quatf {
        simd_quatf(angle: basePitch, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: viewYaw, axis: SIMD3(0, 1, 0))
    }

    /// `posed` = màn quét / quét kiểm tra (khối theo tư thế người dùng cầm): Pyraminx nhìn gần thẳng mặt đang quét để
    /// khối 3D khớp khung tam giác trên camera (thử máy 2026-11-29: góc 40° làm mặt quét trông xoay nghiêng).
    static func view(_ kind: PuzzleKind, posed: Bool = false) -> (yaw: Float, pitch: Float) {
        switch kind {
        case .cube3: return (yaw, pitch)
        case .pyraminx:
            let deg = Float.pi / 180
            return posed ? (-12 * deg, 6 * deg) : (-40 * deg, 20 * deg)
        }
    }

    /// Lần đặt tư thế gần nhất có tư thế (màn quét) không.
    private var posed = false
    private var pieceEntities: [Int: Entity] = [:]
    /// Lõi đen của mỗi sticker (chỉ bật ở kiểu carbon).
    private var coreEntities: [ModelEntity] = []
    private var style: ScanStyle = .solid
    /// Số lõi đen đang bật (test).
    var carbonCoreCount: Int { coreEntities.filter(\.isEnabled).count }

    private func setStyle(_ s: ScanStyle) {
        style = s
        for e in coreEntities { e.isEnabled = s == .carbon }
    }
    /// Theo id miếng, theo facelet gốc của sticker.
    private var stickerEntities: [Int: [Int: ModelEntity]] = [:]
    private var geometry: Puzzle3DGeometry?
    /// Trạng thái đang vẽ (miếng ở vị trí gốc).
    private var shown: PuzzleState?
    private var shownPalette: CubePalette?
    private var lastToken: Int?
    private var animating = false
    private var arrow: Entity?
    private var shownHighlight: PuzzleMove??
    private var installed = false
    private var animationTask: Task<Void, Never>?
    private var pivots: [Entity] = []

    /// Trạng thái khối đang hiện (test).
    var displayedFacelets: CubeFacelets? { shown?.cube }
    var displayedState: PuzzleState? { shown }

    static let yaw: Float = -35 * .pi / 180
    static let pitch: Float = 30 * .pi / 180
    static var restOrientation: simd_quatf {
        simd_quatf(angle: pitch, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0))
    }

    /// Gọi ở MỖI lần `RealityView` dựng content: SwiftUI có thể dựng lại `RealityView` mà vẫn giữ controller (@State)
    /// — cảnh phải được thêm vào content mới, không thì khối biến mất.
    func install(in content: RealityViewCameraContent) {
        if !installed {
            installed = true
            camera.camera.fieldOfViewInDegrees = 38
            camera.position = SIMD3(0, 0, Self.cameraDistance(for: .zero))
            world.addChild(camera)
            world.addChild(shakeRoot)
            shakeRoot.addChild(cubeRoot)
            cubeRoot.orientation = targetOrientation
        }
        content.add(world)
    }

    func update(state: PuzzleState, palette: CubePalette, animation: PuzzleAnimation?, speed: PrefsSpeed,
                highlight: PuzzleMove?, paint: Cube3DPaint? = nil, glow: PuzzleFace? = nil, marked: Set<Int> = [],
                style: ScanStyle = .solid, onEnd: @escaping () -> Void) {
        if pieceEntities.isEmpty || geometry?.kind != state.kind { build(state.kind) }
        setStyle(style)
        self.paint = paint
        self.marked = marked
        setGlow(glow)
        if let animation, animation.token != lastToken {
            lastToken = animation.token
            // Hoạt ảnh trước chưa xong (bấm Next/Back nhanh): huỷ, trả mọi khối con về gốc — không để lần hoàn tất cũ
            // vẽ đè trạng thái cũ lên trạng thái mới.
            cancelAnimation()
            let move = animation.reverse ? animation.move.inverse : animation.move
            let start = animation.reverse ? state.applying(animation.move) : state.applying(animation.move.inverse)
            // Đứng yên một nhịp với mũi tên của bước, rồi mới quay.
            show(start, palette: palette, highlight: animation.reverse ? nil : animation.move)
            animate(move, quarter: speed.quarterTurnSeconds, leadIn: speed.leadInSeconds) { [weak self] in
                guard let self else { return }
                self.show(state, palette: palette, highlight: highlight)
                onEnd()
            }
            return
        }
        guard !animating else { return }
        if shown != state || shownPalette != palette || shownHighlight != .some(highlight)
            || shownPaint != .some(paint) || shownMarked != marked {
            show(state, palette: palette, highlight: highlight)
        }
    }

    /// Khoảng lùi camera để khối (bán kính ~2,8 kể cả mũi tên) vừa khung. FOV 38° tính theo chiều cao ⇒ khung hẹp
    /// hơn cao thì lùi thêm theo tỉ lệ h/w.
    static func cameraDistance(for size: CGSize) -> Float {
        guard size.width > 0, size.height > 0 else { return 8.2 }
        return 8.2 * Float(max(1, size.height / size.width))
    }

    func fit(_ size: CGSize) {
        camera.position = SIMD3(0, 0, Self.cameraDistance(for: size))
    }

    var isAnimating: Bool { animating }
    /// Hướng khối đang hiện (test).
    var currentOrientation: simd_quatf { cubeRoot.orientation }

    /// `token` mới khi đang quay ⇒ bỏ phần còn lại, hiện ngay `state` (không gọi onEnd).
    func finish(token: Int, state: PuzzleState, palette: CubePalette, highlight: PuzzleMove?) {
        guard token != lastStopToken else { return }
        let first = lastStopToken == nil
        lastStopToken = token
        guard !first || token != 0, animating else { return }
        cancelAnimation()
        show(state, palette: palette, highlight: highlight)
    }

    func setDrag(_ t: CGSize) {
        dragging = t != .zero
        guard dragging else {
            dragBase = nil
            return
        }
        poseTask?.cancel()
        if dragBase == nil {
            // Dừng mọi lượt trôi đang chạy rồi lấy hướng đang thấy làm gốc.
            cubeRoot.stopAllAnimations()
            dragBase = cubeRoot.orientation
        }
        let q = simd_quatf(angle: Float(t.height) / 150, axis: SIMD3(1, 0, 0))
            * simd_quatf(angle: Float(t.width) / 150, axis: SIMD3(0, 1, 0))
        cubeRoot.orientation = q * (dragBase ?? targetOrientation)
    }

    func resetView(duration: TimeInterval) {
        var t = cubeRoot.transform
        t.rotation = targetOrientation
        cubeRoot.move(to: t, relativeTo: shakeRoot, duration: duration, timingFunction: .easeInOut)
    }

    // MARK: - Tư thế, viền sáng, hiệu ứng

    /// Đổi hướng ⇒ quay mượt; `token` mới + `replayFrom` ⇒ về tức thì `replayFrom` rồi diễn lại động tác.
    func setPose(_ p: Cube3DPose?, animated: Bool) {
        posed = p != nil
        let v = Self.view(geometry?.kind ?? .cube3, posed: posed)
        let viewChanged = v.yaw != baseYaw || v.pitch != basePitch
        baseYaw = v.yaw
        basePitch = v.pitch
        let p = p ?? Cube3DPose(orientation: simd_quatf(angle: 0, axis: SIMD3(0, 1, 0)), token: poseToken ?? 0)
        // Đang kéo tay ⇒ bỏ lượt diễn lại (không giật khối khỏi tay người dùng).
        let replay = p.token != poseToken && poseToken != nil && p.replayFrom != nil && !dragging
        let yaw = p.viewFromLeft ? -baseYaw : baseYaw
        let yawChanged = yaw != viewYaw || viewChanged
        viewYaw = yaw
        guard p.orientation != poseOrientation || replay || yawChanged else {
            poseToken = p.token
            return
        }
        let previous = poseOrientation
        poseToken = p.token
        poseOrientation = p.orientation
        poseTask?.cancel()
        guard animated else {
            cubeRoot.orientation = targetOrientation
            return
        }
        var start = previous
        if replay, let from = p.replayFrom {
            replaysPlayed += 1
            start = from
            cubeRoot.orientation = rest * from
        }
        let path = Cube3DPose.waypoints(from: start, to: p.orientation, via: p.via)
        let each = Cube3DPose.turnSeconds * (path.count > 1 ? 0.65 : 1)
        let view = rest
        poseTask = Task { @MainActor [weak self] in
            for q in path {
                guard let self, !Task.isCancelled else { return }
                var t = self.cubeRoot.transform
                t.rotation = view * q
                self.cubeRoot.move(to: t, relativeTo: self.shakeRoot, duration: each,
                                   timingFunction: path.count > 1 ? .linear : .easeInOut)
                try? await Task.sleep(nanoseconds: UInt64(each * 1_000_000_000))
            }
        }
    }

    func play(_ e: Cube3DEffect?) {
        guard let e, e.token != effectToken else { return }
        effectToken = e.token
        switch e.kind {
        case .shake:
            // Lần lắc cũ bị thay ⇒ trả khối về thẳng trước (không để nghiêng dở).
            shakeTask?.cancel()
            shakeRoot.transform.rotation = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))
            shakeTask = Task { @MainActor [weak self] in
                for a: Float in [0.12, -0.12, 0.08, -0.08, 0] {
                    guard let self, !Task.isCancelled else { return }
                    var t = self.shakeRoot.transform
                    t.rotation = simd_quatf(angle: a, axis: SIMD3(0, 1, 0))
                    self.shakeRoot.move(to: t, relativeTo: self.world, duration: 0.07, timingFunction: .easeInOut)
                    try? await Task.sleep(nanoseconds: 70_000_000)
                }
            }
        case .flash(let indices):
            // Lần nháy cũ bị thay ⇒ ô cũ về màu thường ngay.
            flashTask?.cancel()
            if !flashing.isEmpty {
                flashing = []
                repaint()
            }
            flashTask = Task { @MainActor [weak self] in
                for on in [true, false, true, false] {
                    guard let self, !Task.isCancelled else { return }
                    self.flashing = on ? Set(indices) : []
                    self.repaint()
                    try? await Task.sleep(nanoseconds: 150_000_000)
                }
            }
        }
    }

    private func setGlow(_ face: PuzzleFace?) {
        guard face != glowFace else { return }
        glowFace = face
        for (f, e) in glowEntities { e.isEnabled = f == face }
        glowTask?.cancel()
        guard let face, let e = glowEntities[face] else { return }
        glowTask = Task { @MainActor [weak self] in
            var phase: Double = 0
            while !Task.isCancelled {
                guard self != nil else { return }
                phase += 0.05 / 1.2
                e.components.set(OpacityComponent(opacity: Float(0.55 + 0.45 * cos(phase * 2 * .pi))))
                try? await Task.sleep(nanoseconds: 50_000_000)
            }
        }
    }

    private func repaint() {
        if let s = shown, let p = shownPalette { show(s, palette: p, highlight: shownHighlight ?? nil) }
    }

    private func makeGlowFrames(n: Int) {
        glowEntities.values.forEach { $0.removeFromParent() }
        glowEntities = [:]
        let half = Float(n) / 2
        let mat = UnlitMaterial(color: Cube3DArrow.color)
        for face in CubeFace.allCases {
            let g = CubeGeometry.of(n: n)
            let nv = g.normals[face.rawValue * n * n]
            let normal = SIMD3<Float>(Float(nv.x), Float(nv.y), Float(nv.z))
            let root = Entity()
            let thick: Float = 0.07, len = 2 * half + 0.07
            for k in 0..<4 {
                let bar = ModelEntity(mesh: .generateBox(width: len, height: thick, depth: 0.04), materials: [mat])
                let along: Float = (k % 2 == 0 ? 1 : -1) * half
                bar.position = k < 2 ? SIMD3(0, along, 0) : SIMD3(along, 0, 0)
                if k >= 2 { bar.orientation = simd_quatf(angle: .pi / 2, axis: SIMD3(0, 0, 1)) }
                root.addChild(bar)
            }
            root.orientation = simd_quatf(from: SIMD3(0, 0, 1), to: normal)
            root.position = normal * (half + 0.03)
            root.isEnabled = false
            cubeRoot.addChild(root)
            glowEntities[.cube(face)] = root
        }
    }

    private func makePyraGlowFrames() {
        glowEntities.values.forEach { $0.removeFromParent() }
        glowEntities = [:]
        let g = PyraGeometry.shared, k = Pyra3DGeometry.scale
        let mat = UnlitMaterial(color: Cube3DArrow.color)
        for face in PyraFace.allCases {
            let c = g.corners[face]!
            let n = g.normals[face]!
            let vs = [c.apex, c.left, c.right].map { g.vertices[$0]! * k + n * 0.05 }
            let root = Entity()
            for i in 0..<3 {
                let a = vs[i], b = vs[(i + 1) % 3]
                let dir = simd_normalize(b - a)
                let bar = ModelEntity(mesh: .generateBox(width: simd_distance(a, b) + 0.07, height: 0.07, depth: 0.04),
                                      materials: [mat])
                bar.position = (a + b) / 2
                let y = simd_normalize(simd_cross(n, dir))
                bar.orientation = simd_quatf(simd_float3x3(columns: (dir, y, simd_cross(dir, y))))
                root.addChild(bar)
            }
            root.isEnabled = false
            cubeRoot.addChild(root)
            glowEntities[.pyra(face)] = root
        }
    }

    // MARK: - Dựng

    private static let identity = simd_quatf(angle: 0, axis: SIMD3(0, 1, 0))

    private func build(_ kind: PuzzleKind) {
        cubeRoot.children.removeAll()
        pieceEntities = [:]
        stickerEntities = [:]
        coreEntities = []
        entityRGB = [:]
        let g = Puzzle3DGeometry.of(kind)
        let coreMaterial = SimpleMaterial(color: UIColor(white: 0.06, alpha: 1), roughness: 0.45, isMetallic: false)
        let body = SimpleMaterial(color: UIColor(white: 0.08, alpha: 1), roughness: 0.7, isMetallic: false)
        for p in g.pieces {
            let e = ModelEntity(mesh: Self.mesh(p.body), materials: [body])
            var stickers: [Int: ModelEntity] = [:]
            for st in p.stickers {
                let s = ModelEntity(mesh: Self.mesh(st.shape), materials: [UnlitMaterial(color: .gray)])
                Self.place(s, st)
                e.addChild(s)
                stickers[st.facelet] = s
                let core = ModelEntity(mesh: Self.mesh(Self.core(st.shape)), materials: [coreMaterial])
                Self.place(core, st)
                core.position += st.normal * Self.coreLift
                core.isEnabled = style == .carbon
                e.addChild(core)
                coreEntities.append(core)
            }
            e.position = p.home
            cubeRoot.addChild(e)
            pieceEntities[p.id] = e
            stickerEntities[p.id] = stickers
        }
        switch kind {
        case .cube3: makeGlowFrames(n: 3)
        case .pyraminx: makePyraGlowFrames()
        }
        let v = Self.view(kind, posed: posed)
        if v.yaw != baseYaw || v.pitch != basePitch {
            viewYaw = viewYaw == baseYaw ? v.yaw : -v.yaw
            baseYaw = v.yaw
            basePitch = v.pitch
            if !dragging { cubeRoot.orientation = targetOrientation }
        }
        glowFace = nil
        let light = DirectionalLight()
        light.light.intensity = 2500
        light.look(at: .zero, from: SIMD3(2, 4, 5), relativeTo: nil)
        world.addChild(light)
        geometry = g
        shown = nil
    }

    private static func mesh(_ b: Puzzle3DBody) -> MeshResource {
        switch b {
        case let .roundedBox(size, corner): return .generateBox(size: size, cornerRadius: corner)
        case let .convex(faces): return Puzzle3DMesh.convex(faces)
        }
    }

    private static func mesh(_ shape: Puzzle3DShape) -> MeshResource {
        switch shape {
        case let .roundedSquare(side, corner, _):
            return .generateBox(width: side, height: side, depth: 0.02, cornerRadius: corner)
        case let .triangle(points): return Puzzle3DMesh.prism(points, depth: 0.02)
        }
    }

    /// Lõi đen carbon: thu 0,72 quanh tâm sticker, nổi trên mặt sticker.
    static let coreScale: Float = 0.72
    static let coreLift: Float = 0.004

    private static func core(_ shape: Puzzle3DShape) -> Puzzle3DShape {
        switch shape {
        case let .roundedSquare(side, corner, offset):
            return .roundedSquare(side: side * coreScale, corner: corner * coreScale, offset: offset)
        case let .triangle(points):
            let c = points.reduce(SIMD3<Float>(0, 0, 0), +) / Float(points.count)
            return .triangle(points.map { c + ($0 - c) * coreScale })
        }
    }

    private static func place(_ e: Entity, _ st: Puzzle3DSticker) {
        switch st.shape {
        case let .roundedSquare(_, _, offset):
            e.position = st.normal * offset
            e.orientation = simd_quatf(from: SIMD3(0, 0, 1), to: st.normal)
        case .triangle:
            break
        }
    }

    private func show(_ s: PuzzleState, palette: CubePalette, highlight: PuzzleMove?) {
        guard let g = geometry else { return }
        shown = s
        shownPalette = palette
        shownHighlight = .some(highlight)
        shownPaint = .some(paint)
        shownMarked = marked
        let lit = Set(highlight.map { g.members($0) } ?? [])
        for p in g.pieces {
            guard let e = pieceEntities[p.id] else { continue }
            e.position = p.home
            e.orientation = Self.identity
            for st in p.stickers {
                let idx = st.facelet
                var rgb = paint.map { $0.colors[idx] ?? Self.blankRGB } ?? palette.rgb(s.stickers[idx])
                if flashing.contains(idx) || marked.contains(idx) { rgb = Self.flashRGB }
                shownRGB[idx] = rgb
                // Sáng nhẹ: đủ thấy lớp sắp quay mà không làm màu đổi tên (đỏ thành hồng…).
                let k: CGFloat = lit.contains(p.id) ? 0.12 : 0
                let drawn = CubeRGB(r: rgb.r + (1 - rgb.r) * k, g: rgb.g + (1 - rgb.g) * k, b: rgb.b + (1 - rgb.b) * k)
                guard let entity = stickerEntities[p.id]?[idx] else { continue }
                let key = ObjectIdentifier(entity)
                guard entityRGB[key] != drawn else { continue }
                entityRGB[key] = drawn
                materialAssignments += 1
                entity.model?.materials = [UnlitMaterial(color: UIColor(red: drawn.r, green: drawn.g, blue: drawn.b,
                                                                        alpha: 1))]
            }
        }
        arrow?.removeFromParent()
        arrow = nil
        if let highlight {
            let a: Entity
            switch highlight {
            case .cube(let m): a = Cube3DArrow.make(m, half: 1.5)
            case .pyra(let m): a = Pyra3DArrow.make(m, viewer: targetOrientation.inverse.act(SIMD3(0, 0, 1)))
            }
            cubeRoot.addChild(a)
            arrow = a
        }
    }

    private func cancelAnimation() {
        animationTask?.cancel()
        animationTask = nil
        for e in pieceEntities.values where e.parent !== cubeRoot { e.setParent(cubeRoot, preservingWorldTransform: true) }
        pivots.forEach { $0.removeFromParent() }
        pivots = []
        animating = false
    }

    /// Quay lớp: gom miếng vào entity cha tạm, quay cha, xong thì trả về gốc. Bước kép 3×3 = hai nấc, mỗi nấc 0,75 ×
    /// thời lượng (tổng ×1,5).
    private func animate(_ m: PuzzleMove, quarter: Double, leadIn: Double = 0, completion: @escaping () -> Void) {
        guard let g = geometry else { return completion() }
        animating = true
        let steps = g.quarterSteps(m)
        let each = steps.count > 1 ? quarter * 0.75 : quarter
        let ids = g.members(m)
        let token = lastToken
        animationTask = Task { @MainActor [weak self] in
            if leadIn > 0 { try? await Task.sleep(nanoseconds: UInt64(leadIn * 1_000_000_000)) }
            guard !Task.isCancelled, self?.lastToken == token else { return }
            self?.arrow?.removeFromParent()
            self?.arrow = nil
            for step in steps {
                guard let self, !Task.isCancelled else { return }
                let pivot = Entity()
                self.cubeRoot.addChild(pivot)
                self.pivots.append(pivot)
                for id in ids { self.pieceEntities[id]?.setParent(pivot, preservingWorldTransform: true) }
                let aa = g.axisAngle(step)
                var t = pivot.transform
                t.rotation = simd_quatf(angle: aa.radians, axis: aa.axis)
                pivot.move(to: t, relativeTo: self.cubeRoot, duration: each, timingFunction: .easeInOut)
                try? await Task.sleep(nanoseconds: UInt64(each * 1_000_000_000))
                guard !Task.isCancelled, self.lastToken == token else { return }
                for id in ids { self.pieceEntities[id]?.setParent(self.cubeRoot, preservingWorldTransform: true) }
                pivot.removeFromParent()
                self.pivots.removeAll { $0 === pivot }
            }
            guard let self, !Task.isCancelled, self.lastToken == token else { return }
            self.animating = false
            self.animationTask = nil
            completion()
        }
    }
}
