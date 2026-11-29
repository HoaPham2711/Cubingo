import simd

/// Hình học Pyraminx (spec + plan §PR 2): tứ diện đều bán kính ngoại tiếp 3, tâm ở gốc, x phải, y lên, z về phía
/// camera. Ô mỗi mặt nhìn từ ngoài, apex ở trên: hàng 0 `[0]`, hàng 1 `[1▲ 2▼ 3▲]`, hàng 2 `[4▲ 5▼ 6▲ 7▼ 8▲]`; đỉnh nhỏ
/// = ô 0/4/8, tâm trục = ô 2/5/7, cạnh = ô 1/3/6. Hoán vị bước tính từ hình học (không bảng tay).
struct PyraGeometry {
    static let shared = PyraGeometry()

    let vertices: [PyraVertex: SIMD3<Float>]
    let normals: [PyraFace: SIMD3<Float>]
    /// Ba đỉnh (apex, đáy trái, đáy phải) của mỗi mặt nhìn từ ngoài.
    let corners: [PyraFace: (apex: PyraVertex, left: PyraVertex, right: PyraVertex)]
    /// Ba đỉnh của từng ô (ngược kim đồng hồ nhìn từ ngoài), theo thứ tự facelet.
    let cells: [[SIMD3<Float>]]
    let centroids: [SIMD3<Float>]
    private let perms: [PyraMove: [Int]]
    private let gridRotation: [PyraFace: [Int]]

    /// Lớp theo đỉnh V, `t = dot(p, V/3)`: đỉnh nhỏ `t > 5/3`, hai tầng `t > 1/3`.
    static let tipLayer: Float = 5.0 / 3
    static let bigLayer: Float = 1.0 / 3

    private init() {
        let s6 = Float(6).squareRoot(), s2 = Float(2).squareRoot()
        let v: [PyraVertex: SIMD3<Float>] = [
            .u: SIMD3(0, 3, 0), .l: SIMD3(-s6, -1, s2), .r: SIMD3(s6, -1, s2), .b: SIMD3(0, -1, -2 * s2),
        ]
        vertices = v
        var corners: [PyraFace: (apex: PyraVertex, left: PyraVertex, right: PyraVertex)] = [:]
        var normals: [PyraFace: SIMD3<Float>] = [:]
        var cells: [[SIMD3<Float>]] = []
        for f in PyraFace.allCases {
            let others = PyraVertex.allCases.filter { $0.opposite != f }
            let apex: PyraVertex = f == .d ? .b : .u
            let base = others.filter { $0 != apex }
            let n = simd_normalize(others.map { v[$0]! }.reduce(SIMD3<Float>(0, 0, 0), +))
            normals[f] = n
            let a = v[apex]!
            var (bl, br) = (base[0], base[1])
            if simd_dot(simd_cross(v[bl]! - a, v[br]! - a), n) < 0 { swap(&bl, &br) }
            corners[f] = (apex, bl, br)
            let p = v[bl]!, q = v[br]!
            func g(_ i: Int, _ j: Int) -> SIMD3<Float> { a + Float(i) / 3 * (p - a) + Float(j) / 3 * (q - p) }
            for r in 0..<3 {
                for k in 0...r {
                    cells.append([g(r, k), g(r + 1, k), g(r + 1, k + 1)])
                    if k < r { cells.append([g(r, k), g(r + 1, k + 1), g(r, k + 1)]) }
                }
            }
        }
        self.corners = corners
        self.normals = normals
        self.cells = cells
        let cs = cells.map { $0.reduce(SIMD3<Float>(0, 0, 0), +) / 3 }
        centroids = cs

        func nearest(_ p: SIMD3<Float>, among: Range<Int>) -> Int {
            among.min { simd_distance(cs[$0], p) < simd_distance(cs[$1], p) }!
        }
        var perms: [PyraMove: [Int]] = [:]
        for m in PyraMove.bigMoves + PyraMove.tipMoves + PyraMove.rotations {
            let aa = Self.axisAngle(m, vertices: v)
            let q = simd_quatf(angle: aa.radians, axis: aa.axis)
            let limit: Float
            switch m.kind {
            case .big: limit = Self.bigLayer
            case .tip: limit = Self.tipLayer
            case .rotation: limit = -.infinity
            }
            var perm = Array(cs.indices)
            for j in cs.indices where simd_dot(cs[j], aa.axis) > limit {
                let k = nearest(q.act(cs[j]), among: cs.indices)
                perm[k] = j
            }
            perms[m] = perm
        }
        self.perms = perms
        var gridRotation: [PyraFace: [Int]] = [:]
        for f in PyraFace.allCases {
            let q = simd_quatf(angle: 2 * .pi / 3, axis: normals[f]!)
            let range = (f.rawValue * 9)..<(f.rawValue * 9 + 9)
            gridRotation[f] = range.map { nearest(q.act(cs[$0]), among: range) - f.rawValue * 9 }
        }
        self.gridRotation = gridRotation
    }

    /// Trục (đơn vị, hướng ra đỉnh) + góc của cả bước: xuôi = −2π/3 (kim đồng hồ nhìn đỉnh từ ngoài).
    static func axisAngle(_ m: PyraMove, vertices: [PyraVertex: SIMD3<Float>] = shared.vertices)
        -> (axis: SIMD3<Float>, radians: Float) {
        (simd_normalize(vertices[m.vertex]!), (m.turns == 1 ? -1 : 1) * 2 * .pi / 3)
    }

    /// `perm[i]` = ô nguồn của ô `i` sau bước (như `CubeGeometry`).
    func permutation(_ m: PyraMove) -> [Int] { perms[m]! }

    /// Xoay lưới một mặt 120°: `rot[c]` = ô (trong mặt) mà ô `c` tới.
    func cellRotation(_ f: PyraFace) -> [Int] { gridRotation[f]! }

    /// Độ cao của điểm theo trục đỉnh `v` (đỉnh = 3, mặt đối diện = −1).
    func height(_ p: SIMD3<Float>, _ v: PyraVertex) -> Float { simd_dot(p, simd_normalize(vertices[v]!)) }
}
