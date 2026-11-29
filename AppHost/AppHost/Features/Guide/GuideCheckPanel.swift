import SwiftUI

/// Quét kiểm tra một mặt sau chặng, NGAY TRONG màn giải (không đẩy route — một RealityView mỗi chồng): camera ở trên,
/// khối của màn giải ở dưới quay mặt cần kiểm ra trước và nhận màu camera sống; mũi tên chỉ cách đưa mặt đó vào camera.
struct GuideCheckPanel: View {
    @ObservedObject var session: GuideSession
    let kind: SolverStageKind
    let palette: CubePalette
    let white: CubeRGB?
    /// Kiểu màu của khối (carbon ⇒ lấy màu ở viền ô).
    let style: ScanStyle
    let deps: FlowDependencies
    let onMatched: () -> Void
    let onSkip: () -> Void
    let onRescan: () -> Void

    @StateObject private var camera: ScanCamera
    @State private var live: [CubeRGB] = []
    @State private var tip: ScanLightTip?
    @State private var token = 0
    @State private var effect: Cube3DEffect?
    /// Lệch: ô lệch (đỏ liên tục trên khối) + ảnh đã chụp (giữ trên khối thay cho màu sống).
    @State private var mismatch: (marked: Set<Int>, image: [CubeRGB])?

    init(session: GuideSession, kind: SolverStageKind, palette: CubePalette, white: CubeRGB?, style: ScanStyle,
         deps: FlowDependencies, onMatched: @escaping () -> Void, onSkip: @escaping () -> Void,
         onRescan: @escaping () -> Void) {
        self.session = session
        self.kind = kind
        self.palette = palette
        self.white = white
        self.style = style
        self.deps = deps
        self.onMatched = onMatched
        self.onSkip = onSkip
        self.onRescan = onRescan
        _camera = StateObject(wrappedValue: ScanCamera(kind: session.state.kind))
    }

    private var spec: GuideCheckSpec { GuideCheck.spec(kind) }
    private var onRequestedSide: Bool {
        GuideCheckFlow.isRequestedSide(GuideCheckFlow.faceGrid(live, face: spec.face), palette: palette, white: white,
                                       spec: spec, expected: session.state)
    }

    var body: some View {
        ScanSplitLayout(camera: { cameraPanel.overlay { if mismatch != nil { mismatchOverlay } } },
                        cube: { cubePanel })
            .onAppear {
                camera.start()
                camera.expect(spec.face)
            }
            .onDisappear { camera.stop() }
            .onReceive(camera.$cells) { c in
                guard c.count == session.state.kind.cellsPerFace else { return }
                let s = c.map(style.color)
                live = live.count == s.count ? ScanCaptureModel.smooth(live, s) : s
                tip = ScanLighting.tip(s)
            }
            // Chưa thấy đúng mặt ⇒ nhắc lại mũi tên + động tác mẫu mỗi 2,5 s.
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: ScanView.replaySeconds)
                    if !onRequestedSide, mismatch == nil { token += 1 }
                }
            }
            .trackScreen("guide_check")
    }

    private var cameraPanel: some View {
        let turn = GuideCheckFlow.checkTurn(spec.face)
        return ScanCameraPanel(camera: camera, arrow: turn != .none && !onRequestedSide ? turn : nil,
                               arrowToken: token, tip: tip) {
            Spacer()
            ScanTorchButton(camera: camera, highlight: tip == .tooDark)
            ScanRoundButton(icon: "forward.end.fill", label: String(localized: "Skip check"), action: onSkip)
        }
    }

    private var cubePanel: some View {
        let turn = GuideCheckFlow.checkTurn(spec.face)
        return VStack(spacing: 8) {
            Cube3DView(state: session.state, palette: palette, animation: nil, speed: deps.prefs.speed, highlight: nil,
                       pose: Cube3DPose(orientation: GuideCheckFlow.orientation(spec.face),
                                        replayFrom: turn == .none ? nil : ScanOrientation.rotation(.none),
                                        token: token),
                       paint: GuideCheckFlow.paint(state: session.state, palette: palette, face: spec.face,
                                                   live: mismatch?.image ?? (onRequestedSide ? live : [])),
                       glow: spec.face, effect: effect, marked: mismatch?.marked ?? [],
                       accessibilityText: ScanText.turn(turn), style: style)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            ScanShutterButton(ready: live.count == session.state.kind.cellsPerFace && mismatch == nil, action: press)
                .disabled(mismatch != nil)
        }
    }

    private func press() {
        switch GuideCheckFlow.press(image: live, palette: palette, white: white, spec: spec, expected: session.state) {
        case .wrongSide:
            deps.haptic(.warning)
            effect = Cube3DEffect(kind: .shake, token: (effect?.token ?? 0) + 1)
        case .match:
            deps.haptic(.success)
            onMatched()
        case .mismatch(let ix):
            deps.haptic(.warning)
            mismatch = (Set(ix), live)
        }
    }

    private var mismatchOverlay: some View {
        VStack(spacing: 14) {
            Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                .scaledFont(size: 40, weight: .bold, design: .rounded)
                .foregroundColor(DSColor.accent)
            Text("That side doesn't match")
                .scaledFont(size: 22, weight: .heavy, design: .rounded)
                .foregroundColor(DSColor.textPrimary)
                .multilineTextAlignment(.center)
            Button(action: onRescan) {
                Label(session.state.kind == .pyraminx ? String(localized: "Scan whole puzzle") : String(localized: "Scan whole cube"),
                      systemImage: "camera.viewfinder")
            }
            .buttonStyle(StyleThickButton())
            Button(action: onSkip) {
                Label("Skip", systemImage: "forward.end.fill")
            }
            .buttonStyle(StyleThickButton(kind: .secondary))
        }
        .padding(20)
        .frame(maxWidth: 420)
        .styleCard()
        .padding(24)
    }
}
