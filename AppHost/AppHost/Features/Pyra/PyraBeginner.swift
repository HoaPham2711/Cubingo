import Foundation

/// Công thức có tên của tầng cuối Pyraminx (cầm màu nền ở đáy, đỉnh U ở trên).
enum PyraAlgorithm: CaseIterable, Hashable {
    case cycleLeft, cycleRight, flip

    var moves: [PyraMove] {
        switch self {
        case .cycleLeft: return PyraMove.parse("R U R' U R U R'")!
        case .cycleRight: return PyraMove.parse("R' U' R U' R' U' R")!
        case .flip: return PyraMove.parse("R' L R L' U L' U' L")!
        }
    }
}

/// Cách cầm Pyraminx: màu mặt đáy và mặt trước (theo tâm trục).
enum PyraHold {
    static func hold(of f: PyraFacelets) -> (bottom: CubeColor, front: CubeColor)? {
        guard let fc = PyraPieces.faceColors(f) else { return nil }
        return (fc[.d]!, fc[.f]!)
    }

    /// Ít bước xoay cả khối nhất để mặt màu `bottom` xuống đáy (BFS, tối đa 2 bước).
    static func rotations(from f: PyraFacelets, bottom: CubeColor) -> [PyraMove] {
        var queue: [(PyraFacelets, [PyraMove])] = [(f, [])]
        var head = 0
        while head < queue.count {
            let (s, path) = queue[head]
            head += 1
            if PyraPieces.faceColors(s)?[.d] == bottom { return path }
            guard path.count < 2 else { continue }
            for m in PyraMove.rotations { queue.append((s.applying(m), path + [m])) }
        }
        return []
    }
}

/// Teach me Pyraminx — 4 chặng (spec §5.5): Tips ⇒ Centers ⇒ (đổi tay cầm: màu nền xuống đáy) First layer ⇒ Last layer.
/// Luôn đúng 4 chặng; chặng đã đạt ⇒ `steps` rỗng.
enum PyraBeginner {
    static func solve(_ start: PyraFacelets, base: CubeColor) -> [SolverStage] {
        var f = start
        var stages: [SolverStage] = []
        func add(_ kind: SolverStageKind, _ build: (inout Builder) -> Void) {
            var b = Builder(start: f)
            build(&b)
            stages.append(SolverStage(kind: kind, steps: b.steps, start: .pyra(f)))
            f = b.state
        }
        add(.pyraTips) { b in
            for v in PyraVertex.allCases {
                guard let k = PyraPieces.tipTurns(b.state, v), k > 0 else { continue }
                let c = colors(b.state, v)
                b.group([PyraMove(.tip(v), k == 1 ? 1 : 2)], reason: .pyraTip(c[0], c[1], c[2]))
            }
        }
        add(.pyraCenters) { b in
            for v in PyraVertex.allCases {
                guard let k = centerTurns(b.state, v), k > 0 else { continue }
                let c = colors(b.state, v)
                b.group([PyraMove(.big(v), k == 1 ? 1 : 2)], reason: .pyraCenter(c[0], c[1], c[2]))
            }
        }
        add(.pyraFirstLayer) { b in
            // Đổi tay cầm: màu nền xuống đáy (khối đã giải thì không bắt xoay).
            if !b.state.isSolved { b.group(PyraHold.rotations(from: b.state, bottom: base), reason: nil) }
            for slot in bottomSlots {
                let solvedSet = bottomSlots.filter { $0 <= slot }
                guard let ms = search(b.state, goal: solvedSet, maxDepth: 8), !ms.isEmpty else { continue }
                // Miếng cần đặt vào ô `slot` = miếng mang màu hai mặt của ô đó.
                let fc = PyraPieces.faceColors(b.state)!
                let pair = PyraPieces.edges[slot].map { fc[PyraFace(rawValue: $0 / 9)!]! }
                b.group(ms, reason: .pyraBottomEdge(pair[0], pair[1]))
            }
        }
        add(.pyraLastLayer) { b in
            let ll = lastLayerPlan(b.state)
            var first = true
            for part in ll.parts {
                b.group(part.moves, reason: first ? .pyraLastEdges : nil, algorithm: part.algorithm)
                first = false
            }
        }
        return stages
    }

    // MARK: - Phụ trợ

    struct Builder {
        private(set) var state: PyraFacelets
        private(set) var steps: [SolverStep] = []

        init(start: PyraFacelets) { state = start }

        /// Bước xoay cả khối luôn mang `.pyraHold` của cách cầm SAU bước đó; lý do khác gắn vào bước đầu nhóm.
        mutating func group(_ moves: [PyraMove], reason: SolverReason?, algorithm: PyraAlgorithm? = nil) {
            var pending = reason
            for m in moves {
                state = state.applying(m)
                if m.isRotation, let h = PyraHold.hold(of: state) {
                    steps.append(SolverStep(move: .pyra(m), reason: .pyraHold(bottom: h.bottom, front: h.front),
                                            algorithm: nil))
                } else {
                    steps.append(SolverStep(move: .pyra(m), reason: pending, algorithm: nil, pyraAlgorithm: algorithm))
                    pending = nil
                }
            }
        }
    }

    /// Ba màu của các mặt kề đỉnh `v` (theo thứ tự mặt).
    private static func colors(_ f: PyraFacelets, _ v: PyraVertex) -> [CubeColor] {
        let fc = PyraPieces.faceColors(f)!
        return PyraFace.allCases.filter { $0 != v.opposite }.map { fc[$0]! }
    }

    /// Số lần vặn to đỉnh `v` để tâm trục khớp màu mặt (0…2).
    static func centerTurns(_ f: PyraFacelets, _ v: PyraVertex) -> Int? {
        guard let fc = PyraPieces.faceColors(f) else { return nil }
        var s = f
        for k in 0..<3 {
            if PyraPieces.centers[v]!.allSatisfy({ s.stickers[$0] == fc[PyraFace(rawValue: $0 / 9)!] }) { return k }
            s = s.applying(PyraMove(.big(v)))
        }
        return nil
    }

    /// Ô cạnh đáy (l-r, l-b, r-b) và cạnh trên (u-l, u-r, u-b) trong `PyraPieces.edges`.
    static let bottomSlots = [3, 4, 5]
    static let topSlots = [0, 1, 2]

    private static func slotSolved(_ key: [UInt8], _ slot: Int) -> Bool {
        let e = PyraPieces.edges[slot]
        return key[2 * slot] == UInt8(e[0] / 9) && key[2 * slot + 1] == UInt8(e[1] / 9)
    }

    /// IDA* trên chỉ số cạnh × tâm: đích = tâm đúng + mọi ô cạnh trong `goal` đúng. `nil` ⇒ không thấy trong `maxDepth`.
    static func search(_ f: PyraFacelets, goal: [Int], maxDepth: Int) -> [PyraMove]? {
        guard let n = PyraPieces.normalized(f) else { return nil }
        let t = PyraTables.shared
        guard let e0 = t.edgeIndex[PyraTables.edgeKey(n)], let c0 = t.centerIndex[PyraTables.centerKey(n)] else {
            return nil
        }
        var path: [Int] = []
        func done(_ e: Int, _ c: Int) -> Bool { c == 0 && goal.allSatisfy { slotSolved(t.edgeKeys[e], $0) } }
        func dfs(_ e: Int, _ c: Int, _ depth: Int, _ last: Int) -> Bool {
            if done(e, c) { return true }
            if depth == 0 || Int(t.centerDistance[c]) > depth { return false }
            for m in 0..<PyraMove.bigMoves.count where m / 2 != last {
                path.append(m)
                if dfs(t.edgeMove[e][m], t.centerMove[c][m], depth - 1, m / 2) { return true }
                path.removeLast()
            }
            return false
        }
        for depth in 0...maxDepth where dfs(e0, c0, depth, -1) { return path.map { PyraMove.bigMoves[$0] } }
        return nil
    }

    struct LastLayerPart {
        let moves: [PyraMove]
        let algorithm: PyraAlgorithm?
    }

    struct LastLayerPlan {
        let parts: [LastLayerPart]
        /// `true` ⇒ chỉ dùng bước căn U + công thức có tên.
        let named: Bool
        var moves: [PyraMove] { parts.flatMap(\.moves) }
    }

    /// Tầng cuối (khối đã cầm màu nền ở đáy): căn U ⇒ tối đa hai công thức có tên ⇒ căn U. Không tổ hợp nào giải được
    /// (không xảy ra — test vét cạn gác) ⇒ IDA* trần.
    static func lastLayerPlan(_ f: PyraFacelets) -> LastLayerPlan {
        if f.isSolved { return LastLayerPlan(parts: [], named: true) }
        let us: [[PyraMove]] = [[], [PyraMove(.big(.u))], [PyraMove(.big(.u), 2)]]
        let algs: [PyraAlgorithm?] = [nil] + PyraAlgorithm.allCases
        var best: [LastLayerPart]?
        for a1 in algs {
            for a2 in algs where a1 != nil || a2 == nil {
                for pre in us {
                    for post in us {
                        var parts: [LastLayerPart] = []
                        if !pre.isEmpty { parts.append(LastLayerPart(moves: pre, algorithm: nil)) }
                        if let a1 { parts.append(LastLayerPart(moves: a1.moves, algorithm: a1)) }
                        if let a2 { parts.append(LastLayerPart(moves: a2.moves, algorithm: a2)) }
                        if !post.isEmpty { parts.append(LastLayerPart(moves: post, algorithm: nil)) }
                        let ms = parts.flatMap(\.moves)
                        guard f.applying(ms).isSolved else { continue }
                        if best == nil || ms.count < best!.flatMap(\.moves).count { best = parts }
                    }
                }
            }
            if best != nil, a1 == nil { break }
        }
        if let best { return LastLayerPlan(parts: best, named: true) }
        let raw = search(f, goal: topSlots + bottomSlots, maxDepth: 11) ?? []
        return LastLayerPlan(parts: [LastLayerPart(moves: raw, algorithm: nil)], named: false)
    }

    /// Như `lastLayerPlan` (test).
    static func lastLayer(_ f: PyraFacelets) -> (moves: [PyraMove], named: Bool) {
        let p = lastLayerPlan(f)
        return (p.moves, p.named)
    }
}
