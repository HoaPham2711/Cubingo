import simd

/// Hình học 3D Pyraminx cho `Puzzle3DGeometry`: 14 miếng (4 đỉnh nhỏ, 4 tâm trục, 6 cạnh), thân = ô lồi cắt tứ diện bằng
/// các nửa không gian của lớp (lõi bát diện không vẽ), co 0,96; sticker = tam giác ô co 0,82, nổi 0,01. Cả khối thu
/// `scale` để vừa khung như 3×3.
enum Pyra3DGeometry {
    static let scale: Float = 0.8
    static let bodyShrink: Float = 0.96
    static let stickerShrink: Float = 0.82
    static let stickerLift: Float = 0.01

    enum PieceKind: Equatable {
        case tip(PyraVertex)
        case center(PyraVertex)
        case edge(PyraVertex, PyraVertex)
    }

    /// Thứ tự miếng: đỉnh nhỏ u l r b, tâm trục u l r b, cạnh (u-l, u-r, u-b, l-r, l-b, r-b).
    static let kinds: [PieceKind] = {
        let vs = PyraVertex.allCases
        var out = vs.map(PieceKind.tip) + vs.map(PieceKind.center)
        for i in vs.indices { for j in (i + 1)..<vs.count { out.append(.edge(vs[i], vs[j])) } }
        return out
    }()

    /// Nửa không gian `dot(n, p) ≤ d` của từng loại miếng (t_V = độ cao theo trục đỉnh V).
    private static func halfSpaces(_ k: PieceKind) -> [(SIMD3<Float>, Float)] {
        let g = PyraGeometry.shared
        func u(_ v: PyraVertex) -> SIMD3<Float> { simd_normalize(g.vertices[v]!) }
        let lo = PyraGeometry.bigLayer, hi = PyraGeometry.tipLayer
        switch k {
        case .tip(let v):
            return [(-u(v), -hi)]
        case .center(let v):
            return [(-u(v), -lo), (u(v), hi)] + PyraVertex.allCases.filter { $0 != v }.map { (u($0), lo) }
        case let .edge(a, b):
            return [(-u(a), -lo), (-u(b), -lo)] + PyraVertex.allCases.filter { $0 != a && $0 != b }.map { (u($0), lo) }
        }
    }

    /// Miếng chứa một điểm (trọng tâm ô).
    private static func contains(_ k: PieceKind, _ p: SIMD3<Float>) -> Bool {
        halfSpaces(k).allSatisfy { simd_dot($0.0, p) <= $0.1 + 1e-4 }
    }

    static let geometry: Puzzle3DGeometry = {
        let g = PyraGeometry.shared
        let tetra: [[SIMD3<Float>]] = PyraFace.allCases.map { f in
            let c = g.corners[f]!
            return [c.apex, c.left, c.right].map { g.vertices[$0]! }
        }
        var pieces: [Puzzle3DPiece] = []
        for (id, k) in kinds.enumerated() {
            var poly = tetra
            for (n, d) in halfSpaces(k) { poly = clip(poly, n, d) }
            let pts = poly.flatMap { $0 }
            let center = pts.reduce(SIMD3<Float>(0, 0, 0), +) / Float(max(pts.count, 1))
            let body = poly.map { face in face.map { (center + ($0 - center) * bodyShrink - center) * scale } }
            let stickers: [Puzzle3DSticker] = (0..<36).filter { contains(k, g.centroids[$0]) }.map { i in
                let n = g.normals[PyraFace(rawValue: i / 9)!]!
                let c = g.centroids[i]
                let tri = g.cells[i].map { (c + ($0 - c) * stickerShrink + n * stickerLift - center) * scale }
                return Puzzle3DSticker(facelet: i, normal: n, shape: .triangle(tri))
            }
            pieces.append(Puzzle3DPiece(id: id, home: center * scale, body: .convex(body), stickers: stickers))
        }
        return Puzzle3DGeometry(
            kind: .pyraminx, pieces: pieces,
            membersOf: { m in
                let p = m.pyra!
                return kinds.indices.filter { i in
                    switch (p.kind, kinds[i]) {
                    case (.rotation, _): return true
                    case let (.tip(v), .tip(w)): return v == w
                    case let (.big(v), .tip(w)), let (.big(v), .center(w)): return v == w
                    case let (.big(v), .edge(a, b)): return v == a || v == b
                    default: return false
                    }
                }
            },
            axisAngleOf: { m in PyraGeometry.axisAngle(m.pyra!) },
            quarterOf: { [$0] })
    }()

    /// Cắt đa diện lồi (danh sách mặt, ngược chiều kim đồng hồ nhìn từ ngoài) bằng nửa không gian `dot(n, p) ≤ d`.
    static func clip(_ faces: [[SIMD3<Float>]], _ n: SIMD3<Float>, _ d: Float) -> [[SIMD3<Float>]] {
        var out: [[SIMD3<Float>]] = []
        var cut: [SIMD3<Float>] = []
        for f in faces {
            var poly: [SIMD3<Float>] = []
            for i in f.indices {
                let a = f[i], b = f[(i + 1) % f.count]
                let da = simd_dot(n, a) - d, db = simd_dot(n, b) - d
                if da <= 0 { poly.append(a) }
                if (da < 0 && db > 0) || (da > 0 && db < 0) {
                    let p = a + (b - a) * (da / (da - db))
                    poly.append(p)
                    cut.append(p)
                }
                if abs(da) < 1e-6 { cut.append(a) }
            }
            if poly.count >= 3 { out.append(poly) }
        }
        // Mặt cắt mới: các giao điểm xếp theo góc quanh pháp tuyến `n` (nhìn từ ngoài = từ phía +n).
        var unique: [SIMD3<Float>] = []
        for p in cut where !unique.contains(where: { simd_distance($0, p) < 1e-5 }) { unique.append(p) }
        if unique.count >= 3 {
            let c = unique.reduce(SIMD3<Float>(0, 0, 0), +) / Float(unique.count)
            let e1 = simd_normalize(unique[0] - c), e2 = simd_cross(n, e1)
            let sorted = unique.sorted { atan2(simd_dot($0 - c, e2), simd_dot($0 - c, e1)) < atan2(simd_dot($1 - c, e2), simd_dot($1 - c, e1)) }
            out.append(sorted)
        }
        return out
    }
}
