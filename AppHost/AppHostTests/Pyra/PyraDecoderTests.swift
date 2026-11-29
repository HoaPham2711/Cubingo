@testable import AppHost
import XCTest

/// Giải ra trạng thái Pyraminx HỢP LỆ khớp mẫu nhất (thay vì gán từng ô rồi mới kiểm).
@MainActor
final class PyraDecoderTests: XCTestCase {
    private let palette = PyraScanTests.standard

    private func centroids(_ p: CubePalette) -> [CubeRGB] { (0..<4).map { p.rgb(CubeColor(raw: UInt8($0))) } }

    /// Hai trạng thái hợp lệ có thể chỉ khác 3 ô (vặn một đỉnh nhỏ, hay ba cạnh trùng màu) ⇒ bảo đảm sửa được 1 ô đọc
    /// nhầm; 2 ô nhầm trên hai miếng khác nhau sửa được phần lớn (≥ 80 %).
    func testSuaOiDocNham() {
        var rng = CubeRandom(seed: 91)
        let pieceOf: [Int: Int] = {
            var d: [Int: Int] = [:]
            let all = PyraVertex.allCases.map { PyraPieces.tips[$0]! } + PyraVertex.allCases.map { PyraPieces.centers[$0]! }
                + PyraPieces.edges
            for (k, cells) in all.enumerated() { for c in cells { d[c] = k } }
            return d
        }()
        var twoOK = 0, twoAll = 0
        for i in 0..<60 {
            let f = PyraFacelets.scrambled(seed: UInt64(1200 + i))
            var s = PyraScanTests.samples(f, palette: palette, seed: UInt64(i))
            var wrong: [Int] = []
            while wrong.count < (i % 2 == 0 ? 1 : 2) {
                let w = Int.random(in: 0..<36, using: &rng)
                if !wrong.contains(where: { pieceOf[$0] == pieceOf[w] }) { wrong.append(w) }
            }
            for w in wrong {
                let other = CubeColor(raw: (f.stickers[w].raw + 1 + UInt8.random(in: 0..<3, using: &rng)) % 4)
                s[w] = palette.rgb(other)
            }
            let d = PyraDecoder.decode(s, centroids: centroids(palette))
            XCTAssertNil(PyraValidation.firstIssue(d.facelets, confidence: nil))
            if wrong.count == 1 {
                XCTAssertEqual(d.facelets, f, "#\(i) sai \(wrong)")
                XCTAssertEqual(d.corrected, Set(wrong), "#\(i)")
            } else {
                twoAll += 1
                if d.facelets == f { twoOK += 1 }
            }
        }
        XCTAssertGreaterThanOrEqual(Double(twoOK) / Double(twoAll), 0.8, "\(twoOK)/\(twoAll)")
    }

    func testKhoiDungKhongSuaGi() {
        let f = PyraFacelets.scrambled(seed: 5)
        let d = PyraDecoder.decode(PyraScanTests.samples(f, palette: palette, seed: 1), centroids: centroids(palette))
        XCTAssertEqual(d.facelets, f)
        XCTAssertTrue(d.corrected.isEmpty)
    }

    /// Quét thật trên BonGao: luôn ra khối hợp lệ; lần 13:39 (đã hợp lệ) không sửa ô nào.
    func testQuetThatLuonHopLe() {
        for (k, s) in PyraDeviceScans.colored.enumerated() {
            let r = PyraClusterer.cluster(s)
            let f = r.facelets.pyra!
            XCTAssertNil(PyraValidation.firstIssue(f, confidence: nil), "lần \(k)")
        }
        XCTAssertTrue(PyraClusterer.cluster(PyraDeviceScans.scan1339).corrected.isEmpty)
    }

    /// Đủ nhanh để chạy lúc bấm ✓ (Debug -O0: < 1 s).
    func testNhanh() {
        let s = PyraScanTests.samples(PyraFacelets.scrambled(seed: 8), palette: palette, seed: 2)
        let t = Date()
        _ = PyraDecoder.decode(s, centroids: centroids(palette))
        XCTAssertLessThan(Date().timeIntervalSince(t), 1.0)
    }

    /// App đã tự sửa ô ⇒ không đi thẳng sang màn giải: màn kiểm tra hiện, tô cam các ô đã sửa, vẫn Continue được.
    func testTuSuaThiChoXemLai() {
        var r = PyraClusterer.cluster(PyraDeviceScans.scan1400)
        if r.corrected.isEmpty { r.corrected = [3] }
        let flow = FlowModel()
        flow.choose(.pyramid)
        flow.didScan(r)
        XCTAssertEqual(flow.path, [.scan, .review(manual: false)])
        let m = ScanReviewModel(scan: r)
        XCTAssertEqual(m.validate(), .ok(r.facelets))
        XCTAssertEqual(m.suspects, r.corrected)
        XCTAssertTrue(ScanReviewText.message(.ok(r.facelets), palette: r.palette, kind: .pyraminx,
                                             fixed: r.corrected.count).contains("\(r.corrected.count)"))
    }
}
