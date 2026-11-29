@testable import AppHost
import simd
import XCTest

final class Pyra3DGeometryTests: XCTestCase {
    private let g = Puzzle3DGeometry.of(.pyraminx)
    private let all = PyraMove.bigMoves + PyraMove.tipMoves + PyraMove.rotations

    func testMoiOMotSticker() {
        XCTAssertEqual(g.pieces.count, 14)
        let facelets = g.pieces.flatMap { p in p.stickers.map { $0.facelet } }
        XCTAssertEqual(facelets.sorted(), Array(0..<36))
        for p in g.pieces {
            guard case .convex(let faces) = p.body else { return XCTFail("thân phải là đa diện lồi") }
            XCTAssertGreaterThanOrEqual(faces.count, 4)
        }
    }

    /// Ô của các miếng quay = đúng các ô mà hoán vị của bước đổi chỗ (hoặc nằm yên trên trục — không có).
    func testMembersKhopHoanVi() {
        for m in all {
            let ids = Set(g.members(.pyra(m)))
            let fromPieces = Set(g.pieces.filter { ids.contains($0.id) }.flatMap { p in p.stickers.map { $0.facelet } })
            let perm = PyraGeometry.shared.permutation(m)
            let moved = Set(perm.indices.filter { perm[$0] != $0 })
            XCTAssertEqual(fromPieces, moved, m.notation)
        }
    }

    /// Quay trọng tâm sticker bằng `axisAngle` rơi đúng trọng tâm ô đích của hoán vị.
    func testQuayTrongTamVeO() {
        var center: [Int: SIMD3<Float>] = [:]
        for p in g.pieces {
            for st in p.stickers {
                guard case .triangle(let pts) = st.shape else { return XCTFail("sticker tam giác") }
                center[st.facelet] = p.home + pts.reduce(SIMD3<Float>(0, 0, 0), +) / 3
            }
        }
        for m in all {
            let aa = g.axisAngle(.pyra(m))
            let q = simd_quatf(angle: aa.radians, axis: aa.axis)
            let perm = PyraGeometry.shared.permutation(m)
            for target in 0..<36 where perm[target] != target {
                XCTAssertLessThan(simd_distance(q.act(center[perm[target]]!), center[target]!), 1e-3, m.notation)
            }
        }
    }

    @MainActor
    func testBamNhanhKhongLechTrangThai() {
        let c = Cube3DController()
        var state = PuzzleState.pyra(.solved)
        c.update(state: state, palette: .manualDefault, animation: nil, speed: .medium, highlight: nil, onEnd: {})
        let ms = PyraMove.parse("U r' L b B'")!
        for (k, m) in ms.enumerated() {
            state = state.applying(.pyra(m))
            c.update(state: state, palette: .manualDefault, animation: PuzzleAnimation(move: .pyra(m), reverse: false, token: k + 1),
                     speed: .slow, highlight: nil, onEnd: {})
        }
        c.finish(token: 99, state: state, palette: .manualDefault, highlight: nil)
        XCTAssertEqual(c.displayedState, state)
        XCTAssertFalse(c.isAnimating)
    }
}
