import Foundation

/// Một bước của mọi loại khối.
enum PuzzleMove: Hashable {
    case cube(CubeMove)

    var inverse: PuzzleMove {
        switch self {
        case .cube(let m): return .cube(m.inverse)
        }
    }

    var notation: String {
        switch self {
        case .cube(let m): return m.notation
        }
    }

    /// Xoay cả khối (không tính vào số bước).
    var isRotation: Bool {
        switch self {
        case .cube(let m): return m.isRotation
        }
    }

    var cube: CubeMove? {
        switch self {
        case .cube(let m): return m
        }
    }
}
