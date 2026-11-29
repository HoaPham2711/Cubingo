import Foundation

enum FlowAlert: Equatable { case solverFailed }

/// Ước lượng cho màn chọn cách giải.
enum FlowMode {
    /// Tổng số bước mặt (không tính bước xoay cả khối).
    static func estimate(teach stages: [SolverStage]) -> Int {
        stages.reduce(0) { $0 + $1.steps.filter { !$0.move.isRotation }.count }
    }
}

/// Trạng thái của luồng chọn khối → quét → kiểm tra → chọn cách giải → chỉ bước → xong.
@MainActor
final class FlowModel: ObservableObject {
    @Published var path: [FlowRoute] = []
    @Published private(set) var puzzle: FlowPuzzle?
    /// Kiểu màu của lần quét đang dùng (nhập tay ⇒ solid).
    var style: ScanStyle { scan?.style ?? .solid }
    /// Loại khối đang giải (chưa chọn ⇒ 3×3).
    var kind: PuzzleKind { puzzle?.kind ?? .cube3 }
    /// Kết quả quét gần nhất (màn kiểm tra đọc).
    @Published private(set) var scan: ScanResult?
    /// Khối đã kiểm (hợp lệ) và bảng màu của nó.
    @Published private(set) var state: PuzzleState?
    @Published private(set) var palette: CubePalette?
    /// Mốc cân trắng của lần quét đã dùng cho khối hiện tại (`nil`: nhập tay / không cân trắng).
    @Published private(set) var whiteReference: CubeRGB?
    /// Phiên chỉ bước đang chạy.
    @Published private(set) var session: GuideSession?
    @Published var alert: FlowAlert?
    /// Đang tìm lời giải Just solve it.
    @Published private(set) var isSolving = false
    /// Đang quét lại cả khối sau quét kiểm tra lệch (kết quả kiểm tra ⇒ lập lại lời giải, không mở phiên mới).
    @Published private(set) var isRechecking = false
    /// Đổi ⇒ màn quét dựng mới (quét lại từ đầu thay vì về đúng chỗ đang dở).
    @Published private(set) var scanGeneration = 0
    /// Vừa quét xong một khối chưa giải ⇒ màn chọn cách giải tự mở màn giải (một lần).
    private var autoStartPending = false

    /// Chỉ nhận khối đang có; đẩy màn quét.
    func choose(_ p: FlowPuzzle) {
        guard p.isAvailable else { return }
        puzzle = p
        path = [.scan]
    }

    /// Nút quay lại của màn quét: đang quét lại sau quét kiểm tra lệch ⇒ về màn giải với phiên cũ; ngược lại ⇒ màn
    /// chọn khối.
    func scanBack() {
        if isRechecking, session != nil {
            isRechecking = false
            path = [.mode, .guide(.teach)]
        } else {
            isRechecking = false
            path = []
        }
    }

    /// Quét xong: khối hợp lệ (hoặc tự sửa được hướng U/D) ⇒ đi thẳng; có lỗi ⇒ màn kiểm tra màu (không có
    /// `RealityView`, được tạm nằm trên màn quét).
    func didScan(_ r: ScanResult) {
        // Bấm ✓ lặp ở 6/6 khi màn khác đã đẩy lên / luồng đã đi tiếp ⇒ bỏ qua.
        guard path.last == .scan else { return }
        scan = r
        let review = ScanReviewModel(scan: r)
        switch review.validate() {
        case .ok(let f) where r.corrected.isEmpty, .autoFixed(let f) where r.corrected.isEmpty:
            finishScan(f, palette: review.palette, white: review.whiteReference)
        default:
            path.append(.review(manual: false))
        }
    }

    /// Khối hợp lệ từ màn kiểm tra / nhập tay.
    func didReview(_ f: PuzzleState, palette: CubePalette, white: CubeRGB? = nil) {
        switch path.last {
        case .scan?, .review?: break
        default: return
        }
        finishScan(f, palette: palette, white: white)
    }

    /// THAY `path` (không chồng): quét lại sau kiểm tra lệch ⇒ màn giải; ngược lại ⇒ màn chọn cách giải. Màn quét
    /// không còn trong chồng ⇒ màn giải đẩy lên sau vẫn là `RealityView` duy nhất.
    private func finishScan(_ f: PuzzleState, palette: CubePalette, white: CubeRGB?) {
        whiteReference = white
        if isRechecking, let old = session {
            replan(from: f, palette: palette, old: old)
            return
        }
        state = f
        self.palette = palette
        autoStartPending = !f.isSolved
        path = [.mode]
    }

    /// `true` đúng một lần sau khi quét xong ⇒ màn chọn cách giải tự mở màn giải bằng cách giải lần trước.
    func consumeAutoStart() -> Bool {
        defer { autoStartPending = false }
        return autoStartPending
    }

    /// Nút quay lại của màn chọn cách giải ⇒ quét lại từ đầu.
    func rescanFromMode() {
        scan = nil
        state = nil
        scanGeneration += 1
        path = [.scan]
    }

    /// "Scan again" ở màn kiểm tra màu ⇒ quét mới từ đầu.
    func rescanFromReview() {
        scan = nil
        scanGeneration += 1
        path = [.scan]
    }

    /// Dựng lời giải và mở màn chỉ bước. Teach me: 7 chặng từ màu nền của bảng màu. Just solve it: một chặng gói
    /// lời giải hai pha; lỗi/hết giờ ⇒ `alert`, không đổi route.
    func startGuide(_ mode: GuideMode, quickSolver: SolverQuick) async {
        // Chỉ từ màn chọn cách giải (bấm hai lần ⇒ không mở hai màn chỉ bước).
        guard let state, let palette, !isSolving, path.last == .mode else { return }
        let base = palette.baseColor
        switch mode {
        case .teach:
            begin(GuideSession(mode: .teach, stages: Self.teachStages(state, base: base), base: base))
        case .quick:
            isSolving = true
            defer { isSolving = false }
            do {
                let moves = try await Self.quickMoves(state, quickSolver: quickSolver)
                let steps = moves.map { SolverStep(move: $0, reason: nil, algorithm: nil) }
                begin(GuideSession(mode: .quick, stages: [SolverStage(kind: .cross, steps: steps, start: state)],
                                   base: base))
            } catch {
                alert = .solverFailed
            }
        }
    }

    /// Lời giải Teach me theo loại khối.
    static func teachStages(_ s: PuzzleState, base: CubeColor) -> [SolverStage] {
        switch s {
        case .cube(let f): return SolverBeginner.solve(f, base: base)
        case .pyra(let p): return PyraBeginner.solve(p, base: base)
        }
    }

    /// Lời giải Just solve it theo loại khối.
    static func quickMoves(_ s: PuzzleState, quickSolver: SolverQuick) async throws -> [PuzzleMove] {
        switch s {
        case .cube(let f): return try await quickSolver.solve(try CubeCubies(facelets: f)).map(PuzzleMove.cube)
        case .pyra(let p):
            let moves = await Task.detached(priority: .userInitiated) { PyraSolver.solve(p) }.value
            guard let moves else { throw PyraSolverError.invalid }
            return moves.map(PuzzleMove.pyra)
        }
    }

    /// Mở màn chỉ bước với một phiên đã dựng (route preview dùng trực tiếp).
    func begin(_ s: GuideSession) {
        session = s
        path.append(.guide(s.mode))
    }

    /// Quét kiểm tra (ngay trong màn giải) khớp ⇒ sang chặng sau.
    func checkMatched() {
        session?.continueAfterStage()
    }

    /// Bỏ qua kiểm tra (cả khi lệch).
    func checkSkipped() { checkMatched() }

    /// Lệch ⇒ quét lại cả khối.
    func startRescan() {
        isRechecking = true
        scanGeneration += 1
        path = [.scan]
    }

    /// Lời giải mới từ trạng thái vừa quét lại. Màu nền giữ đúng MÀU THẬT của phiên (nhãn có thể đổi vì lần quét này
    /// cầm khối khác hướng ⇒ tìm theo ΔE gần nhất); cùng nhãn ⇒ `replan` trên phiên cũ (giữ số bước, thời gian).
    private func replan(from f: PuzzleState, palette p: CubePalette, old: GuideSession) {
        let target = (self.palette ?? p).rgb(old.base)
        let base = p.colors.keys.sorted(by: { $0.raw < $1.raw }).min {
            CubeColorMath.deltaE(p.rgb($0), target) < CubeColorMath.deltaE(p.rgb($1), target)
        }!
        state = f
        palette = p
        let stages = Self.teachStages(f, base: base)
        if base == old.base {
            old.replan(stages)
        } else {
            session = GuideSession(mode: .teach, stages: stages, base: base)
        }
        isRechecking = false
        // Màn chọn cách giải không có RealityView ⇒ được nằm dưới màn giải (quay lại từ màn giải vẫn về đó).
        path = [.mode, .guide(.teach)]
    }

    /// Phiên xong ⇒ màn ăn mừng.
    func didFinishGuide() {
        guard session?.phase == .finished, path.last != .done else { return }
        path.append(.done)
    }

    /// Về màn chọn khối, xoá mọi trạng thái khối.
    func startOver() {
        path = []
        puzzle = nil
        scan = nil
        state = nil
        palette = nil
        whiteReference = nil
        session = nil
        alert = nil
        isRechecking = false
    }
}
