import Foundation

/// Just solve it Pyraminx: vặn đỉnh nhỏ trước (≤ 4 bước), rồi lời giải NGẮN NHẤT bằng bước to (≤ 11) — IDA* trên chỉ số
/// cạnh × tâm của `PyraTables`, heuristic = max(khoảng cách cạnh, khoảng cách tâm). `nil` ⇒ khối không hợp lệ.
enum PyraSolver {
    static func solve(_ f: PyraFacelets) -> [PyraMove]? {
        guard PyraValidation.firstIssue(f, confidence: nil) == nil, var n = PyraPieces.normalized(f) else { return nil }
        var out: [PyraMove] = []
        for v in PyraVertex.allCases {
            guard let k = PyraPieces.tipTurns(n, v) else { return nil }
            // Đỉnh phải vặn k nấc xuôi để khớp; 2 nấc xuôi = 1 nấc ngược.
            if k == 0 { continue }
            let m = PyraMove(.tip(v), k == 1 ? 1 : 2)
            out.append(m)
            n = n.applying(m)
        }
        let t = PyraTables.shared
        guard let e0 = t.edgeIndex[PyraTables.edgeKey(n)], let c0 = t.centerIndex[PyraTables.centerKey(n)] else {
            return nil
        }
        var path: [Int] = []
        func search(_ e: Int, _ c: Int, _ depth: Int, _ last: Int) -> Bool {
            let h = Int(max(t.edgeDistance[e], t.centerDistance[c]))
            if h == 0 { return true }
            if h > depth { return false }
            for m in 0..<PyraMove.bigMoves.count where m / 2 != last {
                path.append(m)
                if search(t.edgeMove[e][m], t.centerMove[c][m], depth - 1, m / 2) { return true }
                path.removeLast()
            }
            return false
        }
        for depth in 0...14 where search(e0, c0, depth, -1) {
            return out + path.map { PyraMove.bigMoves[$0] }
        }
        return nil
    }
}

enum PyraSolverError: Error { case invalid }
