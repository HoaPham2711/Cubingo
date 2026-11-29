import Foundation

/// Loại khối mà luồng biết giải. Phần riêng từng loại nằm sau các `switch` theo `PuzzleKind` (spec Pyraminx §5.1).
enum PuzzleKind: String, CaseIterable, Hashable {
    case cube3

    /// Số ô (facelet) của cả khối.
    var faceletCount: Int {
        switch self {
        case .cube3: return 54
        }
    }

    /// Số ô của một mặt (một ảnh quét).
    var cellsPerFace: Int {
        switch self {
        case .cube3: return 9
        }
    }

    /// Ô cố định (tâm 3×3): không đổi màu được ở màn kiểm tra, dùng làm mốc gom màu.
    func isFixed(_ i: Int) -> Bool {
        switch self {
        case .cube3: return i % 9 == 4
        }
    }

    /// Trạng thái đã giải chuẩn (nhãn màu = chỉ số mặt).
    var solved: PuzzleState {
        switch self {
        case .cube3: return .cube(.solved(n: 3))
        }
    }

    /// Xoay lưới một mặt một nấc (3×3: 90° theo chiều kim đồng hồ, như `GuideCheck.matches` cũ).
    func rotateGrid(_ g: [CubeColor]) -> [CubeColor] {
        switch self {
        case .cube3:
            var out = g
            for r in 0..<3 { for c in 0..<3 { out[r * 3 + c] = g[(2 - c) * 3 + r] } }
            return out
        }
    }
}
