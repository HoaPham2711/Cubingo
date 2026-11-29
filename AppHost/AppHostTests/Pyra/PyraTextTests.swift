@testable import AppHost
import XCTest

final class PyraTextTests: XCTestCase {
    private let palette = PyraScanTests.unusual

    func testMoiBuocCoCauRieng() {
        let all = PyraMove.bigMoves + PyraMove.tipMoves + PyraMove.rotations
        let sentences = all.map { GuideText.sentence(PuzzleMove.pyra($0)) }
        XCTAssertEqual(Set(sentences).count, all.count)
        XCTAssertTrue(sentences.allSatisfy { !$0.isEmpty && !$0.lowercased().contains("cube") })
    }

    func testChuCoTenMauBangMauKhacChuan() {
        let b = CubeColor(raw: 0), c1 = CubeColor(raw: 1), c2 = CubeColor(raw: 2), c3 = CubeColor(raw: 3)
        let base = palette.name(b)
        let reasons: [SolverReason] = [
            .pyraHold(bottom: b, front: c1), .pyraTip(c1, c2, c3), .pyraCenter(c1, c2, c3), .pyraBottomEdge(c1, c2),
        ]
        for r in reasons {
            let s = GuideText.reason(r, palette: palette, base: b, top: b)
            for c in [c1, c2] where s.contains(palette.name(c)) == false {
                if case .pyraHold = r, c == c2 { continue }
                XCTFail("\(r): thiếu tên màu \(palette.name(c)) trong \"\(s)\"")
            }
            XCTAssertFalse(s.lowercased().contains("cube"), s)
        }
        XCTAssertTrue(GuideText.reason(.pyraBottomEdge(c1, c2), palette: palette, base: b, top: b).contains(base))
        for k in SolverStageKind.pyraStages {
            let t = GuideText.stageTitle(k, base: base, top: base), g = GuideText.stageGoal(k, base: base, top: base)
            XCTAssertFalse(t.isEmpty || g.isEmpty)
            XCTAssertFalse((t + g).lowercased().contains("cube"), "\(k)")
            XCTAssertLessThanOrEqual(g.count, 70, "\(k)")
        }
        XCTAssertTrue(GuideText.stageHeader(.pyraFirstLayer, base: base, top: base).hasPrefix("Stage 3"))
        XCTAssertTrue(GuideText.hold(.pyra(bottom: b, front: c1), palette: palette).contains(base))
    }

    func testBangKyHieuPyra() {
        let sections = GuideNotationSheet.sections(.pyraminx)
        XCTAssertEqual(sections.count, 3)
        XCTAssertEqual(sections.flatMap { $0.moves }.count, 24)
        XCTAssertEqual(GuideNotationSheet.sections(.cube3).flatMap { $0.moves }.count, 27)
    }
}
