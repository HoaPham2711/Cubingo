import Foundation

/// Một bước của mọi loại khối.
enum PuzzleMove: Hashable {
    case cube(CubeMove)
    case pyra(PyraMove)

    var inverse: PuzzleMove {
        switch self {
        case .cube(let m): return .cube(m.inverse)
        case .pyra(let m): return .pyra(m.inverse)
        }
    }

    var notation: String {
        switch self {
        case .cube(let m): return m.notation
        case .pyra(let m): return m.notation
        }
    }

    /// Xoay cả khối (không tính vào số bước).
    var isRotation: Bool {
        switch self {
        case .cube(let m): return m.isRotation
        case .pyra(let m): return m.isRotation
        }
    }

    var cube: CubeMove? {
        if case .cube(let m) = self { return m }
        return nil
    }

    var pyra: PyraMove? {
        if case .pyra(let m) = self { return m }
        return nil
    }
}
