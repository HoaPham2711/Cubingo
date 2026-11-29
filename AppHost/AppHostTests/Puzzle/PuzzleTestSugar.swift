@testable import AppHost

/// Cú pháp ngắn CHỈ cho test 3×3 viết trước khi làm chung (không có trong app).
extension PuzzleState {
    static func solved(n: Int) -> PuzzleState { .cube(.solved(n: n)) }
    func color(_ face: CubeFace, _ i: Int) -> CubeColor { cube!.color(face, i) }
    func center(_ face: CubeFace) -> CubeColor { cube!.center(face) }
}

extension PuzzleFace {
    static let u = PuzzleFace.cube(.u)
    static let r = PuzzleFace.cube(.r)
    static let f = PuzzleFace.cube(.f)
    static let d = PuzzleFace.cube(.d)
    static let l = PuzzleFace.cube(.l)
    static let b = PuzzleFace.cube(.b)
}

extension PuzzleAnimation {
    init(move: CubeMove, reverse: Bool, token: Int) { self.init(move: .cube(move), reverse: reverse, token: token) }
}

extension SolverStep {
    init(move: CubeMove, reason: SolverReason?, algorithm: SolverAlgorithm?) {
        self.init(move: .cube(move), reason: reason, algorithm: algorithm)
    }
}

extension CubeFacelets {
    func applying(_ m: PuzzleMove) -> CubeFacelets { applying(m.cube!) }
    func applying(_ ms: [PuzzleMove]) -> CubeFacelets { applying(ms.map { $0.cube! }) }
}

extension SolverStage {
    /// Trạng thái cuối của chặng 3×3.
    var endCube: CubeFacelets { end.cube! }
}

@MainActor
extension FlowModel {
    var cube: CubeFacelets? { state?.cube }
    func didReview(_ f: CubeFacelets, palette: CubePalette, white: CubeRGB? = nil) {
        didReview(.cube(f), palette: palette, white: white)
    }
}

extension ScanResult {
    init(facelets: CubeFacelets, palette: CubePalette, confidence: [Double], ambiguousCenters: (CubeColor, CubeColor)?,
         whiteReference: CubeRGB? = nil) {
        self.init(facelets: .cube(facelets), palette: palette, confidence: confidence,
                  ambiguousCenters: ambiguousCenters, whiteReference: whiteReference)
    }
}
