import simd
import SwiftUI

/// Hình Pyraminx tĩnh (chiếu song song theo góc nhìn chuẩn của khối 3D) vẽ bằng `Canvas` — cho màn không có
/// `RealityView`. Vẽ các mặt quay về phía người xem, xa trước gần sau; carbon ⇒ lõi đen, màu ở viền.
struct PyraIsoView: View {
    let state: PyraFacelets
    let palette: CubePalette
    var style: ScanStyle = .solid

    var body: some View {
        Canvas { ctx, size in
            let g = PyraGeometry.shared
            let v = Cube3DController.view(.pyraminx)
            let q = simd_quatf(angle: v.pitch, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: v.yaw, axis: SIMD3(0, 1, 0))
            let pts = g.vertices.values.map { q.act($0) }
            let minX = pts.map(\.x).min()!, maxX = pts.map(\.x).max()!
            let minY = pts.map(\.y).min()!, maxY = pts.map(\.y).max()!
            let s = min(size.width / CGFloat(maxX - minX), size.height / CGFloat(maxY - minY)) * 0.92
            let cx = CGFloat(minX + maxX) / 2, cy = CGFloat(minY + maxY) / 2
            func p(_ w: SIMD3<Float>) -> CGPoint {
                let r = q.act(w)
                return CGPoint(x: size.width / 2 + (CGFloat(r.x) - cx) * s, y: size.height / 2 - (CGFloat(r.y) - cy) * s)
            }
            func tri(_ a: [SIMD3<Float>], inset k: Float) -> Path {
                let c = a.reduce(SIMD3<Float>(0, 0, 0), +) / Float(a.count)
                var path = Path()
                path.addLines(a.map { p(c + ($0 - c) * k) })
                path.closeSubpath()
                return path
            }
            let visible = PyraFace.allCases.filter { q.act(g.normals[$0]!).z > 0.05 }
                .sorted { q.act(g.normals[$0]!).z < q.act(g.normals[$1]!).z }
            for f in visible {
                let c = g.corners[f]!
                ctx.fill(tri([c.apex, c.left, c.right].map { g.vertices[$0]! }, inset: 1), with: .color(Color(hex: 0x1A1412)))
                for k in 0..<9 {
                    let i = f.rawValue * 9 + k
                    let rgb = palette.rgb(state.stickers[i])
                    ctx.fill(tri(g.cells[i], inset: 0.84),
                             with: .color(Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)))
                    if style == .carbon { ctx.fill(tri(g.cells[i], inset: 0.55), with: .color(Color(hex: 0x111111))) }
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel(Text("Your puzzle"))
    }
}
