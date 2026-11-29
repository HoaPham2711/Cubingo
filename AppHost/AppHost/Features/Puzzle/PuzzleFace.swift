import Foundation

/// Một mặt của mọi loại khối (quét, khung sáng, quét kiểm tra).
enum PuzzleFace: Hashable {
    case cube(CubeFace)

    /// Chỉ số mặt trong thứ tự ô của loại khối (facelet = index × cellsPerFace + ô).
    var index: Int {
        switch self {
        case .cube(let f): return f.rawValue
        }
    }

    var cube: CubeFace? {
        switch self {
        case .cube(let f): return f
        }
    }
}
