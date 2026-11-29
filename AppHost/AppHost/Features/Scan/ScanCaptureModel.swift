import simd
import SwiftUI

enum ScanCaptureOutcome: Equatable {
    /// Chưa có lưới 9 mẫu.
    case notReady
    /// Đã nhận mặt, sang bước sau.
    case accepted
    /// Tâm trùng một mặt đã quét ⇒ không nhận.
    case duplicate(PuzzleFace)
    /// Đủ 6 mặt ⇒ kết quả phân nhóm.
    case finished(ScanResult)
}

/// Mô hình màn quét (thuần, có test): nhận mẫu camera, làm mượt màu sống, chụp khi người dùng bấm ✓, từ chối mặt trùng,
/// chờ người dùng xoay sang mặt mới, hoàn tác, xuất màu cho khối 3D. Không tự chụp.
@MainActor
final class ScanCaptureModel: ObservableObject {
    let kind: PuzzleKind
    let steps: [ScanStep]
    @Published private(set) var stepIndex = 0
    /// Màu sống (đã làm mượt) của mặt đang thấy; rỗng khi chưa có khung hợp lệ.
    @Published private(set) var live: [CubeRGB] = []
    /// Vừa chụp xong, chờ camera thấy một tâm khác (người dùng đã xoay).
    @Published private(set) var awaitingTurn = false
    @Published private(set) var result: ScanResult?
    /// Ảnh đã chụp theo thứ tự bước.
    private var images: [[CubeRGB]] = []
    /// Hai mẫu mỗi ô của từng ảnh đã chụp (quyết kiểu carbon khi xong).
    private var imageCells: [[ScanCellSample]] = []
    private var liveCells: [ScanCellSample] = []
    /// Số khung LIÊN TIẾP có tâm khác mặt vừa chụp (một khung nhiễu không tính là đã xoay).
    private var turnedFrames = 0

    /// Số khung liên tiếp cần để coi là người dùng đã xoay (≈ 0,2 s ở 15 Hz).
    static let turnFrames = 3

    /// Hệ số trung bình trượt mỗi khung (mẫu ≤ 15 Hz ⇒ thời hằng khoảng 0,2 s).
    static let smoothing = 0.35
    static let sameCenterDeltaE = 10.0

    init(kind: PuzzleKind = .cube3) {
        self.kind = kind
        steps = ScanProtocol.steps(for: kind)
    }

    private var cells: Int { kind.cellsPerFace }

    var step: ScanStep { steps[min(stepIndex, steps.count - 1)] }
    /// Kiểu màu nhận ra tới giờ (các mặt đã chụp + khung đang thấy) — khối 3D sống vẽ theo.
    var style: ScanStyle { ScanStyle.detect(imageCells.flatMap { $0 } + liveCells) }
    var capturedCount: Int { images.count }
    var canUndo: Bool { !images.isEmpty }

    /// Mẫu màu đã chọn sẵn (không phân biệt giữa/viền) — nguồn giả, test.
    func observe(_ s: [CubeRGB]) {
        observe(cells: s.map { ScanCellSample(center: $0, rim: $0) })
    }

    /// Hai mẫu mỗi ô của một khung camera; màu sống theo kiểu nhận ra ở khung đó.
    func observe(cells c: [ScanCellSample]) {
        guard c.count == cells else { return }
        // Kiểu theo cả lần quét (các mặt đã chụp + khung này): một khung lẻ không lật kiểu màu (review cuối).
        let style = ScanStyle.detect(imageCells.flatMap { $0 } + c)
        let s = c.map(style.color)
        if awaitingTurn {
            liveCells = c
            live = s
            guard let last = images.last, !ScanFaceRules.isSameFace(s, last, kind: kind) else {
                turnedFrames = 0
                return
            }
            turnedFrames += 1
            if turnedFrames >= Self.turnFrames { awaitingTurn = false }
            return
        }
        guard liveCells.count == cells else {
            liveCells = c
            live = s
            return
        }
        liveCells = zip(liveCells, c).map { o, n in
            ScanCellSample(center: Self.smooth([o.center], [n.center])[0], rim: Self.smooth([o.rim], [n.rim])[0])
        }
        live = liveCells.map(style.color)
    }

    static func resolve(_ c: [ScanCellSample]) -> [CubeRGB] {
        let style = ScanStyle.detect(c)
        return c.map(style.color)
    }

    /// Trung bình trượt hàm mũ một khung.
    static func smooth(_ old: [CubeRGB], _ new: [CubeRGB]) -> [CubeRGB] {
        let a = smoothing
        return zip(old, new).map { o, n in
            CubeRGB(r: o.r + a * (n.r - o.r), g: o.g + a * (n.g - o.g), b: o.b + a * (n.b - o.b))
        }
    }

    @discardableResult
    func capture() -> ScanCaptureOutcome {
        if images.count == steps.count { return finish() }
        guard live.count == cells else { return .notReady }
        if let i = images.firstIndex(where: { ScanFaceRules.isSameFace($0, live, kind: kind) }) {
            return .duplicate(steps[i].face)
        }
        images.append(live)
        imageCells.append(liveCells)
        stepIndex = images.count
        awaitingTurn = true
        turnedFrames = 0
        return images.count == steps.count ? finish() : .accepted
    }

    private func finish() -> ScanCaptureOutcome {
        // Kiểu màu quyết theo MỌI ô của cả lần quét (một khung lẻ không đổi được kiểu).
        let style = ScanStyle.detect(imageCells.flatMap { $0 })
        let samples = ScanProtocol.assemble(imageCells.map { $0.map(style.color) }, kind: kind)
        AppInternalScanLog.record(samples)
        var r = ScanClusterer.cluster(samples, kind: kind)
        r.style = style
        result = r
        return .finished(r)
    }

    func undoLast() {
        guard canUndo else { return }
        images.removeLast()
        imageCells.removeLast()
        stepIndex = images.count
        awaitingTurn = false
        result = nil
        live = []
        liveCells = []
    }

    func reset() {
        images = []
        imageCells = []
        stepIndex = 0
        awaitingTurn = false
        result = nil
        live = []
        liveCells = []
    }

    /// Màu cho khối 3D: các mặt đã chụp + màu sống của mặt đang quét (khi không chờ xoay).
    var paint: Cube3DPaint {
        var c: [Int: CubeRGB] = [:]
        for (step, img) in zip(steps, images) { for (k, idx) in step.image.enumerated() { c[idx] = img[k] } }
        if stepIndex < steps.count, !awaitingTurn, live.count == cells {
            for (k, idx) in step.image.enumerated() { c[idx] = live[k] }
        }
        return Cube3DPaint(colors: c)
    }

    /// Hướng khối lúc chụp mặt `face` (quay khối cho thấy một mặt đã quét).
    func orientation(of face: PuzzleFace) -> simd_quatf {
        (steps.first { $0.face == face } ?? steps[0]).orientation
    }

    var glowFace: PuzzleFace? { stepIndex < steps.count ? step.face : nil }

    /// Hướng khối của bước hiện tại (đủ 6 ⇒ giữ bước cuối).
    var pose: simd_quatf { step.orientation }
}

/// Hai ảnh có phải cùng một mặt không (từ chối chụp trùng; biết người dùng đã xoay).
enum ScanFaceRules {
    static func isSameFace(_ a: [CubeRGB], _ b: [CubeRGB], kind: PuzzleKind) -> Bool {
        switch kind {
        case .cube3: return CubeColorMath.deltaE(a[4], b[4]) < ScanCaptureModel.sameCenterDeltaE
        case .pyraminx:
            // Không có tâm cố định: so cả 9 ô, thử 3 hướng lưới (người dùng nghiêng khối).
            let rot = PyraGeometry.shared.cellRotation(.f)
            var g = b
            for _ in 0..<3 {
                let d = zip(a, g).map { CubeColorMath.deltaE($0, $1) }.reduce(0, +) / Double(a.count)
                if d < ScanCaptureModel.sameCenterDeltaE { return true }
                var next = g
                for c in 0..<9 { next[rot[c]] = g[c] }
                g = next
            }
            return false
        }
    }
}
