@testable import AppHost
import CoreVideo
import XCTest

/// Màu ô = mode hue của pixel NHỰA trong cả ô (bỏ vân carbon, khe tối): không phụ thuộc vị trí dải viền, không cần đoán
/// kiểu carbon.
final class ScanPlasticTests: XCTestCase {
    private static let expected: [String: Set<CubeColorName>] = [
        "green": [.green], "yellow": [.yellow], "red": [.red, .pink, .orange], "blue": [.blue],
    ]

    func testMauNhuaTuAnhUser() throws {
        for c in ScanCarbonFixtures.all {
            let rgb = try XCTUnwrap(ScanSampler.plasticColor(c.center + c.rim), c.name)
            XCTAssertTrue(Self.expected[c.name]!.contains(CubeColorName.nearest(rgb)), "\(c.name) ra \(CubeColorName.nearest(rgb))")
        }
    }

    /// Khung lệch: ô lẫn 40 % viền màu của miếng bên cạnh ⇒ vẫn ra màu của chính ô.
    func testONhoLanVienBenCanh() throws {
        let all = ScanCarbonFixtures.all
        for (k, c) in all.enumerated() {
            let neighbour = all[(k + 1) % all.count]
            let own = c.center + c.rim
            let mixed = own + Array(neighbour.rim.prefix(own.count * 2 / 5))
            let rgb = try XCTUnwrap(ScanSampler.plasticColor(mixed))
            XCTAssertTrue(Self.expected[c.name]!.contains(CubeColorName.nearest(rgb)), "\(c.name) lẫn \(neighbour.name)")
        }
    }

    /// Khối dán thường: ô = màu dán + khe nhựa đen ⇒ đúng màu dán; ô trắng ⇒ trắng.
    func testDanThuong() throws {
        for name in [CubeColorName.white, .yellow, .red, .blue, .green, .orange] {
            let c = name.standardRGB
            let px = (0..<70).map { _ in (Int(c.r * 230), Int(c.g * 230), Int(c.b * 230)) } + Array(repeating: (15, 15, 15), count: 30)
            let rgb = try XCTUnwrap(ScanSampler.plasticColor(px), "\(name)")
            XCTAssertEqual(CubeColorName.nearest(rgb), name)
        }
    }

    func testKhongCoNhuaTraNil() {
        XCTAssertNil(ScanSampler.plasticColor(ScanCarbonFixtures.green.center.filter { CubeColorMath.chroma(
            CubeRGB(r: Double($0.0) / 255, g: Double($0.1) / 255, b: Double($0.2) / 255)) < 15 }))
    }

    /// Mẫu ô có màu nhựa ⇒ dùng màu đó ở mọi kiểu (kiểu chỉ còn để vẽ khối 3D).
    func testMauONhuaThangKieu() {
        let s = ScanCellSample(center: CubeRGB(r: 0.3, g: 0.3, b: 0.3), rim: CubeRGB(r: 0.1, g: 0.1, b: 0.9),
                               plastic: CubeRGB(r: 0.9, g: 0.8, b: 0.1))
        XCTAssertEqual(ScanStyle.solid.color(s), s.plastic)
        XCTAssertEqual(ScanStyle.carbon.color(s), s.plastic)
    }

    /// Ảnh tổng hợp: Pyraminx carbon (viền màu ≈ 10 % cạnh ô như khối thật, lõi xám vân) trong khung tam giác trên nền gỗ nâu.
    static func carbonImage(colors: [(Int, Int, Int)], layout: ScanCellLayout, size: Int = 360,
                            transform: (CGPoint) -> CGPoint = { $0 }) throws -> CVPixelBuffer {
        var pb: CVPixelBuffer?
        CVPixelBufferCreate(nil, size, size, kCVPixelFormatType_32BGRA, nil, &pb)
        let buffer = try XCTUnwrap(pb)
        let polys = layout.polygons(in: CGSize(width: size, height: size)).map { $0.map(transform) }
        CVPixelBufferLockBaseAddress(buffer, [])
        let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        for y in 0..<size {
            for x in 0..<size {
                let q = CGPoint(x: Double(x) + 0.5, y: Double(y) + 0.5)
                var px = (150, 82, 44)
                if let k = polys.firstIndex(where: { ScanCellLayout.contains($0, q) }) {
                    px = ScanCellLayout.contains(ScanCellLayout.scaled(polys[k], 0.8), q)
                        ? ((x + y) % 7 < 3 ? (95, 96, 104) : (52, 53, 58)) : colors[k]
                }
                let p = base + y * row + x * 4
                p[0] = UInt8(px.2); p[1] = UInt8(px.1); p[2] = UInt8(px.0); p[3] = 255
            }
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        return buffer
    }

    static let pyraColors: [(Int, Int, Int)] = [(48, 200, 100), (230, 210, 60), (210, 70, 90), (40, 140, 220)]

    func testLayMauAnhCarbonTamGiac() throws {
        let colors = (0..<9).map { Self.pyraColors[($0 * 3 + $0 / 3) % 4] }
        let buffer = try Self.carbonImage(colors: colors, layout: .triangle)
        let cells = ScanSampler.sample(buffer, layout: .triangle)
        XCTAssertEqual(cells.count, 9)
        for (k, c) in cells.enumerated() {
            let want = CubeRGB(r: Double(colors[k].0) / 255, g: Double(colors[k].1) / 255, b: Double(colors[k].2) / 255)
            let got = ScanStyle.solid.color(c)
            XCTAssertLessThan(CubeColorMath.deltaE(got, want), 12, "ô \(k)")
        }
    }
}
