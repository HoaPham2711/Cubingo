import CoreGraphics

/// Các ô của khung quét theo thứ tự đọc ảnh: đa giác trong toạ độ 0…1 của khung (khung = hình vuông giữa ảnh, cạnh
/// `ScanSampler.frameFraction` cạnh ngắn).
struct ScanCellLayout: Equatable {
    let cells: [[CGPoint]]

    static func of(_ kind: PuzzleKind) -> ScanCellLayout {
        switch kind {
        case .cube3: return square(3)
        case .pyraminx: return triangle
        }
    }

    /// Tam giác đều đáy nằm ngang, cạnh = cạnh khung, căn giữa; 9 ô theo thứ tự ô Pyraminx (hàng trên → dưới,
    /// trái → phải).
    static let triangle = triangle(apexUp: true)
    /// Tam giác đỉnh chĩa xuống (mặt đáy lật về phía mình); ô vẫn đánh số từ đỉnh (hàng đỉnh trước, trái → phải).
    static let triangleDown = triangle(apexUp: false)

    private static func triangle(apexUp: Bool) -> ScanCellLayout {
        let h = CGFloat(3).squareRoot() / 2
        let top = (1 - h) / 2, bottom = (1 + h) / 2
        let a = CGPoint(x: 0.5, y: apexUp ? top : bottom)
        let p = CGPoint(x: 0, y: apexUp ? bottom : top), q = CGPoint(x: 1, y: apexUp ? bottom : top)
        func g(_ i: Int, _ j: Int) -> CGPoint {
            CGPoint(x: a.x + CGFloat(i) / 3 * (p.x - a.x) + CGFloat(j) / 3 * (q.x - p.x),
                    y: a.y + CGFloat(i) / 3 * (p.y - a.y) + CGFloat(j) / 3 * (q.y - p.y))
        }
        var cells: [[CGPoint]] = []
        for r in 0..<3 {
            for k in 0...r {
                cells.append([g(r, k), g(r + 1, k), g(r + 1, k + 1)])
                if k < r { cells.append([g(r, k), g(r + 1, k + 1), g(r, k + 1)]) }
            }
        }
        return ScanCellLayout(cells: cells)
    }

    /// Ba đỉnh của khung tam giác 9 ô (đỉnh lẻ, đáy trái, đáy phải) — ô 0 chứa đỉnh lẻ, ô 4/8 chứa hai đỉnh đáy.
    var triangleOutline: [CGPoint] { [cells[0][0], cells[4][1], cells[8][2]] }

    static func square(_ n: Int) -> ScanCellLayout {
        let s = 1 / CGFloat(n)
        return ScanCellLayout(cells: (0..<(n * n)).map { i in
            let x = CGFloat(i % n) * s, y = CGFloat(i / n) * s
            return [CGPoint(x: x, y: y), CGPoint(x: x + s, y: y), CGPoint(x: x + s, y: y + s), CGPoint(x: x, y: y + s)]
        })
    }

    /// Đa giác các ô trong toạ độ pixel của ảnh cỡ `size`.
    func polygons(in size: CGSize) -> [[CGPoint]] {
        let f = ScanSampler.frameRect(in: size)
        return cells.map { $0.map { CGPoint(x: f.minX + $0.x * f.width, y: f.minY + $0.y * f.height) } }
    }

    static func centroid(_ p: [CGPoint]) -> CGPoint {
        CGPoint(x: p.map(\.x).reduce(0, +) / CGFloat(p.count), y: p.map(\.y).reduce(0, +) / CGFloat(p.count))
    }

    /// Thu/giãn đa giác quanh trọng tâm các đỉnh.
    static func scaled(_ p: [CGPoint], _ k: CGFloat) -> [CGPoint] {
        let c = centroid(p)
        return p.map { CGPoint(x: c.x + ($0.x - c.x) * k, y: c.y + ($0.y - c.y) * k) }
    }

    /// Điểm có nằm trong đa giác lồi (cạnh nào cũng cùng phía).
    static func contains(_ p: [CGPoint], _ q: CGPoint) -> Bool {
        var sign: CGFloat = 0
        for i in p.indices {
            let a = p[i], b = p[(i + 1) % p.count]
            let cross = (b.x - a.x) * (q.y - a.y) - (b.y - a.y) * (q.x - a.x)
            if cross == 0 { continue }
            if sign == 0 { sign = cross } else if (cross > 0) != (sign > 0) { return false }
        }
        return true
    }
}
