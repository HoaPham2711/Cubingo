import Foundation

/// Bốn mặt Pyraminx, đặt tên theo vị trí khi cầm đỉnh lên trên, một mặt hướng vào mình: trước, bên phải-sau, bên
/// trái-sau, đáy. Mặt nằm đối diện đỉnh: f ↔ B, r ↔ L, l ↔ R, d ↔ U.
enum PyraFace: Int, CaseIterable, Hashable {
    case f, r, l, d
}

/// Bốn đỉnh theo vị trí: trên, trước-trái, trước-phải, sau.
enum PyraVertex: Int, CaseIterable, Hashable {
    case u, l, r, b

    var letter: Character {
        switch self {
        case .u: return "U"
        case .l: return "L"
        case .r: return "R"
        case .b: return "B"
        }
    }

    /// Mặt đối diện đỉnh này.
    var opposite: PyraFace {
        switch self {
        case .u: return .d
        case .l: return .r
        case .r: return .l
        case .b: return .f
        }
    }
}

/// Một bước Pyraminx (ký hiệu WCA): `U` = vặn hai tầng quanh đỉnh U (đỉnh nhỏ + tâm trục + 3 cạnh), `u` = chỉ đỉnh nhỏ,
/// `[U]` = xoay cả khối quanh trục đỉnh U. Chiều kim đồng hồ khi nhìn đỉnh từ ngoài; `turns` 1 = xuôi, 2 = ngược (`'`).
struct PyraMove: Hashable {
    enum Kind: Hashable {
        case big(PyraVertex)
        case tip(PyraVertex)
        case rotation(PyraVertex)
    }

    let kind: Kind
    let turns: Int

    init(_ kind: Kind, _ turns: Int = 1) {
        precondition(turns == 1 || turns == 2, "turns phải là 1 hoặc 2")
        self.kind = kind
        self.turns = turns
    }

    var vertex: PyraVertex {
        switch kind {
        case .big(let v), .tip(let v), .rotation(let v): return v
        }
    }

    var inverse: PyraMove { PyraMove(kind, 3 - turns) }

    var isRotation: Bool {
        if case .rotation = kind { return true }
        return false
    }

    var notation: String {
        let base: String
        switch kind {
        case .big(let v): base = String(v.letter)
        case .tip(let v): base = String(v.letter).lowercased()
        case .rotation(let v): base = "[\(v.letter)]"
        }
        return turns == 2 ? base + "'" : base
    }

    /// Tách theo khoảng trắng; ký hiệu lạ ⇒ `nil`. Chuỗi rỗng ⇒ `[]`.
    static func parse(_ s: String) -> [PyraMove]? {
        var out: [PyraMove] = []
        for token in s.split(whereSeparator: \.isWhitespace) {
            var t = Substring(token)
            var turns = 1
            if t.hasSuffix("'") {
                turns = 2
                t = t.dropLast()
            }
            let kind: Kind
            if t.count == 3, t.first == "[", t.last == "]",
               let v = PyraVertex.allCases.first(where: { $0.letter == t[t.index(after: t.startIndex)] }) {
                kind = .rotation(v)
            } else if t.count == 1, let c = t.first {
                if let v = PyraVertex.allCases.first(where: { $0.letter == c }) {
                    kind = .big(v)
                } else if let v = PyraVertex.allCases.first(where: { Character($0.letter.lowercased()) == c }) {
                    kind = .tip(v)
                } else {
                    return nil
                }
            } else {
                return nil
            }
            out.append(PyraMove(kind, turns))
        }
        return out
    }

    static let bigMoves: [PyraMove] = PyraVertex.allCases.flatMap { v in [PyraMove(.big(v)), PyraMove(.big(v), 2)] }
    static let tipMoves: [PyraMove] = PyraVertex.allCases.flatMap { v in [PyraMove(.tip(v)), PyraMove(.tip(v), 2)] }
    static let rotations: [PyraMove] = PyraVertex.allCases.flatMap { v in
        [PyraMove(.rotation(v)), PyraMove(.rotation(v), 2)]
    }
}
