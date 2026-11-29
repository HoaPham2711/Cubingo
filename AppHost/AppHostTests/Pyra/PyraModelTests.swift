@testable import AppHost
import simd
import XCTest

final class PyraModelTests: XCTestCase {
    private let all = PyraMove.bigMoves + PyraMove.tipMoves + PyraMove.rotations
    private let g = PyraGeometry.shared

    func testBaLanVeChoCu() {
        let s = PyraFacelets.scrambled(seed: 1)
        for m in all { XCTAssertEqual(s.applying([m, m, m]), s, m.notation) }
    }

    func testNghichDao() {
        let s = PyraFacelets.scrambled(seed: 2)
        for m in all {
            XCTAssertEqual(s.applying(m).applying(m.inverse), s, m.notation)
            XCTAssertEqual(m.inverse.inverse, m)
            XCTAssertNotEqual(s.applying(m), s, m.notation)
        }
    }

    private func moved(_ m: PyraMove) -> Set<Int> {
        Set(g.permutation(m).enumerated().filter { $0.offset != $0.element }.map(\.offset))
    }

    func testDinhNhoChiDoi3O() {
        // u: ô 0 (apex U) của f, r, l.
        XCTAssertEqual(moved(PyraMove(.tip(.u))), [0, 9, 18])
        for v in PyraVertex.allCases { XCTAssertEqual(moved(PyraMove(.tip(v))).count, 3, "\(v)") }
    }

    func testBuocToDoi12O() {
        for v in PyraVertex.allCases { XCTAssertEqual(moved(PyraMove(.big(v))).count, 12, "\(v)") }
        XCTAssertEqual(moved(PyraMove(.rotation(.u))).count, 36, "xoay cả khối: không ô nào nằm trên trục")
    }

    func testThuTuO() {
        // Mặt f: ô 0 gần U, ô 4 gần L (đáy trái), ô 8 gần R (đáy phải); ô 2/5/7 là tâm trục kề đỉnh.
        func near(_ i: Int, _ v: PyraVertex) -> Bool {
            let d = simd_distance(g.centroids[i], g.vertices[v]!)
            return PyraVertex.allCases.allSatisfy { simd_distance(g.centroids[i], g.vertices[$0]!) >= d }
        }
        XCTAssertTrue(near(0, .u))
        XCTAssertTrue(near(4, .l))
        XCTAssertTrue(near(8, .r))
        XCTAssertTrue(near(2, .u))
        XCTAssertTrue(near(5, .l))
        XCTAssertTrue(near(7, .r))
        // Mặt d: apex B.
        XCTAssertTrue(near(27 + 0, .b))
        // Mọi trọng tâm nằm trên mặt của nó, khác nhau.
        for f in PyraFace.allCases {
            let n = g.normals[f]!
            for c in 0..<9 { XCTAssertEqual(simd_dot(g.centroids[f.rawValue * 9 + c], n), 1, accuracy: 1e-4) }
        }
        XCTAssertEqual(Set(g.centroids.map { SIMD3<Int>(Int(($0.x * 1000).rounded()), Int(($0.y * 1000).rounded()),
                                                         Int(($0.z * 1000).rounded())) }).count, 36)
    }

    func testParse() {
        XCTAssertEqual(PyraMove.parse("U l' [B] R'"),
                       [PyraMove(.big(.u)), PyraMove(.tip(.l), 2), PyraMove(.rotation(.b)), PyraMove(.big(.r), 2)])
        XCTAssertEqual(PyraMove.parse("U l' [B] R'")!.map(\.notation).joined(separator: " "), "U l' [B] R'")
        XCTAssertNil(PyraMove.parse("U2"))
        XCTAssertEqual(PyraMove.parse(""), [])
    }

    func testXoayCaKhoiGiuDaGiai() {
        for m in PyraMove.rotations { XCTAssertTrue(PyraFacelets.solved.applying(m).isSolved, m.notation) }
        for m in PyraMove.bigMoves + PyraMove.tipMoves { XCTAssertFalse(PyraFacelets.solved.applying(m).isSolved) }
    }

    func testXoayLuoiMat() {
        for f in PyraFace.allCases {
            let r = g.cellRotation(f)
            XCTAssertEqual(Set(r), Set(0..<9))
            XCTAssertEqual(r.map { r[r[$0]] }, Array(0..<9), "ba lần xoay về chỗ cũ")
            XCTAssertEqual(Set([0, 4, 8].map { r[$0] }), [0, 4, 8], "đỉnh nhỏ sang đỉnh nhỏ")
        }
    }

    func testBocVaoPuzzleState() {
        let s = PyraFacelets.scrambled(seed: 3)
        let m = PyraMove(.big(.r))
        XCTAssertEqual(PuzzleState.pyra(s).applying(.pyra(m)), .pyra(s.applying(m)))
        XCTAssertEqual(PuzzleState.pyra(s).kind, .pyraminx)
        XCTAssertEqual(PuzzleMove.pyra(m).inverse, .pyra(m.inverse))
        XCTAssertEqual(PuzzleKind.pyraminx.faceletCount, 36)
    }
}

extension PyraFacelets {
    /// Trạng thái xáo bằng 30 bước to/đỉnh ngẫu nhiên (seed cố định).
    static func scrambled(seed: UInt64, length: Int = 30) -> PyraFacelets {
        var rng = CubeRandom(seed: seed)
        let ms = PyraMove.bigMoves + PyraMove.tipMoves
        return solved.applying((0..<length).map { _ in ms[Int.random(in: 0..<ms.count, using: &rng)] })
    }
}
