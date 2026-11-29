import CoreGraphics
import CoreVideo

/// Tìm tam giác mặt Pyraminx trong ảnh: mặt nạ pixel lõi carbon (xám tối ít sắc — khác nền gỗ, tường, da tay); khối dán
/// thường (không có lõi) ⇒ mặt nạ pixel nhựa nhiều sắc. Ba góc = trung bình 2 % điểm xa nhất theo ba hướng góc của tam
/// giác đều (đỉnh lẻ lên hoặc xuống như khung), giãn từ trọng tâm theo tỉ lệ lõi/ô. Kiểm hợp lý (cỡ, độ đều, vị trí) —
/// sai ⇒ `nil` (dùng khung cố định).
enum ScanTriangle {
    /// Viền nhựa ≈ 10 % cạnh ô (ảnh khối carbon của user) ⇒ biên vùng lõi lùi vào ≈ 6 % bán kính nội tiếp tam giác.
    static let carbonExpand: CGFloat = 0.06
    static let stride = 3

    static func detect(_ buffer: CVPixelBuffer, expected: [CGPoint], previous: [CGPoint]?) -> [CGPoint]? {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        guard let raw = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        let base = raw.assumingMemoryBound(to: UInt8.self)
        let xs = expected.map(\.x), ys = expected.map(\.y)
        let side = hypot(expected[1].x - expected[2].x, expected[1].y - expected[2].y)
        let region = CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
            .insetBy(dx: -side * 0.25, dy: -side * 0.25)
        let x0 = max(Int(region.minX), 0), x1 = min(Int(region.maxX), w)
        let y0 = max(Int(region.minY), 0), y1 = min(Int(region.maxY), h)
        guard x1 > x0, y1 > y0 else { return nil }
        var carbon: [CGPoint] = [], chroma: [CGPoint] = []
        for y in Swift.stride(from: y0, to: y1, by: stride) {
            let line = base + y * row
            for x in Swift.stride(from: x0, to: x1, by: stride) {
                let p = line + x * 4
                let c = CubeRGB(r: Double(p[2]) / 255, g: Double(p[1]) / 255, b: Double(p[0]) / 255)
                let lab = CubeColorMath.lab(c)
                let ch = (lab.y * lab.y + lab.z * lab.z).squareRoot()
                let q = CGPoint(x: CGFloat(x), y: CGFloat(y))
                if ch < 14, lab.x > 12, lab.x < 62 { carbon.append(q) } else if ch >= 45 { chroma.append(q) }
            }
        }
        let minPoints = max(30, Int(side * side / CGFloat(stride * stride) * 0.08))
        let (points, expand): ([CGPoint], CGFloat) = carbon.count >= minPoints ? (carbon, carbonExpand) : (chroma, 0)
        guard points.count >= minPoints else { return nil }
        // Ba đường biên: pháp tuyến ngoài của cạnh trái, cạnh phải, cạnh đáy (ảnh: y hướng xuống; khung đỉnh xuống ⇒ lật).
        let apexUp = expected[0].y < expected[1].y
        let s: CGFloat = apexUp ? 1 : -1
        let normals = [CGPoint(x: -0.866, y: -0.5 * s), CGPoint(x: 0.866, y: -0.5 * s), CGPoint(x: 0, y: s)]
        // Đường tựa = phân vị 99 % (bỏ vài điểm nhiễu) của hình chiếu lên pháp tuyến.
        var support = normals.map { n -> CGFloat in
            let d = points.map { $0.x * n.x + $0.y * n.y }.sorted()
            return d[min(d.count - 1, Int(CGFloat(d.count) * 0.99))]
        }
        // Lõi carbon nằm lùi vào trong viền ⇒ đẩy ba đường ra một phần bán kính nội tiếp.
        let inradius = (support[0] + support[1] + support[2]) / 3
        support = support.map { $0 + inradius * expand }
        func meet(_ i: Int, _ j: Int) -> CGPoint {
            let a = normals[i], b = normals[j]
            let det = a.x * b.y - a.y * b.x
            return CGPoint(x: (support[i] * b.y - a.y * support[j]) / det, y: (a.x * support[j] - support[i] * b.x) / det)
        }
        // Thứ tự như `triangleOutline`: đỉnh lẻ, đáy trái, đáy phải.
        var corners = [meet(0, 1), meet(0, 2), meet(1, 2)]
        let c = CGPoint(x: corners.map(\.x).reduce(0, +) / 3, y: corners.map(\.y).reduce(0, +) / 3)
        // Hợp lý: cạnh 0,55…1,6 lần khung, gần đều, trọng tâm trong vùng tìm.
        let sides = (0..<3).map { hypot(corners[$0].x - corners[($0 + 1) % 3].x, corners[$0].y - corners[($0 + 1) % 3].y) }
        guard sides.allSatisfy({ $0 > side * 0.55 && $0 < side * 1.6 }), sides.max()! / sides.min()! < 1.35,
              region.contains(c) else { return nil }
        if let previous, zip(previous, corners).allSatisfy({ hypot($0.x - $1.x, $0.y - $1.y) < side * 0.25 }) {
            corners = zip(previous, corners).map { CGPoint(x: ($0.x + $1.x) / 2, y: ($0.y + $1.y) / 2) }
        }
        return corners
    }

    /// Ánh xạ affine điểm `p` từ tam giác `a` sang tam giác `b` (cùng thứ tự đỉnh).
    static func affine(_ p: CGPoint, from a: [CGPoint], to b: [CGPoint]) -> CGPoint {
        let v0 = CGPoint(x: a[1].x - a[0].x, y: a[1].y - a[0].y), v1 = CGPoint(x: a[2].x - a[0].x, y: a[2].y - a[0].y)
        let v2 = CGPoint(x: p.x - a[0].x, y: p.y - a[0].y)
        let den = v0.x * v1.y - v1.x * v0.y
        let u = (v2.x * v1.y - v1.x * v2.y) / den, v = (v0.x * v2.y - v2.x * v0.y) / den
        return CGPoint(x: b[0].x + u * (b[1].x - b[0].x) + v * (b[2].x - b[0].x),
                       y: b[0].y + u * (b[1].y - b[0].y) + v * (b[2].y - b[0].y))
    }
}
