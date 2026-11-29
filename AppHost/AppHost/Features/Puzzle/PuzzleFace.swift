import Foundation

/// Một mặt của mọi loại khối (quét, khung sáng, quét kiểm tra).
enum PuzzleFace: Hashable {
    case cube(CubeFace)
    case pyra(PyraFace)

    /// Chỉ số mặt trong thứ tự ô của loại khối (facelet = index × cellsPerFace + ô).
    var index: Int {
        switch self {
        case .cube(let f): return f.rawValue
        case .pyra(let f): return f.rawValue
        }
    }

    var cube: CubeFace? {
        if case .cube(let f) = self { return f }
        return nil
    }

    var pyra: PyraFace? {
        if case .pyra(let f) = self { return f }
        return nil
    }
}
