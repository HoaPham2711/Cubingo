import RealityKit
import simd

/// Mũi tên THẲNG cho bước Pyraminx (cùng kiểu `Cube3DArrow`): vẽ sát mặt thấy rõ nhất trong các mặt chạm lớp quay, qua
/// giữa các ô của lớp trên mặt đó, chỉ chiều các ô chạy. Xoay cả khối ⇒ trên mặt thấy rõ nhất.
enum Pyra3DArrow {
    struct Segment: Equatable {
        let start: SIMD3<Float>
        let end: SIMD3<Float>
    }

    /// `viewer` = hướng tới camera trong khung khối.
    static func segment(_ m: PyraMove, viewer: SIMD3<Float>) -> Segment {
        let g = PyraGeometry.shared, k = Pyra3DGeometry.scale
        let perm = g.permutation(m)
        let moved = Set(perm.indices.filter { perm[$0] != $0 })
        let faces = PyraFace.allCases.filter { f in moved.contains { $0 / 9 == f.rawValue } }
        let face = faces.max { simd_dot(g.normals[$0]!, viewer) < simd_dot(g.normals[$1]!, viewer) }!
        let n = g.normals[face]!
        let cells = moved.filter { $0 / 9 == face.rawValue }
        let mid = cells.map { g.centroids[$0] }.reduce(SIMD3<Float>(0, 0, 0), +) / Float(cells.count)
        let p = mid * k + n * 0.12
        let aa = PyraGeometry.axisAngle(m)
        let omega = aa.axis * (aa.radians < 0 ? -1 : 1)
        var v = simd_cross(omega, p)
        v -= n * simd_dot(v, n)
        let dir = simd_normalize(v)
        let len: Float
        switch m.kind {
        case .tip: len = 0.35
        case .big: len = 0.95
        case .rotation: len = 1.2
        }
        return Segment(start: p - dir * len, end: p + dir * len)
    }

    @MainActor
    static func make(_ m: PyraMove, viewer: SIMD3<Float>) -> Entity {
        let root = Entity()
        let s = segment(m, viewer: viewer)
        let material = UnlitMaterial(color: Cube3DArrow.color)
        let dir = simd_normalize(s.end - s.start)
        let head: Float = 0.34
        let shaftEnd = s.end - dir * head
        let shaft = ModelEntity(mesh: .generateCylinder(height: max(simd_length(shaftEnd - s.start), 0.05), radius: 0.065),
                                materials: [material])
        shaft.position = (s.start + shaftEnd) / 2
        shaft.orientation = simd_quatf(from: SIMD3(0, 1, 0), to: dir)
        root.addChild(shaft)
        let cone = ModelEntity(mesh: .generateCone(height: head, radius: 0.17), materials: [material])
        cone.position = s.end - dir * (head / 2)
        cone.orientation = simd_quatf(from: SIMD3(0, 1, 0), to: dir)
        root.addChild(cone)
        return root
    }
}
