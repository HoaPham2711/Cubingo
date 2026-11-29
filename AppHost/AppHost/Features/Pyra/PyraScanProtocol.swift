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
            return ScanStep(face: .pyra(face), turn: turn, orientation: q, image: imageIndices(q), layout: layout(q))
        }
    }()

    /// Mặt hướng vào camera (pháp tuyến có z lớn nhất sau khi quay).
    static func frontFace(_ q: simd_quatf) -> PyraFace {
        let g = PyraGeometry.shared
        return PyraFace.allCases.max { q.act(g.normals[$0]!).z < q.act(g.normals[$1]!).z }!
    }

    /// Vai trò của ba đỉnh mặt trước camera: đỉnh "lẻ" (đứng riêng trên hoặc dưới) + hai đỉnh còn lại trái/phải theo x.
    private static func roles(_ q: simd_quatf) -> (face: PyraFace, apex: PyraVertex, left: PyraVertex, right: PyraVertex,
                                                   apexUp: Bool) {
        let g = PyraGeometry.shared
        let face = frontFace(q)
        let c = g.corners[face]!
        let vs = [c.apex, c.left, c.right].sorted { q.act(g.vertices[$0]!).y < q.act(g.vertices[$1]!).y }
        let y = vs.map { q.act(g.vertices[$0]!).y }
        // Đỉnh xa nhất so với đỉnh giữa theo y là đỉnh lẻ: mặt bên ⇒ đỉnh U ở trên; mặt đáy lật về phía mình ⇒ đỉnh ở dưới.
        let apexUp = y[2] - y[1] >= y[1] - y[0]
        let apex = apexUp ? vs[2] : vs[0]
        let pair = vs.filter { $0 != apex }.sorted { q.act(g.vertices[$0]!).x < q.act(g.vertices[$1]!).x }
        return (face, apex, pair[0], pair[1], apexUp)
    }

    /// Khung tam giác camera thấy ở tư thế `q`.
    static func layout(_ q: simd_quatf) -> ScanCellLayout { roles(q).apexUp ? .triangle : .triangleDown }

    /// 9 facelet camera thấy, theo thứ tự ô của khung `layout(q)` (ô đánh số từ đỉnh lẻ, hàng đỉnh trước, trái → phải).
    static func imageIndices(_ q: simd_quatf) -> [Int] {
        let g = PyraGeometry.shared
        let r = roles(q)
        let cells = layout(q).cells
        let pts = cells.flatMap { $0 }
        let xs = pts.map(\.x), ys = pts.map(\.y)
        let la = CGPoint(x: 0.5, y: r.apexUp ? ys.min()! : ys.max()!)
        let baseY = r.apexUp ? ys.max()! : ys.min()!
        let lp = CGPoint(x: xs.min()!, y: baseY), lq = CGPoint(x: xs.max()!, y: baseY)
        let a = g.vertices[r.apex]!, b = g.vertices[r.left]!, c = g.vertices[r.right]!
        let base = r.face.rawValue * 9
        let mapped: [CGPoint] = (0..<9).map { k in
            let w = barycentric(g.centroids[base + k], a, b, c)
            return CGPoint(x: CGFloat(w.x) * la.x + CGFloat(w.y) * lp.x + CGFloat(w.z) * lq.x,
                           y: CGFloat(w.x) * la.y + CGFloat(w.y) * lp.y + CGFloat(w.z) * lq.y)
        }
        return cells.map(ScanCellLayout.centroid).map { l in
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
