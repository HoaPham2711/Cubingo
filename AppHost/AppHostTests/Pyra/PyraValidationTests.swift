@testable import AppHost
import XCTest

final class PyraValidationTests: XCTestCase {
    /// Đổi nhãn màu (bảng màu khác thứ tự chuẩn) — kiểm không được giả định nhãn = chỉ số mặt.
    private func relabeled(_ f: PyraFacelets) -> PyraFacelets {
        let map: [UInt8: UInt8] = [0: 2, 1: 3, 2: 0, 3: 1]
        return PyraFacelets(stickers: f.stickers.map { CubeColor(raw: map[$0.raw]!) })
    }

    /// Không gian Pyraminx bỏ đỉnh nhỏ: cạnh 6!/2 × 2⁵ = 11 520, tâm 3⁴ = 81 (tích 933 120).
    func testKichThuocBang() {
        XCTAssertEqual(PyraTables.shared.edgeIndex.count, 11_520)
        XCTAssertEqual(PyraTables.shared.centerIndex.count, 81)
    }

    func testTrangThaiNgauNhienHopLe() {
        for i in 0..<300 {
            let f = PyraFacelets.scrambled(seed: UInt64(1000 + i))
            XCTAssertNil(PyraValidation.firstIssue(f, confidence: nil), "#\(i)")
            XCTAssertNil(PyraValidation.firstIssue(relabeled(f), confidence: nil), "#\(i) đổi nhãn")
            let n = PyraPieces.normalized(relabeled(f))
            XCTAssertEqual(n, f, "#\(i) chuẩn hoá về nhãn = mặt")
        }
        XCTAssertNil(PyraValidation.firstIssue(.solved, confidence: nil))
    }

    func testDemMau() {
        var f = PyraFacelets.scrambled(seed: 5)
        let i = (0..<36).first { f.stickers[$0] != f.stickers[0] }!
        f.stickers[i] = f.stickers[0]
        var conf = [Double](repeating: 50, count: 36)
        conf[i] = 1
        guard case let .colorCount(over, _, overCount, underCount, suspects)? = PyraValidation.firstIssue(f, confidence: conf)
        else { return XCTFail("phải lỗi đếm màu") }
        XCTAssertEqual(over, f.stickers[0])
        XCTAssertEqual(overCount, 10)
        XCTAssertEqual(underCount, 8)
        XCTAssertEqual(suspects, [i])
    }

    func testMiengKhongThe() {
        // Hai ô của một cạnh cùng màu (đếm màu vẫn đúng nhờ đổi chéo với một ô cạnh khác).
        var f = PyraFacelets.scrambled(seed: 6)
        let e = PyraPieces.edges[0]
        let other = PyraPieces.edges.flatMap { $0 }.first { !e.contains($0) && f.stickers[$0] == f.stickers[e[0]] }!
        f.stickers.swapAt(e[1], other)
        guard case .impossiblePiece(let s)? = PyraValidation.firstIssue(f, confidence: nil) else {
            return XCTFail("phải lỗi miếng không thể")
        }
        XCTAssertFalse(Set(s).isDisjoint(with: Set(e + [other])))
    }

    func testDinhLechBoMau() {
        // Đỉnh nhỏ mang bộ màu của đỉnh khác (hai đỉnh đổi chỗ).
        var f = PyraFacelets.scrambled(seed: 7)
        let a = PyraPieces.tips[.u]!, b = PyraPieces.tips[.b]!
        let ca = a.map { f.stickers[$0] }, cb = b.map { f.stickers[$0] }
        for (i, j) in zip(a, cb) { f.stickers[i] = j }
        for (i, j) in zip(b, ca) { f.stickers[i] = j }
        guard case .impossiblePiece? = PyraValidation.firstIssue(f, confidence: nil) else {
            return XCTFail("phải lỗi miếng không thể")
        }
    }

    func testLatCanh() {
        var f = PyraFacelets.scrambled(seed: 8)
        let e = PyraPieces.edges[2]
        f.stickers.swapAt(e[0], e[1])
        XCTAssertEqual(PyraValidation.firstIssue(f, confidence: nil), .flippedEdge)
    }

    func testDoiHaiCanh() {
        var f = PyraFacelets.scrambled(seed: 9)
        let a = PyraPieces.edges[0], b = PyraPieces.edges[3]
        let ca = a.map { f.stickers[$0] }, cb = b.map { f.stickers[$0] }
        for (i, c) in zip(a, cb) { f.stickers[i] = c }
        for (i, c) in zip(b, ca) { f.stickers[i] = c }
        XCTAssertEqual(PyraValidation.firstIssue(f, confidence: nil), .swappedPieces)
    }

    private func rotatingD(_ f: PyraFacelets, _ k: Int) -> PyraFacelets {
        var g = f
        for _ in 0..<k {
            let rot = PyraGeometry.shared.cellRotation(.d)
            let old = g.stickers
            for c in 0..<9 { g.stickers[27 + rot[c]] = old[27 + c] }
        }
        return g
    }

    func testSuaHuongMatDay() {
        var fixed = 0
        for i in 0..<20 {
            let f = PyraFacelets.scrambled(seed: UInt64(300 + i))
            for k in 1...2 {
                let bad = rotatingD(f, k)
                if PyraValidation.firstIssue(bad, confidence: nil) == nil { continue }
                XCTAssertEqual(PyraValidation.repairScanOrientation(bad), f, "#\(i) k=\(k)")
                fixed += 1
            }
            XCTAssertNil(PyraValidation.repairScanOrientation(f), "đã hợp lệ ⇒ không sửa")
        }
        XCTAssertGreaterThan(fixed, 30)
    }

    func testKhongSuaKhiMoHo() {
        // Đếm màu sai thì không hướng nào hợp lệ ⇒ không sửa.
        var f = PyraFacelets.scrambled(seed: 77)
        f.stickers[27] = f.stickers[0] == f.stickers[27] ? f.stickers[1] : f.stickers[0]
        XCTAssertNil(PyraValidation.repairScanOrientation(rotatingD(f, 1)))
    }
}
