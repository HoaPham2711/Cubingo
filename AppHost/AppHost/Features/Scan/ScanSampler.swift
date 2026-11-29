import CoreGraphics
import CoreVideo

/// Lấy màu 9 ô từ khung hình: khung = hình vuông giữa ảnh, cạnh 60 % cạnh ngắn; mỗi ô lấy vùng giữa 40 % rồi
/// `robustColor` (bỏ viền tối và vệt chói).
/// Ảnh đã xoay đứng (camera đặt `videoRotationAngle = 90`), BGRA 8 bit.
enum ScanSampler {
    static let frameFraction: CGFloat = 0.6
    static let sampleFraction: CGFloat = 0.4

    static func frameRect(in size: CGSize) -> CGRect {
        let side = min(size.width, size.height) * frameFraction
        return CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
    }

    /// Ô theo hàng (trên → dưới), trong hàng theo cột (trái → phải).
    static func cellRects(n: Int, in size: CGSize) -> [CGRect] {
        let f = frameRect(in: size)
        let cell = f.width / CGFloat(n)
        return (0..<(n * n)).map { i in
            CGRect(x: f.minX + CGFloat(i % n) * cell, y: f.minY + CGFloat(i / n) * cell, width: cell, height: cell)
        }
    }

    static func sampleRect(of cell: CGRect) -> CGRect {
        let inset = cell.width * (1 - sampleFraction) / 2
        return cell.insetBy(dx: inset, dy: inset)
    }

    /// Dải độ sáng giữ lại khi lấy màu một ô: bỏ 45 % tối nhất (viền đen, khe, bóng — camera để xa thì ô lẫn nhiều
    /// viền) và 8 % sáng nhất (vệt chói), lấy trung bình phần còn lại.
    static let keepLumaBand: ClosedRange<Double> = 0.45...0.92

    /// Màu một ô từ các pixel (RGB 0…255), bền với viền đen và vệt chói.
    static func robustColor(_ px: [(Int, Int, Int)]) -> CubeRGB {
        guard !px.isEmpty else { return CubeRGB(r: 0, g: 0, b: 0) }
        let sorted = px.sorted { ($0.0 * 299 + $0.1 * 587 + $0.2 * 114) < ($1.0 * 299 + $1.1 * 587 + $1.2 * 114) }
        let lo = min(Int(Double(sorted.count) * keepLumaBand.lowerBound), sorted.count - 1)
        let hi = max(Int(Double(sorted.count) * keepLumaBand.upperBound), lo + 1)
        var sr = 0, sg = 0, sb = 0
        for p in sorted[lo..<min(hi, sorted.count)] { sr += p.0; sg += p.1; sb += p.2 }
        let d = Double(min(hi, sorted.count) - lo) * 255
        return CubeRGB(r: Double(sr) / d, g: Double(sg) / d, b: Double(sb) / d)
    }

    /// Dải "điểm nhựa" của dải viền ở kiểu carbon: lấy 25 % điểm cao nhất, bỏ 3 % cao nhất (vệt chói).
    static let rimScoreBand: ClosedRange<Double> = 0.72...0.97

    /// Điểm nhựa của một pixel = C* + ½·L*: nhựa màu (nhiều sắc) và nhựa trắng (rất sáng) vượt vân carbon (xám vừa) và
    /// khe tối. Chọn theo độ sáng thôi thì vân carbon (sáng hơn nhựa xanh/đỏ) lẫn vào khi chụp xa/nghiêng (review cuối).
    static func plasticScore(_ p: (Int, Int, Int)) -> Double {
        let c = CubeRGB(r: Double(p.0) / 255, g: Double(p.1) / 255, b: Double(p.2) / 255)
        return CubeColorMath.chroma(c) + CubeColorMath.lab(c).x / 2
    }

    /// Màu viền: trung bình dải điểm nhựa cao của dải viền (bỏ vân carbon, khe tối, vệt chói).
    static func rimColor(_ px: [(Int, Int, Int)]) -> CubeRGB {
        guard !px.isEmpty else { return CubeRGB(r: 0, g: 0, b: 0) }
        let sorted = px.map { ($0, plasticScore($0)) }.sorted { $0.1 < $1.1 }.map(\.0)
        let lo = min(Int(Double(sorted.count) * rimScoreBand.lowerBound), sorted.count - 1)
        let hi = max(Int(Double(sorted.count) * rimScoreBand.upperBound), lo + 1)
        var sr = 0, sg = 0, sb = 0
        for p in sorted[lo..<min(hi, sorted.count)] { sr += p.0; sg += p.1; sb += p.2 }
        let d = Double(min(hi, sorted.count) - lo) * 255
        return CubeRGB(r: Double(sr) / d, g: Double(sg) / d, b: Double(sb) / d)
    }

    static func cellSample(center: [(Int, Int, Int)], rim: [(Int, Int, Int)]) -> ScanCellSample {
        ScanCellSample(center: robustColor(center), rim: rimColor(rim))
    }

    /// Vùng giữa = ô thu 0,4 (đúng `sampleRect` với ô vuông); dải viền = giữa ô thu 0,70 và 0,95.
    static let rimOuter: CGFloat = 0.95
    static let rimInner: CGFloat = 0.70

    /// Hai mẫu (giữa + viền) mỗi ô của `layout`.
    static func sample(_ buffer: CVPixelBuffer, layout: ScanCellLayout) -> [ScanCellSample] {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        guard let raw = CVPixelBufferGetBaseAddress(buffer) else { return [] }
        let base = raw.assumingMemoryBound(to: UInt8.self)
        return layout.polygons(in: CGSize(width: w, height: h)).map { poly in
            let inner = ScanCellLayout.scaled(poly, sampleFraction)
            let outer = ScanCellLayout.scaled(poly, rimOuter), hole = ScanCellLayout.scaled(poly, rimInner)
            let xs = outer.map(\.x), ys = outer.map(\.y)
            let x0 = max(Int(xs.min()!.rounded(.up)), 0), x1 = min(Int(xs.max()!.rounded(.down)), w)
            let y0 = max(Int(ys.min()!.rounded(.up)), 0), y1 = min(Int(ys.max()!.rounded(.down)), h)
            var center: [(Int, Int, Int)] = [], rim: [(Int, Int, Int)] = []
            // Bước 2 px: đủ chính xác, nhanh gấp 4 lần.
            for y in stride(from: y0, to: y1, by: 2) {
                let line = base + y * row
                for x in stride(from: x0, to: x1, by: 2) {
                    let q = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
                    let p = line + x * 4
                    let px = (Int(p[2]), Int(p[1]), Int(p[0]))
                    if ScanCellLayout.contains(inner, q) {
                        center.append(px)
                    } else if ScanCellLayout.contains(outer, q), !ScanCellLayout.contains(hole, q) {
                        rim.append(px)
                    }
                }
            }
            return cellSample(center: center, rim: rim)
        }
    }

    static func sample(_ buffer: CVPixelBuffer, n: Int) -> [CubeRGB] {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        guard let raw = CVPixelBufferGetBaseAddress(buffer) else { return [] }
        let base = raw.assumingMemoryBound(to: UInt8.self)
        return cellRects(n: n, in: CGSize(width: w, height: h)).map { cell in
            let r = sampleRect(of: cell)
            let x0 = max(Int(r.minX.rounded(.up)), 0), x1 = min(Int(r.maxX.rounded(.down)), w)
            let y0 = max(Int(r.minY.rounded(.up)), 0), y1 = min(Int(r.maxY.rounded(.down)), h)
            // Bước 2 px: đủ chính xác, nhanh gấp 4 lần.
            var px: [(Int, Int, Int)] = []
            px.reserveCapacity(((x1 - x0) / 2 + 1) * ((y1 - y0) / 2 + 1))
            for y in stride(from: y0, to: y1, by: 2) {
                let line = base + y * row
                for x in stride(from: x0, to: x1, by: 2) {
                    let p = line + x * 4
                    px.append((Int(p[2]), Int(p[1]), Int(p[0])))
                }
            }
            return robustColor(px)
        }
    }
}
