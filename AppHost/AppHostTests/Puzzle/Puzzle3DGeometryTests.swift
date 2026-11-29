@testable import AppHost
import simd
import XCTest

final class Puzzle3DGeometryTests: XCTestCase {
    /// Hình học chung của 3×3 trùng cảnh cũ (`Cube3DScene`): cùng miếng quay, cùng trục/góc, mỗi ô đúng một sticker.
    func testCube3TrungCanhCu() {
        let g = Puzzle3DGeometry.of(.cube3)
        let scene = Cube3DScene(.solved(n: 3))
        XCTAssertEqual(g.pieces.count, 26)
        for m in CubeMove.faceMoves + CubeMove.rotations {
            let old = Set(scene.members(m).map { scene.cubies[$0].id })
            XCTAssertEqual(Set(g.members(.cube(m))), old, m.notation)
            let a = g.axisAngle(.cube(m)), b = Cube3DScene.axisAngle(m)
            XCTAssertEqual(a.axis, b.axis, m.notation)
            XCTAssertEqual(a.radians, b.radians, accuracy: 1e-6, m.notation)
            XCTAssertEqual(g.quarterSteps(.cube(m)).count, m.turns == 2 ? 2 : 1, m.notation)
        }
        let facelets = g.pieces.flatMap { p in p.stickers.map { $0.facelet } }
        XCTAssertEqual(facelets.sorted(), Array(0..<54))
        for (p, c) in zip(g.pieces, scene.cubies) {
            XCTAssertEqual(p.id, c.id)
            XCTAssertEqual(p.home, SIMD3<Float>(Float(c.position.x), Float(c.position.y), Float(c.position.z)) / 2)
            for st in p.stickers {
                let n = SIMD3<Int>(Int(st.normal.x.rounded()), Int(st.normal.y.rounded()), Int(st.normal.z.rounded()))
                XCTAssertEqual(scene.faceletIndex(cubie: c.id, local: n), st.facelet)
            }
        }
    }
}
