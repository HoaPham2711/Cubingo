@testable import AppHost
import XCTest

final class ScanStyleTests: XCTestCase {
    private func cell(_ c: ScanCarbonFixtures.Cell) -> ScanCellSample {
        ScanSampler.cellSample(center: c.center, rim: c.rim)
    }

    private static let expected: [String: Set<CubeColorName>] = [
        "green": [.green], "yellow": [.yellow], "red": [.red, .pink], "blue": [.blue],
    ]

    /// Ô carbon chụp thật (ảnh user) ⇒ kiểu carbon, màu lấy ở viền đúng tên màu nhựa.
    func testNhanCarbonTuAnhUser() {
        let cells = ScanCarbonFixtures.all.map(cell)
        XCTAssertEqual(ScanStyle.detect(cells), .carbon)
        for (c, s) in zip(ScanCarbonFixtures.all, cells) {
            XCTAssertTrue(ScanStyle.looksCarbon(s), c.name)
            let name = CubeColorName.nearest(ScanStyle.carbon.color(s))
            XCTAssertTrue(Self.expected[c.name]!.contains(name), "\(c.name) ra \(name)")
            // Vùng giữa (cách cũ) KHÔNG ra màu nhựa.
            XCTAssertFalse(Self.expected[c.name]!.contains(CubeColorName.nearest(ScanStyle.solid.color(s))), c.name)
        }
    }

    /// Pixel của một ô khối thường: vùng giữa = màu dán (nhiễu nhỏ), viền = 70 % màu dán + 30 % nhựa đen.
    private func solidCell(_ rgb: CubeRGB, scale: Double, seed: UInt64) -> ScanCellSample {
        var rng = CubeRandom(seed: seed)
        func px(_ c: CubeRGB) -> (Int, Int, Int) {
            func ch(_ v: Double) -> Int { min(max(Int(v * scale * 255 * Double.random(in: 0.95...1.05, using: &rng)), 0), 255) }
            return (ch(c.r), ch(c.g), ch(c.b))
        }
        let center = (0..<40).map { _ in px(rgb) }
        let rim = (0..<80).map { i in i % 10 < 7 ? px(rgb) : (18, 18, 18) }
        return ScanSampler.cellSample(center: center, rim: rim)
    }

    private func solidFaces(scale: Double) -> [[ScanCellSample]] {
        var rng = CubeRandom(seed: 9)
        let centers = Dictionary(uniqueKeysWithValues: CubeFace.allCases.map { ($0, CubeColor($0)) })
        let f = CubeRandom.state(using: &rng).facelets(centers: centers)
        return (0..<6).map { face in
            (0..<9).map { i in
                solidCell(CubePalette.manualDefault.rgb(f.stickers[face * 9 + i]), scale: scale,
                          seed: UInt64(face * 9 + i))
            }
        }
    }

    /// Khối dán thường (có ô trắng) ⇒ solid; màu = vùng giữa như trước.
    func testKhoiThuongKhongDoi() {
        for face in solidFaces(scale: 0.88) {
            XCTAssertEqual(ScanStyle.detect(face), .solid)
            for s in face { XCTAssertEqual(ScanStyle.solid.color(s), s.center) }
        }
        XCTAssertEqual(ScanStyle.detect(solidFaces(scale: 0.88).flatMap { $0 }), .solid)
    }

    func testKhoiThuongToiKhongPhaiCarbon() {
        for face in solidFaces(scale: 0.88 * 0.35 * 0.6) { XCTAssertEqual(ScanStyle.detect(face), .solid) }
    }

    /// Camera xa / nghiêng: dải viền lẫn 40 % pixel khe tối ⇒ vẫn carbon, vẫn đúng màu.
    func testVienCarbonLanKheToi() {
        let cells = ScanCarbonFixtures.all.map { c -> ScanCellSample in
            let dark = Array(repeating: (6, 6, 8), count: c.rim.count * 2 / 3)
            return ScanSampler.cellSample(center: c.center, rim: c.rim + dark)
        }
        XCTAssertEqual(ScanStyle.detect(cells), .carbon)
        for (c, s) in zip(ScanCarbonFixtures.all, cells) {
            XCTAssertTrue(Self.expected[c.name]!.contains(CubeColorName.nearest(ScanStyle.carbon.color(s))), c.name)
        }
    }

    /// 3×3 carbon viền trắng: lõi carbon thật + viền nhựa trắng ⇒ carbon, màu trắng.
    func testCarbon3x3VienTrang() {
        let core = ScanCarbonFixtures.yellow
        let carbonRim = core.rim.filter { ($0.0 + $0.1 + $0.2) < 300 }
        let white = ScanSampler.cellSample(center: core.center,
                                           rim: carbonRim + Array(repeating: (236, 236, 230), count: 40))
        XCTAssertTrue(ScanStyle.looksCarbon(white))
        XCTAssertEqual(CubeColorName.nearest(ScanStyle.carbon.color(white)), .white)
        let face = [white] + ScanCarbonFixtures.all.map(cell) + ScanCarbonFixtures.all.map(cell)
        XCTAssertEqual(ScanStyle.detect(face), .carbon)
    }

    /// Lưới vuông của 3×3 trùng ô cũ (`cellRects`), vùng giữa trùng `sampleRect`.
    func testLayoutVuongTrungCellRectsCu() {
        let size = CGSize(width: 1080, height: 1920)
        let cells = ScanCellLayout.of(.cube3).polygons(in: size)
        let old = ScanSampler.cellRects(n: 3, in: size)
        XCTAssertEqual(cells.count, 9)
        for (p, r) in zip(cells, old) {
            let xs = p.map(\.x), ys = p.map(\.y)
            XCTAssertEqual(xs.min()!, r.minX, accuracy: 1e-6)
            XCTAssertEqual(xs.max()!, r.maxX, accuracy: 1e-6)
            XCTAssertEqual(ys.min()!, r.minY, accuracy: 1e-6)
            XCTAssertEqual(ys.max()!, r.maxY, accuracy: 1e-6)
            let c = ScanCellLayout.scaled(p, 0.4)
            XCTAssertEqual(c.map(\.x).min()!, ScanSampler.sampleRect(of: r).minX, accuracy: 1e-6)
        }
    }

    /// Cả lần quét 3×3 kiểu carbon (lõi xám carbon, màu ở viền) ⇒ kết quả mang kiểu carbon và đúng khối.
    @MainActor
    func testQuetCaKhoiCarbon() {
        var rng = CubeRandom(seed: 12)
        let centers = Dictionary(uniqueKeysWithValues: CubeFace.allCases.map { ($0, CubeColor($0)) })
        let f = CubeRandom.state(using: &rng).facelets(centers: centers)
        let rims = ScanFixtures.samples(for: f, palette: .manualDefault, .daylight, seed: 3)
        let grey = CubeRGB(r: 0.33, g: 0.33, b: 0.36)
        let m = ScanCaptureModel()
        for st in ScanProtocol.cube3 {
            let cells = st.image.map { ScanCellSample(center: grey, rim: rims[$0]) }
            for _ in 0..<30 { m.observe(cells: cells) }
            m.capture()
        }
        XCTAssertEqual(m.result?.style, .carbon)
        XCTAssertEqual(m.result?.facelets, .cube(f))
    }

    /// Review cuối: chụp xa/nghiêng ⇒ dải viền lẫn VÂN CARBON (xám, sáng hơn nhựa xanh/đỏ) gấp 1–2 lần ⇒ vẫn carbon, đúng màu.
    func testVienCarbonLanVanCarbon() {
        for k in [1, 2] {
            let cells = ScanCarbonFixtures.all.map { c -> ScanCellSample in
                let extra = Array((0..<k).flatMap { _ in c.center + c.center })
                return ScanSampler.cellSample(center: c.center, rim: c.rim + extra)
            }
            XCTAssertEqual(ScanStyle.detect(cells), .carbon, "×\(k)")
            for (c, s) in zip(ScanCarbonFixtures.all, cells) {
                let name = CubeColorName.nearest(ScanStyle.carbon.color(s))
                XCTAssertTrue(Self.expected[c.name]!.contains(name), "\(c.name) ×\(k) ra \(name)")
            }
        }
    }

    /// Review cuối: một khung lẻ dưới ngưỡng 2/3 ô carbon không đổi màu sống khi cả lần quét đã là carbon.
    @MainActor
    func testMauSongTheoKieuCaLanQuet() {
        var rng = CubeRandom(seed: 21)
        let centers = Dictionary(uniqueKeysWithValues: CubeFace.allCases.map { ($0, CubeColor($0)) })
        let f = CubeRandom.state(using: &rng).facelets(centers: centers)
        let rims = ScanFixtures.samples(for: f, palette: .manualDefault, .daylight, seed: 5)
        let grey = CubeRGB(r: 0.33, g: 0.33, b: 0.36)
        let m = ScanCaptureModel()
        let st = ScanProtocol.cube3
        for _ in 0..<30 { m.observe(cells: st[0].image.map { ScanCellSample(center: grey, rim: rims[$0]) }) }
        m.capture()
        // Khung kế: chỉ 5/9 ô đọc ra lõi xám (4 ô lõi lẫn màu) ⇒ riêng khung này dưới ngưỡng carbon.
        let next = st[1].image.enumerated().map { k, i in
            ScanCellSample(center: k < 5 ? grey : rims[i], rim: rims[i])
        }
        m.observe(cells: next)
        XCTAssertEqual(m.live, st[1].image.map { rims[$0] })
    }
}
