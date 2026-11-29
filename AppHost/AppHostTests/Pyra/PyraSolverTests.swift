@testable import AppHost
import XCTest

final class PyraSolverTests: XCTestCase {
    func testLuonGiaiDuoc() throws {
        for i in 0..<1000 {
            let f = PyraFacelets.scrambled(seed: UInt64(5000 + i))
            let moves = try XCTUnwrap(PyraSolver.solve(f), "#\(i)")
            XCTAssertTrue(f.applying(moves).isSolved, "#\(i)")
            let tips = moves.filter { if case .tip = $0.kind { return true }; return false }
            XCTAssertLessThanOrEqual(tips.count, 4)
            XCTAssertLessThanOrEqual(moves.count - tips.count, 11)
            XCTAssertFalse(moves.contains { $0.isRotation })
            // Bước đỉnh nhỏ đứng trước.
            if let firstBig = moves.firstIndex(where: { if case .big = $0.kind { return true }; return false }) {
                XCTAssertTrue(moves[firstBig...].allSatisfy { if case .big = $0.kind { return true }; return false })
            }
        }
    }

    func testDaGiaiRong() {
        XCTAssertEqual(PyraSolver.solve(.solved), [])
    }

    func testMotBuoc() {
        for m in PyraMove.bigMoves + PyraMove.tipMoves {
            XCTAssertEqual(PyraSolver.solve(PyraFacelets.solved.applying(m)), [m.inverse], m.notation)
        }
    }

    func testKhongDaiHonDayXao() {
        var rng = CubeRandom(seed: 17)
        for _ in 0..<200 {
            let len = Int.random(in: 1...6, using: &rng)
            let ms = (0..<len).map { _ in PyraMove.bigMoves[Int.random(in: 0..<8, using: &rng)] }
            let sol = PyraSolver.solve(PyraFacelets.solved.applying(ms))!
            XCTAssertLessThanOrEqual(sol.count, len, ms.map(\.notation).joined(separator: " "))
        }
    }

    func testKhoiKhongHopLeTraNil() {
        var f = PyraFacelets.scrambled(seed: 1)
        let e = PyraPieces.edges[0]
        f.stickers.swapAt(e[0], e[1])
        XCTAssertNil(PyraSolver.solve(f))
    }
}
