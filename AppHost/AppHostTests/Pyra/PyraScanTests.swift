@testable import AppHost
import XCTest

@MainActor
final class PyraScanTests: XCTestCase {
    private let steps = ScanProtocol.steps(for: .pyraminx)

    static let standard = CubePalette(colors: [
        CubeColor(raw: 0): CubeColorName.green.standardRGB, CubeColor(raw: 1): CubeColorName.yellow.standardRGB,
        CubeColor(raw: 2): CubeColorName.red.standardRGB, CubeColor(raw: 3): CubeColorName.blue.standardRGB,
    ])
    static let unusual = CubePalette(colors: [
        CubeColor(raw: 0): CubeColorName.purple.standardRGB, CubeColor(raw: 1): CubeColorName.orange.standardRGB,
        CubeColor(raw: 2): CubeColorName.white.standardRGB, CubeColor(raw: 3): CubeColorName.pink.standardRGB,
    ])

    /// 36 mẫu: RGB bảng màu × phơi sáng 0,88 × (1 + nhiễu Gauss tương đối).
    static func samples(_ f: PyraFacelets, palette: CubePalette, noise: Double = 0.04, seed: UInt64) -> [CubeRGB] {
        var rng = CubeRandom(seed: seed)
        func gauss() -> Double {
            let u1 = max(Double.random(in: 0..<1, using: &rng), 1e-12), u2 = Double.random(in: 0..<1, using: &rng)
            return (-2 * log(u1)).squareRoot() * cos(2 * .pi * u2)
        }
        func ch(_ v: Double) -> Double { min(max(v * 0.88 * (1 + noise * gauss()), 0), 1) }
        return f.stickers.map { c in
            let x = palette.rgb(c)
            return CubeRGB(r: ch(x.r), g: ch(x.g), b: ch(x.b))
        }
    }

    func testAnhXaOAnh() {
        XCTAssertEqual(steps.map(\.face), [.pyra(.f), .pyra(.r), .pyra(.l), .pyra(.d)])
        XCTAssertEqual(steps.map(\.turn), [.none, .leftThird, .leftThird, .tiltAwayFromYou])
        let all = steps.flatMap(\.image)
        XCTAssertEqual(all.sorted(), Array(0..<36))
        for st in steps {
            XCTAssertEqual(Set(st.image.map { $0 / 9 }), [st.face.index], "mỗi ảnh là đúng một mặt")
        }
        // Mặt trước: ảnh đọc đúng thứ tự ô (apex U ở trên).
        XCTAssertEqual(steps[0].image, Array(0..<9))
        XCTAssertEqual(ScanCellLayout.of(.pyraminx).cells.count, 9)
    }

    /// Ô ảnh k (theo khung của bước) nằm đúng chỗ của facelet `image[k]` khi chiếu khối lên camera — cả khi mặt hiện
    /// tam giác đỉnh chĩa xuống (mặt đáy lật về phía mình; lỗi thử máy 2026-11-29).
    func testAnhKhopKhungTrenCamera() {
        let g = PyraGeometry.shared
        func norm(_ pts: [CGPoint]) -> (CGPoint) -> CGPoint {
            let xs = pts.map(\.x), ys = pts.map(\.y)
            return { CGPoint(x: ($0.x - xs.min()!) / (xs.max()! - xs.min()!), y: ($0.y - ys.min()!) / (ys.max()! - ys.min()!)) }
        }
        for st in steps {
            let q = st.orientation
            func proj(_ p: SIMD3<Float>) -> CGPoint {
                let r = q.act(p)
                return CGPoint(x: CGFloat(r.x), y: CGFloat(-r.y))
            }
            let c = g.corners[st.face.pyra!]!
            let faceN = norm([c.apex, c.left, c.right].map { proj(g.vertices[$0]!) })
            let cells = st.layout.cells
            let layoutN = norm(cells.flatMap { $0 })
            for (k, idx) in st.image.enumerated() {
                let a = faceN(proj(g.centroids[idx]))
                let b = layoutN(ScanCellLayout.centroid(cells[k]))
                XCTAssertLessThan(hypot(a.x - b.x, a.y - b.y), 0.08, "\(st.face) ô \(k)")
            }
        }
        XCTAssertEqual(steps[0].layout, ScanCellLayout.triangle)
        XCTAssertEqual(steps[3].layout, ScanCellLayout.triangleDown, "mặt đáy hiện đỉnh chĩa xuống")
        let up = ScanCellLayout.triangle.triangleOutline, down = ScanCellLayout.triangleDown.triangleOutline
        XCTAssertLessThan(up[0].y, up[1].y, "khung đỉnh lên: đỉnh ở trên")
        XCTAssertGreaterThan(down[0].y, down[1].y, "khung đỉnh xuống: đỉnh ở dưới")
    }

    /// Màn kiểm màu vẽ 4 mặt riêng, mỗi mặt đúng hướng và thứ tự như lúc quét (người dùng sửa đúng cái mình đã thấy).
    func testManKiemMauVeTungMatNhuLucQuet() {
        let faces = PyraNetView.faces
        XCTAssertEqual(faces.count, 4)
        XCTAssertEqual(faces.flatMap { f in f.cells.map { $0.facelet } }.sorted(), Array(0..<36))
        for (f, st) in zip(faces, steps) {
            XCTAssertEqual(f.cells.map { $0.facelet }, st.image)
            XCTAssertEqual(f.cells.map { $0.polygon }, st.layout.cells)
        }
        XCTAssertEqual(faces[3].cells.map { $0.polygon }, ScanCellLayout.triangleDown.cells, "mặt đáy đỉnh xuống như lúc quét")
    }

    /// Ghép lại từ 4 ảnh = đúng 36 mẫu.
    func testGhepAnh() {
        let f = PyraFacelets.scrambled(seed: 4)
        let s = Self.samples(f, palette: Self.standard, noise: 0, seed: 1)
        let images = steps.map { st in st.image.map { s[$0] } }
        XCTAssertEqual(ScanProtocol.assemble(images, kind: .pyraminx), s)
    }

    private func sameUpToLabels(_ a: [CubeColor], _ b: [CubeColor]) -> Double {
        var map: [CubeColor: [CubeColor: Int]] = [:]
        for (x, y) in zip(a, b) { map[x, default: [:]][y, default: 0] += 1 }
        let good = map.values.map { $0.values.max()! }.reduce(0, +)
        return Double(good) / Double(a.count)
    }

    func testGomMauBaoMau() {
        for palette in [Self.standard, Self.unusual] {
            var ok = 0.0
            for i in 0..<40 {
                let f = PyraFacelets.scrambled(seed: UInt64(700 + i))
                let r = ScanClusterer.cluster(Self.samples(f, palette: palette, seed: UInt64(i)), kind: .pyraminx)
                XCTAssertEqual(r.facelets.kind, .pyraminx)
                XCTAssertEqual(r.confidence.count, 36)
                ok += sameUpToLabels(f.stickers, r.facelets.stickers)
            }
            XCTAssertGreaterThanOrEqual(ok / 40, 0.99)
        }
    }

    func testQuetDuBonMat() {
        let f = PyraFacelets.scrambled(seed: 9)
        let s = Self.samples(f, palette: Self.standard, seed: 2)
        let m = ScanCaptureModel(kind: .pyraminx)
        for st in steps { ScanFixtures.press(m, st.image.map { s[$0] }) }
        let r = m.result!
        XCTAssertEqual(sameUpToLabels(f.stickers, r.facelets.stickers), 1)
        XCTAssertEqual(ScanReviewModel(scan: r).validate(), .ok(r.facelets))
    }

    func testMatTrungBiTuChoi() {
        let f = PyraFacelets.scrambled(seed: 10)
        let s = Self.samples(f, palette: Self.standard, seed: 3)
        let m = ScanCaptureModel(kind: .pyraminx)
        let first = steps[0].image.map { s[$0] }
        XCTAssertEqual(ScanFixtures.press(m, first), .accepted)
        // Người dùng chưa xoay sang mặt khác mà chỉ nghiêng (lưới xoay 120°).
        let rot = PyraGeometry.shared.cellRotation(.f)
        var turned = first
        for c in 0..<9 { turned[rot[c]] = first[c] }
        for _ in 0..<30 { m.observe(turned) }
        XCTAssertTrue(m.awaitingTurn, "chưa sang mặt mới")
        XCTAssertEqual(m.capture(), .duplicate(.pyra(.f)))
    }

    func testSuaHuongMatDay() {
        let f = PyraFacelets.scrambled(seed: 12)
        var bad = PyraValidation.rotatingGrid(f, .d)
        if PyraValidation.firstIssue(bad, confidence: nil) == nil { bad = PyraValidation.rotatingGrid(bad, .d) }
        let r = ScanResult(facelets: .pyra(bad), palette: Self.standard, confidence: Array(repeating: 30, count: 36),
                           ambiguousCenters: nil)
        XCTAssertEqual(ScanReviewModel(scan: r).validate(), .autoFixed(.pyra(f)))
    }

    func testNhapTayPyra() {
        let m = ScanReviewModel(manual: .pyraminx)
        XCTAssertEqual(m.kind, .pyraminx)
        XCTAssertEqual(m.facelets.count, 36)
        XCTAssertTrue(m.facelets.allSatisfy { $0 == nil })
        XCTAssertEqual(m.palette.colors.count, 4)
        let f = PyraFacelets.scrambled(seed: 13)
        for i in 0..<36 { m.set(i, to: f.stickers[i]) }
        XCTAssertEqual(m.validate(), .ok(.pyra(f)))
    }

    func testCarbonPyraTuAnhUser() {
        let f = PyraFacelets.scrambled(seed: 14)
        let rims = Self.samples(f, palette: Self.standard, seed: 4)
        let grey = CubeRGB(r: 0.33, g: 0.33, b: 0.36)
        let m = ScanCaptureModel(kind: .pyraminx)
        for st in steps {
            let cells = st.image.map { ScanCellSample(center: grey, rim: rims[$0]) }
            for _ in 0..<30 { m.observe(cells: cells) }
            m.capture()
        }
        XCTAssertEqual(m.result?.style, .carbon)
        XCTAssertEqual(sameUpToLabels(f.stickers, m.result!.facelets.stickers), 1)
    }
}
