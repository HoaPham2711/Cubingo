import Foundation

/// Quét kiểm tra sau một chặng: mặt cần chụp, các ô cần khớp, có cho xoay lưới tự do không.
struct GuideCheckSpec: Equatable {
    let face: PuzzleFace
    let indices: [Int]
    /// Số hướng lưới được thử (1 = không xoay; 3×3 xoay tự do = 4).
    let rotations: Int

    init(face: CubeFace, indices: [Int], anyRotation: Bool) {
        self.face = .cube(face)
        self.indices = indices
        rotations = anyRotation ? 4 : 1
    }

    init(face: PuzzleFace, indices: [Int], rotations: Int) {
        self.face = face
        self.indices = indices
        self.rotations = rotations
    }
}

enum GuideCheck {
    /// Bảng của plan: chặng nền kiểm mặt D, chặng trên kiểm U/F.
    static func spec(_ k: SolverStageKind) -> GuideCheckSpec {
        switch k {
        case .cross: return GuideCheckSpec(face: .d, indices: [1, 3, 5, 7], anyRotation: true)
        case .corners: return GuideCheckSpec(face: .d, indices: Array(0...8), anyRotation: true)
        case .middle: return GuideCheckSpec(face: .f, indices: Array(3...8), anyRotation: false)
        case .topCross: return GuideCheckSpec(face: .u, indices: [1, 3, 5, 7], anyRotation: true)
        case .topFace: return GuideCheckSpec(face: .u, indices: Array(0...8), anyRotation: true)
        case .topCorners: return GuideCheckSpec(face: .f, indices: [0, 2], anyRotation: false)
        case .topEdges: return GuideCheckSpec(face: .f, indices: Array(0...8), anyRotation: false)
        // Pyraminx: mặt đáy (đỉnh nhỏ + tâm sau chặng 1–2, cả mặt sau chặng 3), mặt trước sau chặng 4; lưới xoay 120°.
        case .pyraTips, .pyraCenters:
            return GuideCheckSpec(face: .pyra(.d), indices: [0, 2, 4, 5, 7, 8], rotations: 3)
        case .pyraFirstLayer: return GuideCheckSpec(face: .pyra(.d), indices: Array(0...8), rotations: 3)
        case .pyraLastLayer: return GuideCheckSpec(face: .pyra(.f), indices: Array(0...8), rotations: 3)
        }
    }

    /// Lưới 9 màu đã chụp (theo nhãn của bảng màu) khớp mặt `spec.face` của `expected` ở các ô `spec.indices`.
    static func matches(_ grid: [CubeColor], expected: PuzzleState, spec: GuideCheckSpec) -> Bool {
        let n = expected.kind.cellsPerFace
        guard grid.count == n else { return false }
        let want = faceColors(expected, spec.face)
        var g = grid
        for _ in 0..<spec.rotations {
            if spec.indices.allSatisfy({ g[$0] == want[$0] }) { return true }
            g = expected.kind.rotateGrid(g)
        }
        return false
    }

    /// Nhãn các ô của một mặt theo thứ tự đọc của mặt.
    static func faceColors(_ s: PuzzleState, _ face: PuzzleFace) -> [CubeColor] {
        let n = s.kind.cellsPerFace
        return Array(s.stickers[(face.index * n)..<((face.index + 1) * n)])
    }
}
