import simd
import SwiftUI

enum GuideCheckOutcome: Equatable { case match, mismatch }

/// Kết quả nút ✓ khi quét kiểm tra: sai mặt (không chấm), khớp, hay lệch (kèm chỉ số facelet lệch để nháy đỏ).
enum GuideCheckPress: Equatable {
    case wrongSide
    case match
    case mismatch([Int])
}

/// Quét kiểm tra một mặt sau chặng: gán mỗi ô màu gần nhất của bảng màu (ΔE76) rồi so với trạng thái mong đợi.
enum GuideCheckFlow {
    static func classify(_ samples: [CubeRGB], palette: CubePalette) -> [CubeColor] {
        let keys = palette.colors.keys.sorted { $0.raw < $1.raw }
        return samples.map { s in
            keys.min { CubeColorMath.deltaE(s, palette.rgb($0)) < CubeColorMath.deltaE(s, palette.rgb($1)) }!
        }
    }

    /// Như `classify` nhưng cân trắng trước bằng mốc của lần quét đầu (bảng màu đo sau cân trắng).
    static func classify(_ samples: [CubeRGB], palette: CubePalette, white: CubeRGB?) -> [CubeColor] {
        classify(white.map { CubeColorMath.whiteBalanced(samples, white: $0) } ?? samples, palette: palette)
    }

    /// Mặt đang thấy có đúng là mặt được yêu cầu không (tâm khớp) — gác tự chụp ở chế độ kiểm tra.
    static func isRequestedSide(_ s: [CubeRGB], palette: CubePalette, white: CubeRGB?, spec: GuideCheckSpec,
                                expected: PuzzleState) -> Bool {
        guard s.count == expected.kind.cellsPerFace else { return false }
        return isRequestedSide(grid: classify(s, palette: palette, white: white), spec: spec, expected: expected)
    }

    /// 3×3: tâm khớp.
    static func isRequestedSide(grid: [CubeColor], spec: GuideCheckSpec, expected: PuzzleState) -> Bool {
        switch expected {
        case .cube(let f): return grid[4] == f.center(spec.face.cube!)
        case .pyra:
            // Không có tâm cố định: đúng mặt ⇔ ở hướng tốt nhất, đa số ô (≥ 5/9) khớp mặt mong đợi.
            let want = GuideCheck.faceColors(expected, spec.face)
            var g = grid
            var best = 0
            for _ in 0..<3 {
                best = max(best, zip(g, want).filter { $0 == $1 }.count)
                g = expected.kind.rotateGrid(g)
            }
            return best >= 5
        }
    }

    static func outcome(samples: [CubeRGB], palette: CubePalette, white: CubeRGB?, spec: GuideCheckSpec,
                        expected: PuzzleState) -> GuideCheckOutcome {
        GuideCheck.matches(classify(samples, palette: palette, white: white), expected: expected, spec: spec)
            ? .match : .mismatch
    }

    static func outcome(samples: [CubeRGB], palette: CubePalette, spec: GuideCheckSpec,
                        expected: PuzzleState) -> GuideCheckOutcome {
        GuideCheck.matches(classify(samples, palette: palette), expected: expected, spec: spec) ? .match : .mismatch
    }

    // MARK: - Quét kiểm tra ngay trong màn giải

    /// Động tác đưa mặt cần kiểm vào camera, từ cách cầm của màn giải (mặt trên lên trên, mặt trước hướng về mình).
    static func checkTurn(_ face: PuzzleFace) -> ScanTurn {
        switch face {
        case .cube(let f): return checkTurn(f)
        case .pyra(let f): return f == .d ? .tiltAwayFromYou : .none
        }
    }

    static func checkTurn(_ face: CubeFace) -> ScanTurn {
        switch face {
        case .u: return .tiltTowardYou
        case .d: return .tiltAwayFromYou
        default: return .none
        }
    }

    static func orientation(_ face: PuzzleFace) -> simd_quatf { ScanOrientation.rotation(checkTurn(face)) }

    /// Ô (facelet) camera thấy khi đưa `face` vào camera, theo thứ tự đọc ảnh.
    static func imageIndices(_ face: PuzzleFace) -> [Int] {
        switch face {
        case .cube: return ScanOrientation.imageIndices(orientation(face))
        case .pyra: return PyraScanProtocol.imageIndices(orientation(face))
        }
    }

    /// Khung camera của mặt cần kiểm.
    static func layout(_ face: PuzzleFace) -> ScanCellLayout {
        switch face {
        case .cube: return .square(3)
        case .pyra: return PyraScanProtocol.layout(orientation(face))
        }
    }

    static func cellsPerFace(_ face: PuzzleFace) -> Int {
        switch face {
        case .cube, .pyra: return 9
        }
    }

    /// Ảnh camera (thứ tự đọc ảnh) ⇒ lưới ô của `face` theo thứ tự đọc của mặt.
    static func faceGrid(_ image: [CubeRGB], face: PuzzleFace) -> [CubeRGB] {
        var grid = image
        let n = cellsPerFace(face)
        for (k, idx) in imageIndices(face).enumerated() where k < image.count {
            grid[idx - face.index * n] = image[k]
        }
        return grid
    }

    static func press(image: [CubeRGB], palette: CubePalette, white: CubeRGB?, spec: GuideCheckSpec,
                      expected: PuzzleState) -> GuideCheckPress {
        let n = expected.kind.cellsPerFace
        guard image.count == n else { return .wrongSide }
        let grid = classify(faceGrid(image, face: spec.face), palette: palette, white: white)
        guard isRequestedSide(grid: grid, spec: spec, expected: expected) else { return .wrongSide }
        if GuideCheck.matches(grid, expected: expected, spec: spec) { return .match }
        let want = GuideCheck.faceColors(expected, spec.face)
        var g = grid
        var best: [Int]?
        for _ in 0..<spec.rotations {
            let bad = spec.indices.filter { g[$0] != want[$0] }
            if best == nil || bad.count < best!.count { best = bad }
            g = expected.kind.rotateGrid(g)
        }
        return .mismatch((best ?? []).map { spec.face.index * n + $0 })
    }

    /// Màu cho khối 3D khi kiểm tra: mọi ô theo trạng thái mong đợi, riêng mặt `face` nhận màu camera sống.
    static func paint(state: PuzzleState, palette: CubePalette, face: PuzzleFace, live: [CubeRGB]) -> Cube3DPaint {
        var c: [Int: CubeRGB] = [:]
        for i in state.stickers.indices { c[i] = palette.rgb(state.stickers[i]) }
        if live.count == cellsPerFace(face) {
            for (k, idx) in imageIndices(face).enumerated() { c[idx] = live[k] }
        }
        return Cube3DPaint(colors: c)
    }
}
