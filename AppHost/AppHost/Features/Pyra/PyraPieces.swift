import Foundation

/// Miếng Pyraminx theo ô: đỉnh nhỏ, tâm trục, cạnh; màu mặt suy từ tâm trục (mặt đối diện đỉnh V mang màu mà tâm V
/// THIẾU) — không giả định bảng màu chuẩn.
enum PyraPieces {
    private static let g = PyraGeometry.shared

    /// Ô (trong mặt) của đỉnh/tâm/cạnh theo vị trí trên mặt: apex, đáy trái, đáy phải.
    private static func cell(_ f: PyraFace, _ v: PyraVertex, tip: Bool) -> Int? {
        let c = g.corners[f]!
        switch v {
        case c.apex: return tip ? 0 : 2
        case c.left: return tip ? 4 : 5
        case c.right: return tip ? 8 : 7
        default: return nil
        }
    }

    /// Ba ô của đỉnh nhỏ / tâm trục của mỗi đỉnh, theo thứ tự mặt.
    static let tips: [PyraVertex: [Int]] = Dictionary(uniqueKeysWithValues: PyraVertex.allCases.map { v in
        (v, PyraFace.allCases.compactMap { f in cell(f, v, tip: true).map { f.rawValue * 9 + $0 } })
    })
    static let centers: [PyraVertex: [Int]] = Dictionary(uniqueKeysWithValues: PyraVertex.allCases.map { v in
        (v, PyraFace.allCases.compactMap { f in cell(f, v, tip: false).map { f.rawValue * 9 + $0 } })
    })

    /// Sáu cạnh (cặp đỉnh u-l, u-r, u-b, l-r, l-b, r-b), mỗi cạnh hai ô theo thứ tự mặt.
    static let edges: [[Int]] = {
        let vs = PyraVertex.allCases
        var out: [[Int]] = []
        for i in vs.indices {
            for j in (i + 1)..<vs.count {
                let a = vs[i], b = vs[j]
                out.append(PyraFace.allCases.compactMap { f -> Int? in
                    let c = g.corners[f]!
                    let pos = [c.apex, c.left, c.right]
                    guard let x = pos.firstIndex(of: a), let y = pos.firstIndex(of: b) else { return nil }
                    // (apex, trái) = 1, (apex, phải) = 3, (trái, phải) = 6.
                    let cellIndex: Int
                    switch Set([x, y]) {
                    case [0, 1]: cellIndex = 1
                    case [0, 2]: cellIndex = 3
                    default: cellIndex = 6
                    }
                    return f.rawValue * 9 + cellIndex
                })
            }
        }
        return out
    }()

    /// Màu của từng mặt suy từ tâm trục; `nil` khi tâm không đủ 3 màu khác nhau hoặc hai tâm thiếu cùng một màu.
    static func faceColors(_ f: PyraFacelets) -> [PyraFace: CubeColor]? {
        let all = Set(f.stickers)
        guard all.count == 4 else { return nil }
        var out: [PyraFace: CubeColor] = [:]
        for v in PyraVertex.allCases {
            let s = Set(centers[v]!.map { f.stickers[$0] })
            guard s.count == 3, let missing = all.subtracting(s).first else { return nil }
            out[v.opposite] = missing
        }
        return Set(out.values).count == 4 ? out : nil
    }

    /// Đổi nhãn màu sao cho mặt k mang nhãn k ở trạng thái đã giải.
    static func normalized(_ f: PyraFacelets) -> PyraFacelets? {
        guard let fc = faceColors(f) else { return nil }
        var map: [CubeColor: CubeColor] = [:]
        for (face, c) in fc { map[c] = CubeColor(raw: UInt8(face.rawValue)) }
        return PyraFacelets(stickers: f.stickers.map { map[$0]! })
    }

    /// Số lần vặn đỉnh nhỏ `v` theo chiều kim đồng hồ để đỉnh khớp tâm trục bên dưới (0…2); `nil` ⇒ không khớp được.
    static func tipTurns(_ f: PyraFacelets, _ v: PyraVertex) -> Int? {
        var s = f
        for k in 0..<3 {
            if zip(tips[v]!, centers[v]!).allSatisfy({ s.stickers[$0] == s.stickers[$1] }) { return k }
            s = s.applying(PyraMove(.tip(v)))
        }
        return nil
    }
}

/// Bảng của bộ giải và phép kiểm: mọi cấu hình cạnh (11 520) và tâm trục (81) đạt được bằng bước to, dựng một lần bằng
/// BFS từ khối đã giải (trên ô đã chuẩn hoá nhãn).
final class PyraTables: @unchecked Sendable {
    static let shared = PyraTables()

    let edgeIndex: [[UInt8]: Int]
    /// Khoá cạnh theo chỉ số (nghịch của `edgeIndex`).
    let edgeKeys: [[UInt8]]
    let centerIndex: [[UInt8]: Int]
    /// `edgeMove[i][m]`: chỉ số sau bước to thứ m (`PyraMove.bigMoves`).
    let edgeMove: [[Int]]
    let centerMove: [[Int]]
    let edgeDistance: [UInt8]
    let centerDistance: [UInt8]
    /// Bộ ba màu (theo thứ tự ô) đạt được của tâm trục mỗi đỉnh.
    let centerTriples: [PyraVertex: Set<[UInt8]>]

    static func edgeKey(_ f: PyraFacelets) -> [UInt8] { PyraPieces.edges.flatMap { $0 }.map { f.stickers[$0].raw } }
    static func centerKey(_ f: PyraFacelets) -> [UInt8] {
        PyraVertex.allCases.flatMap { PyraPieces.centers[$0]! }.map { f.stickers[$0].raw }
    }

    private init() {
        func bfs(_ key: (PyraFacelets) -> [UInt8]) -> ([[UInt8]: Int], [[Int]], [UInt8], [PyraFacelets]) {
            var index: [[UInt8]: Int] = [key(.solved): 0]
            var states = [PyraFacelets.solved]
            var dist: [UInt8] = [0]
            var moves: [[Int]] = []
            var head = 0
            while head < states.count {
                let s = states[head]
                var row: [Int] = []
                for m in PyraMove.bigMoves {
                    let t = s.applying(m)
                    let k = key(t)
                    if let i = index[k] {
                        row.append(i)
                    } else {
                        index[k] = states.count
                        row.append(states.count)
                        states.append(t)
                        dist.append(dist[head] + 1)
                    }
                }
                moves.append(row)
                head += 1
            }
            return (index, moves, dist, states)
        }
        let e = bfs(Self.edgeKey)
        let c = bfs(Self.centerKey)
        edgeIndex = e.0
        edgeKeys = e.3.map(Self.edgeKey)
        edgeMove = e.1
        edgeDistance = e.2
        centerIndex = c.0
        centerMove = c.1
        centerDistance = c.2
        var triples: [PyraVertex: Set<[UInt8]>] = [:]
        for s in c.3 {
            for v in PyraVertex.allCases { triples[v, default: []].insert(PyraPieces.centers[v]!.map { s.stickers[$0].raw }) }
        }
        centerTriples = triples
    }
}
