@testable import AppHost
import XCTest

final class PuzzleStateTests: XCTestCase {
    func testBocKhongDoiNghia() {
        var rng = CubeRandom(seed: 7)
        let all = CubeMove.faceMoves + CubeMove.rotations
        for _ in 0..<50 {
            let ms = (0..<12).map { _ in all[Int.random(in: 0..<all.count, using: &rng)] }
            let f = CubeFacelets.solved(n: 3)
            let p = PuzzleState.cube(f).applying(ms.map(PuzzleMove.cube))
            XCTAssertEqual(p.cube, f.applying(ms))
            XCTAssertEqual(p.isSolved, f.applying(ms).isSolved)
            XCTAssertEqual(p.stickers, f.applying(ms).stickers)
            XCTAssertEqual(p.kind, .cube3)
        }
        for m in all {
            XCTAssertEqual(PuzzleMove.cube(m).inverse, .cube(m.inverse))
            XCTAssertEqual(PuzzleMove.cube(m).notation, m.notation)
            XCTAssertEqual(PuzzleMove.cube(m).isRotation, m.isRotation)
            XCTAssertEqual(PuzzleMove.cube(m).cube, m)
        }
        XCTAssertTrue(PuzzleState.cube(.solved(n: 3)).isSolved)
    }
}
