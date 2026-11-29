import CoreGraphics
import simd

/// Giao thức quét Pyraminx (spec §5.3): cầm đỉnh lên trên, một mặt hướng vào mình ⇒ `f`; xoay trái 120° ⇒ `r`; xoay
/// trái 120° ⇒ `l`; lật đáy về phía mình ⇒ `d`. Ánh xạ ô ảnh → facelet tính từ tư thế khối.
enum PyraScanProtocol {
    static let steps: [ScanStep] = {
        let plan: [(PyraFace, ScanTurn)] = [(.f, .none), (.r, .leftThird), (.l, .leftThird), (.d, .tiltAwayFromYou)]
        var q = ScanOrientation.rotation(.none)
        return plan.map { face, turn in
            q = simd_normalize(ScanOrientation.rotation(turn) * q)
            precondition(frontFace(q) == face, "giao thức quét Pyraminx lệch hình học")
            return ScanStep(face: .pyra(face), turn: turn, orientation: q, image: imageIndices(q))
        }
    }()

    /// Mặt hướng vào camera (pháp tuyến có z lớn nhất sau khi quay).
    static func frontFace(_ q: simd_quatf) -> PyraFace {
        let g = PyraGeometry.shared
        return PyraFace.allCases.max { q.act(g.normals[$0]!).z < q.act(g.normals[$1]!).z }!
    }

    /// 9 facelet camera thấy, theo thứ tự ô của khung tam giác (`ScanCellLayout.triangle`): đỉnh ảnh ở trên là đỉnh của
    /// mặt có y lớn nhất sau khi quay, hai đỉnh còn lại trái/phải theo x.
    static func imageIndices(_ q: simd_quatf) -> [Int] {
        let g = PyraGeometry.shared
        let face = frontFace(q)
        let c = g.corners[face]!
        let vs = [c.apex, c.left, c.right]
        let p = vs.map { q.act(g.vertices[$0]!) }
        let top = p.indices.max { p[$0].y < p[$1].y }!
        let rest = p.indices.filter { $0 != top }.sorted { p[$0].x < p[$1].x }
        let layout = ScanCellLayout.triangle.cells.map(ScanCellLayout.centroid)
        let la = CGPoint(x: 0.5, y: (1 - CGFloat(3).squareRoot() / 2) / 2)
        let lp = CGPoint(x: 0, y: (1 + CGFloat(3).squareRoot() / 2) / 2), lq = CGPoint(x: 1, y: lp.y)
        // Ảnh tam giác của khung theo vai trò trên/trái/phải của từng đỉnh mặt.
        var target: [Int: CGPoint] = [:]
        target[top] = la
        target[rest[0]] = lp
        target[rest[1]] = lq
        // Trọng tâm ô = tổ hợp lồi của 3 đỉnh mặt (toạ độ trọng tâm cố định theo apex / trái / phải của mặt).
        let base = face.rawValue * 9
        let mapped: [CGPoint] = (0..<9).map { k in
            let cell = g.cells[base + k]
            let w = barycentric(cell.reduce(SIMD3<Float>(0, 0, 0), +) / 3, g.vertices[vs[0]]!, g.vertices[vs[1]]!,
                                g.vertices[vs[2]]!)
            return CGPoint(x: CGFloat(w.x) * target[0]!.x + CGFloat(w.y) * target[1]!.x + CGFloat(w.z) * target[2]!.x,
                           y: CGFloat(w.x) * target[0]!.y + CGFloat(w.y) * target[1]!.y + CGFloat(w.z) * target[2]!.y)
        }
        return layout.map { l in
            base + (0..<9).min { hypot(mapped[$0].x - l.x, mapped[$0].y - l.y) < hypot(mapped[$1].x - l.x, mapped[$1].y - l.y) }!
        }
    }

    private static func barycentric(_ p: SIMD3<Float>, _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>)
        -> SIMD3<Float> {
        let v0 = b - a, v1 = c - a, v2 = p - a
        let d00 = simd_dot(v0, v0), d01 = simd_dot(v0, v1), d11 = simd_dot(v1, v1)
        let d20 = simd_dot(v2, v0), d21 = simd_dot(v2, v1)
        let den = d00 * d11 - d01 * d01
        let v = (d11 * d20 - d01 * d21) / den, w = (d00 * d21 - d01 * d20) / den
        return SIMD3(1 - v - w, v, w)
    }
}
