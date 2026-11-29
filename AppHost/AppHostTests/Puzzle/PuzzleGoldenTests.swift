@testable import AppHost
import XCTest

/// Lưới hồi quy vàng của 3×3: lời giải Teach me, Just solve it và kết quả gom màu của code TRƯỚC khi làm chung
/// (2026-11-29). Mọi tái cấu trúc sau phải giữ digest trùng từng ký tự. Mảng vàng rỗng ⇒ test FAIL và in literal để dán
/// vào `PuzzleGoldenData` (chế độ ghi). Class > 2 s ở -O0 (Kociemba 20 trạng thái + 200 lời giải Teach me): đây là bằng
/// chứng chính rằng làm chung không đổi hành vi 3×3.
final class PuzzleGoldenTests: XCTestCase {
    private static let centers = Dictionary(uniqueKeysWithValues: CubeFace.allCases.map { ($0, CubeColor($0)) })

    private static func randomFacelets(seed: UInt64, count: Int) -> [CubeFacelets] {
        var rng = CubeRandom(seed: seed)
        return (0..<count).map { _ in CubeRandom.state(using: &rng).facelets(centers: centers) }
    }

    private func check(_ name: String, _ lines: [String], against golden: [UInt64],
                       file: StaticString = #filePath, line: UInt = #line) {
        let digests = lines.map(PuzzleGolden.digest)
        if golden.isEmpty {
            let literal = digests.map { String(format: "0x%016llx", $0) }.joined(separator: ", ")
            XCTFail("GHI VÀNG \(name): [\(literal)]", file: file, line: line)
            return
        }
        XCTAssertEqual(digests.count, golden.count, "\(name): số mục", file: file, line: line)
        for (i, (d, g)) in zip(digests, golden).enumerated() where d != g {
            XCTFail("\(name) #\(i) lệch vàng:\n\(lines[i])", file: file, line: line)
            return
        }
    }

    static func describe(_ stages: [SolverStage]) -> String {
        stages.map { s in
            "\(s.kind.rawValue):" + s.steps.map { st in
                "\(st.move.notation)|\(st.reason.map { String(describing: $0) } ?? "-")|"
                    + "\(st.algorithm.map { String(describing: $0) } ?? "-")"
            }.joined(separator: ",")
        }.joined(separator: ";")
    }

    /// Không dùng `String(describing:)` cho outcome: tên kiểu bên trong sẽ đổi khi làm chung.
    static func describe(_ o: ScanReviewOutcome) -> String {
        switch o {
        case .ok(let f): return "ok:" + f.stickers.map { String($0.raw) }.joined()
        case .autoFixed(let f): return "fixed:" + f.stickers.map { String($0.raw) }.joined()
        case .issue(let i): return "issue:\(i)"
        case .incomplete(let m): return "incomplete:\(m)"
        case .ambiguousCenters: return "ambiguous"
        }
    }

    func testTeachMeVang() {
        let lines = Self.randomFacelets(seed: 2029, count: 200).map { f in
            Self.describe(SolverBeginner.solve(f, base: CubeColor(.d)))
        }
        check("teach", lines, against: PuzzleGoldenData.teach)
    }

    func testJustSolveVang() async throws {
        let solver = SolverQuick(tables: { solverTestTables })
        var rng = CubeRandom(seed: 2030)
        var lines: [String] = []
        for _ in 0..<20 {
            let c = CubeRandom.state(using: &rng)
            let moves = try await solver.solve(c, timeout: .seconds(5))
            lines.append(moves.map(\.notation).joined(separator: " "))
        }
        check("quick", lines, against: PuzzleGoldenData.quick)
    }

    @MainActor
    func testQuetVang() {
        var lines: [String] = []
        for (k, f) in Self.randomFacelets(seed: 2031, count: 8).enumerated() {
            for c in ScanFixtures.all {
                let samples = ScanFixtures.samples(for: f, palette: .manualDefault, c, seed: UInt64(100 + k))
                let r = ScanClusterer.cluster(samples, n: 3)
                let review = ScanReviewModel(scan: r)
                let outcome = review.validate()
                let pal = CubeColor.all.map { c -> String in
                    let x = r.palette.rgb(c)
                    return String(format: "%.3f/%.3f/%.3f", x.r, x.g, x.b)
                }.joined(separator: " ")
                lines.append(r.facelets.stickers.map { String($0.raw) }.joined()
                    + "|" + r.confidence.map { String(format: "%.2f", $0) }.joined(separator: ",")
                    + "|" + pal + "|" + Self.describe(outcome))
            }
        }
        check("scan", lines, against: PuzzleGoldenData.scan)
    }
}

enum PuzzleGolden {
    /// FNV-1a 64 bit trên UTF-8.
    static func digest(_ s: String) -> UInt64 {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for b in s.utf8 {
            h ^= UInt64(b)
            h = h &* 0x0000_0100_0000_01b3
        }
        return h
    }
}
