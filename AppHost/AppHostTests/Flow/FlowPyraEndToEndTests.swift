@testable import AppHost
import XCTest

/// Đi hết luồng Pyraminx bằng logic thật: chọn Pyramid ⇒ quét 4 mặt ⇒ chọn cách giải ⇒ chỉ bước tới xong; quét kiểm
/// tra sau chặng (khớp / lệch ⇒ quét lại ⇒ lập lại lời giải giữ màu nền).
@MainActor
final class FlowPyraEndToEndTests: XCTestCase {
    private let quick = SolverQuick(tables: { solverTestTables })

    private func scanned(_ seed: UInt64) -> ScanResult {
        let f = PyraFacelets.scrambled(seed: seed)
        let s = PyraScanTests.samples(f, palette: PyraScanTests.standard, seed: seed)
        let m = ScanCaptureModel(kind: .pyraminx)
        for st in ScanProtocol.steps(for: .pyraminx) { ScanFixtures.press(m, st.image.map { s[$0] }) }
        return m.result!
    }

    /// Ảnh camera thấy khi đưa mặt của quét kiểm tra vào camera, từ trạng thái thật.
    private func checkImage(_ s: GuideSession, palette: CubePalette, spec: GuideCheckSpec) -> [CubeRGB] {
        GuideCheckFlow.imageIndices(spec.face).map { palette.rgb(s.state.stickers[$0]) }
    }

    func testTeachMeTuQuetToiGiaiXong() async {
        let flow = FlowModel()
        flow.choose(.pyramid)
        XCTAssertEqual(flow.path, [.scan])
        XCTAssertEqual(flow.kind, .pyraminx)
        flow.didScan(scanned(61))
        XCTAssertEqual(flow.path, [.mode])
        await flow.startGuide(.teach, quickSolver: quick)
        let s = flow.session!
        XCTAssertEqual(s.stages.map(\.kind), SolverStageKind.pyraStages)
        var guardCount = 0
        while s.phase != .finished, guardCount < 500 {
            switch s.phase {
            case .step: s.next()
            case .stageDone:
                let spec = GuideCheck.spec(s.currentStage.kind)
                let img = checkImage(s, palette: flow.palette!, spec: spec)
                XCTAssertEqual(GuideCheckFlow.press(image: img, palette: flow.palette!, white: flow.whiteReference,
                                                    spec: spec, expected: s.state), .match, "\(s.currentStage.kind)")
                flow.checkMatched()
            case .finished: break
            }
            guardCount += 1
        }
        XCTAssertTrue(s.state.isSolved)
        flow.didFinishGuide()
        XCTAssertEqual(flow.path.last, .done)
    }

    func testJustSolveItTuQuetToiGiaiXong() async {
        let flow = FlowModel()
        flow.choose(.pyramid)
        flow.didScan(scanned(62))
        await flow.startGuide(.quick, quickSolver: quick)
        let s = flow.session!
        XCTAssertLessThanOrEqual(s.stepCount, 15)
        while s.phase != .finished { s.next() }
        XCTAssertTrue(s.state.isSolved)
    }

    func testLechThiQuetLaiGiuMauNen() async {
        let flow = FlowModel()
        flow.choose(.pyramid)
        flow.didScan(scanned(63))
        await flow.startGuide(.teach, quickSolver: quick)
        let base = flow.session!.base
        let baseRGB = flow.palette!.rgb(base)
        flow.startRescan()
        XCTAssertEqual(flow.path, [.scan])
        flow.didScan(scanned(64))
        XCTAssertEqual(flow.path, [.mode, .guide(.teach)])
        XCTAssertLessThan(CubeColorMath.deltaE(flow.palette!.rgb(flow.session!.base), baseRGB), 10)
    }
}
