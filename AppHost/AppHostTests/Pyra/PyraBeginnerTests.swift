@testable import AppHost
import XCTest

/// Teach me Pyraminx. Class > 2 s ở -O0 có thể xảy ra (500 lời giải 4 chặng): đây là bằng chứng chính rằng mỗi chặng
/// luôn đạt mục tiêu.
final class PyraBeginnerTests: XCTestCase {
    private func moves(_ s: SolverStage) -> [PyraMove] { s.steps.map { $0.move.pyra! } }

    private func tipsAligned(_ f: PyraFacelets) -> Bool {
        PyraVertex.allCases.allSatisfy { PyraPieces.tipTurns(f, $0) == 0 }
    }

    private func centersAligned(_ f: PyraFacelets) -> Bool {
        guard let fc = PyraPieces.faceColors(f) else { return false }
        return PyraVertex.allCases.allSatisfy { v in PyraPieces.centers[v]!.allSatisfy { f.stickers[$0] == fc[PyraFace(rawValue: $0 / 9)!] } }
    }

    private func check(_ f: PyraFacelets, base: CubeColor, _ label: String) {
        let stages = PyraBeginner.solve(f, base: base)
        XCTAssertEqual(stages.map(\.kind), [.pyraTips, .pyraCenters, .pyraFirstLayer, .pyraLastLayer], label)
        for k in 1..<4 { XCTAssertEqual(stages[k].start, stages[k - 1].end, label) }
        XCTAssertEqual(stages[0].start, .pyra(f), label)
        let e0 = stages[0].end.pyra!, e1 = stages[1].end.pyra!, e2 = stages[2].end.pyra!, e3 = stages[3].end.pyra!
        XCTAssertTrue(tipsAligned(e0), "tips \(label)")
        XCTAssertTrue(tipsAligned(e1) && centersAligned(e1), "centers \(label)")
        let fc = PyraPieces.faceColors(e2)!
        // Đã giải xong sau chặng 2 ⇒ không bắt đổi tay cầm.
        if !e1.isSolved {
            XCTAssertEqual(fc[.d], base, "đáy là màu nền \(label)")
            XCTAssertTrue((0..<9).allSatisfy { e2.stickers[27 + $0] == base }, "first layer \(label)")
        }
        XCTAssertTrue(PyraPieces.edges[3...].allSatisfy { e in e.allSatisfy { e2.stickers[$0] == fc[PyraFace(rawValue: $0 / 9)!] } },
                      "cạnh đáy \(label)")
        XCTAssertTrue(e3.isSolved, "last layer \(label)")
        let faceMoves = stages.flatMap(moves).filter { !$0.isRotation }
        XCTAssertLessThanOrEqual(faceMoves.count, 40, label)
        // Đổi tay cầm chỉ trước chặng 3.
        for (k, s) in stages.enumerated() where k != 2 {
            XCTAssertFalse(moves(s).contains { $0.isRotation }, "\(label) chặng \(k + 1)")
        }
    }

    func testMoiChangDatMucTieu() {
        for i in 0..<500 {
            let f = PyraFacelets.scrambled(seed: UInt64(9000 + i))
            check(f, base: CubeColor(raw: UInt8(i % 4)), "#\(i)")
        }
    }

    /// Mọi ca tầng cuối (đáy + tâm + đỉnh đúng, 3 cạnh trên tuỳ ý hợp lệ) đều giải bằng công thức có tên.
    func testMoiCaTangCuoi() {
        var cases: [PyraFacelets] = []
        let top = Array(PyraPieces.edges[0..<3])
        let solved = PyraFacelets.solved
        let colors = top.map { e in e.map { solved.stickers[$0] } }
        for perm in [[0, 1, 2], [1, 2, 0], [2, 0, 1], [0, 2, 1], [1, 0, 2], [2, 1, 0]] {
            for flips in 0..<8 {
                var f = solved
                for (slot, piece) in perm.enumerated() {
                    let c = (flips >> slot) & 1 == 1 ? colors[piece].reversed() : colors[piece]
                    for (i, col) in zip(top[slot], c) { f.stickers[i] = col }
                }
                if PyraValidation.firstIssue(f, confidence: nil) == nil { cases.append(f) }
            }
        }
        XCTAssertEqual(cases.count, 12)
        for (i, f) in cases.enumerated() {
            for pre in [[], PyraMove.parse("U")!, PyraMove.parse("U'")!] {
                let g = f.applying(pre)
                let s = PyraBeginner.lastLayer(g)
                XCTAssertTrue(g.applying(s.moves).isSolved, "ca \(i)")
                XCTAssertTrue(s.named, "ca \(i) phải giải bằng công thức có tên")
            }
        }
    }

    func testBangMauKhacChuan() {
        let map: [UInt8: UInt8] = [0: 3, 1: 0, 2: 1, 3: 2]
        for i in 0..<50 {
            let f = PyraFacelets.scrambled(seed: UInt64(400 + i))
            let g = PyraFacelets(stickers: f.stickers.map { CubeColor(raw: map[$0.raw]!) })
            check(g, base: CubeColor(raw: 1), "đổi nhãn #\(i)")
        }
    }

    func testDaGiaiBonChangRong() {
        let stages = PyraBeginner.solve(.solved, base: CubeColor(raw: 3))
        XCTAssertEqual(stages.count, 4)
        XCTAssertTrue(stages.allSatisfy { $0.steps.isEmpty })
    }

    func testCheckSpecKhopMucTieu() {
        let f = PyraFacelets.scrambled(seed: 31)
        let stages = PyraBeginner.solve(f, base: CubeColor(raw: 0))
        for s in stages where !s.steps.isEmpty {
            let spec = GuideCheck.spec(s.kind)
            let want = GuideCheck.faceColors(s.end, spec.face)
            XCTAssertTrue(GuideCheck.matches(want, expected: s.end, spec: spec), "\(s.kind)")
            XCTAssertTrue(GuideCheck.matches(PuzzleKind.pyraminx.rotateGrid(want), expected: s.end, spec: spec), "xoay 120°")
            var wrong = want
            let i = spec.indices[0]
            wrong[i] = CubeColor(raw: (wrong[i].raw + 1) % 4)
            XCTAssertFalse(GuideCheck.matches(wrong, expected: s.end, spec: spec), "\(s.kind) sai một ô")
        }
    }
}
