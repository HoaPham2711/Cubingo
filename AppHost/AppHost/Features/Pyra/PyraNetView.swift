import simd
import SwiftUI

/// Sơ đồ Pyraminx trải phẳng: mặt trước `f` đứng giữa (đỉnh lên), ba mặt kia lật ra quanh nó thành một tam giác lớn
/// đỉnh xuống — `l` trái, `r` phải, `d` dưới; cạnh kề đúng như khối thật. Ô nghi viền cam nhấp nháy.
struct PyraNetView: View {
    let facelets: [CubeColor?]
    let palette: CubePalette
    let suspects: Set<Int>
    let onTap: (Int) -> Void

    @State private var pulse = false

    private static let h = CGFloat(3).squareRoot() / 2

    /// Vị trí (đơn vị cạnh mặt = 1) của từng đỉnh khối trên sơ đồ, theo mặt.
    private static let corners: [PyraFace: [PyraVertex: CGPoint]] = [
        .f: [.u: CGPoint(x: 1, y: 0), .l: CGPoint(x: 0.5, y: h), .r: CGPoint(x: 1.5, y: h)],
        .l: [.u: CGPoint(x: 1, y: 0), .l: CGPoint(x: 0.5, y: h), .b: CGPoint(x: 0, y: 0)],
        .r: [.u: CGPoint(x: 1, y: 0), .r: CGPoint(x: 1.5, y: h), .b: CGPoint(x: 2, y: 0)],
        .d: [.l: CGPoint(x: 0.5, y: h), .r: CGPoint(x: 1.5, y: h), .b: CGPoint(x: 1, y: 2 * h)],
    ]

    /// Tam giác (đơn vị sơ đồ) của từng ô: ánh xạ toạ độ trọng tâm của đỉnh ô trên khối 3D sang sơ đồ.
    static let cells: [[CGPoint]] = {
        let g = PyraGeometry.shared
        return (0..<36).map { i in
            let f = PyraFace(rawValue: i / 9)!
            let c = g.corners[f]!
            let vs = [c.apex, c.left, c.right]
            let a = g.vertices[vs[0]]!, b = g.vertices[vs[1]]!, d = g.vertices[vs[2]]!
            let pa = corners[f]![vs[0]]!, pb = corners[f]![vs[1]]!, pd = corners[f]![vs[2]]!
            return g.cells[i].map { p in
                let w = barycentric(p, a, b, d)
                return CGPoint(x: CGFloat(w.x) * pa.x + CGFloat(w.y) * pb.x + CGFloat(w.z) * pd.x,
                               y: CGFloat(w.x) * pa.y + CGFloat(w.y) * pb.y + CGFloat(w.z) * pd.y)
            }
        }
    }()

    private static func barycentric(_ p: SIMD3<Float>, _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>)
        -> SIMD3<Float> {
        let v0 = b - a, v1 = c - a, v2 = p - a
        let d00 = simd_dot(v0, v0), d01 = simd_dot(v0, v1), d11 = simd_dot(v1, v1)
        let d20 = simd_dot(v2, v0), d21 = simd_dot(v2, v1)
        let den = d00 * d11 - d01 * d01
        let v = (d11 * d20 - d01 * d21) / den, w = (d00 * d21 - d01 * d20) / den
        return SIMD3(1 - v - w, v, w)
    }

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 2
            ZStack(alignment: .topLeading) {
                ForEach(0..<36, id: \.self) { i in cell(i, scale: s) }
            }
        }
        .aspectRatio(1 / Self.h, contentMode: .fit)
        .frame(maxWidth: 520)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    private func cell(_ i: Int, scale s: CGFloat) -> some View {
        let pts = Self.cells[i].map { CGPoint(x: $0.x * s, y: $0.y * s) }
        let shape = PyraTriangle(points: Self.inset(pts, 0.86))
        let color: Color = facelets[i].map { c in
            let rgb = palette.rgb(c)
            return Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
        } ?? Color(hex: 0xE8DDD3)
        let suspect = suspects.contains(i)
        return ZStack {
            PyraTriangle(points: pts).fill(Color(hex: 0x2B1D14))
            shape.fill(color)
            shape.stroke(DSColor.accent, lineWidth: suspect ? 3 : 0).opacity(suspect ? (pulse ? 1 : 0.25) : 0)
        }
        .contentShape(PyraTriangle(points: pts))
        .onTapGesture { onTap(i) }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(facelets[i].map { palette.name($0) } ?? String(localized: "empty")))
        .accessibilityAction { onTap(i) }
    }

    private static func inset(_ p: [CGPoint], _ k: CGFloat) -> [CGPoint] {
        let c = CGPoint(x: p.map(\.x).reduce(0, +) / 3, y: p.map(\.y).reduce(0, +) / 3)
        return p.map { CGPoint(x: c.x + ($0.x - c.x) * k, y: c.y + ($0.y - c.y) * k) }
    }
}

/// Tam giác theo 3 điểm tuyệt đối trong khung.
struct PyraTriangle: Shape {
    let points: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        return p
    }
}
