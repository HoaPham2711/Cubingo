import SwiftUI

/// Màn kiểm màu Pyraminx: 4 mặt RIÊNG, mỗi mặt đúng hướng và thứ tự như lúc quét (mặt 1–3 đỉnh lên, mặt 4 — đáy lật về
/// phía mình — đỉnh xuống) để người dùng so được với khối đang cầm. Ô nghi viền cam nhấp nháy.
struct PyraNetView: View {
    let facelets: [CubeColor?]
    let palette: CubePalette
    let suspects: Set<Int>
    let onTap: (Int) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var pulse = false

    struct Cell: Equatable {
        let facelet: Int
        /// Đa giác trong toạ độ 0…1 của khung quét.
        let polygon: [CGPoint]
    }

    struct Face {
        let number: Int
        let cells: [Cell]
    }

    /// Theo bước quét: ô ảnh k của khung bước ⇒ facelet `image[k]`.
    static let faces: [Face] = ScanProtocol.steps(for: .pyraminx).enumerated().map { i, st in
        Face(number: i + 1, cells: zip(st.image, st.layout.cells).map { Cell(facelet: $0, polygon: $1) })
    }

    var body: some View {
        let columns = sizeClass == .regular ? 4 : 2
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: columns), spacing: 14) {
            ForEach(Self.faces, id: \.number) { face in
                VStack(spacing: 6) {
                    faceView(face)
                        .aspectRatio(1 / (CGFloat(3).squareRoot() / 2), contentMode: .fit)
                    Text(String(localized: "Side \(face.number)"))
                        .scaledFont(size: 13, weight: .bold, design: .rounded)
                        .foregroundColor(DSColor.textSecondary)
                }
            }
        }
        .frame(maxWidth: 640)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { pulse = true }
        }
    }

    private func faceView(_ face: Face) -> some View {
        GeometryReader { geo in
            // Khung 0…1 của bước có tam giác chiếm dải giữa theo chiều dọc ⇒ giãn cho lấp khung vẽ.
            let pts = face.cells.flatMap(\.polygon)
            let minY = pts.map(\.y).min()!, maxY = pts.map(\.y).max()!
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .topLeading) {
                ForEach(face.cells, id: \.facelet) { c in
                    cell(c, map: { CGPoint(x: $0.x * w, y: ($0.y - minY) / (maxY - minY) * h) })
                }
            }
        }
    }

    private func cell(_ c: Cell, map: (CGPoint) -> CGPoint) -> some View {
        let pts = c.polygon.map(map)
        let inner = PyraTriangle(points: ScanCellLayout.scaled(pts, 0.84))
        let i = c.facelet
        let color: Color = facelets[i].map { c in
            let rgb = palette.rgb(c)
            return Color(.sRGB, red: rgb.r, green: rgb.g, blue: rgb.b, opacity: 1)
        } ?? Color(hex: 0xE8DDD3)
        let suspect = suspects.contains(i)
        return ZStack {
            PyraTriangle(points: pts).fill(Color(hex: 0x2B1D14))
            inner.fill(color)
            inner.stroke(DSColor.accent, lineWidth: suspect ? 3 : 0).opacity(suspect ? (pulse ? 1 : 0.25) : 0)
        }
        .contentShape(PyraTriangle(points: pts))
        .onTapGesture { onTap(i) }
        .accessibilityElement()
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(Text(facelets[i].map { palette.name($0) } ?? String(localized: "empty")))
        .accessibilityAction { onTap(i) }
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
