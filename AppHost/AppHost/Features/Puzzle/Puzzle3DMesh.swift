import RealityKit
import simd

/// Lưới tam giác cho thân/sticker không phải hộp (đa diện lồi, lăng trụ mỏng).
enum Puzzle3DMesh {
    /// Đa diện lồi từ các mặt đa giác (đỉnh ngược chiều kim đồng hồ nhìn từ ngoài); pháp tuyến phẳng theo mặt.
    static func convex(_ faces: [[SIMD3<Float>]]) -> MeshResource {
        var positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [], indices: [UInt32] = []
        for f in faces where f.count >= 3 {
            let n = simd_normalize(simd_cross(f[1] - f[0], f[2] - f[0]))
            let base = UInt32(positions.count)
            positions += f
            normals += Array(repeating: n, count: f.count)
            for k in 1..<(f.count - 1) { indices += [base, base + UInt32(k), base + UInt32(k + 1)] }
        }
        var d = MeshDescriptor(name: "convex")
        d.positions = MeshBuffers.Positions(positions)
        d.normals = MeshBuffers.Normals(normals)
        d.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [d])) ?? .generateBox(size: 0.01)
    }

    /// Lăng trụ mỏng: đa giác `top` (ngược chiều kim đồng hồ nhìn từ ngoài) và mặt đáy lùi vào `depth` theo pháp tuyến.
    static func prism(_ top: [SIMD3<Float>], depth: Float) -> MeshResource {
        guard top.count >= 3 else { return .generateBox(size: 0.01) }
        let n = simd_normalize(simd_cross(top[1] - top[0], top[2] - top[0]))
        let bottom = top.map { $0 - n * depth }
        var faces: [[SIMD3<Float>]] = [top, bottom.reversed()]
        for i in top.indices {
            let j = (i + 1) % top.count
            faces.append([top[j], top[i], bottom[i], bottom[j]])
        }
        return convex(faces)
    }
}
