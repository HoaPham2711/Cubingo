import Foundation

/// Gom 36 mẫu Pyraminx thành 4 nhóm × 9 ô. Không có tâm cố định làm mốc ⇒ mốc khởi tạo = điểm xa nhất trong Lab (bắt đầu
/// từ mẫu nhiều sắc nhất), rồi 6 vòng gán có ràng buộc (Hungarian, mỗi nhóm đúng 9) + tính lại trọng tâm. Có nhóm gần
/// trắng (L* > 50, C* < 40) ⇒ cân trắng theo nhóm đó rồi gom lại. Nhãn 0…3 xếp theo hue tăng dần (xác định).
enum PyraClusterer {
    static let rounds = 6
    /// Nhóm làm mốc cân trắng phải gần như không màu: viền nhựa xanh dương chụp thật có C* ≈ 40 (BonGao 2026-11-29) —
    /// ngưỡng 40 của 3×3 (tâm trắng dưới đèn vàng) làm cân trắng theo xanh dương, mọi màu lệch.
    static let whiteMaxChroma = 22.0

    static func cluster(_ samples: [CubeRGB]) -> ScanResult {
        precondition(samples.count == 36, "cần 36 mẫu")
        var r = run(samples)
        var whiteRef: CubeRGB?
        if let w = r.centroids.indices.first(where: {
            CubeColorMath.lab(r.rawMeans[$0]).x > 50 && CubeColorMath.chroma(r.rawMeans[$0]) < whiteMaxChroma
        }) {
            whiteRef = r.rawMeans[w]
            r = run(CubeColorMath.whiteBalanced(samples, white: r.rawMeans[w]), raw: samples)
        }
        // Nhãn theo hue của trọng tâm (màu gần xám xếp trước).
        let order = r.centroids.indices.sorted { a, b in
            func key(_ k: Int) -> Double {
                CubeColorMath.chroma(r.means[k]) < 20 ? -1 : CubeColorMath.hue(r.means[k])
            }
            return key(a) < key(b)
        }
        var label = [Int](repeating: 0, count: 4)
        for (l, k) in order.enumerated() { label[k] = l }
        var colors: [CubeColor: CubeRGB] = [:]
        for k in 0..<4 { colors[CubeColor(raw: UInt8(label[k]))] = r.means[k] }
        // Trạng thái hợp lệ khớp mẫu nhất (tự sửa vài ô đọc nhầm).
        let decoded = PyraDecoder.decode(r.samples, centroids: (0..<4).map { colors[CubeColor(raw: UInt8($0))]! })
        let stickers = decoded.facelets.stickers
        var confidence = r.confidence
        for i in decoded.corrected { confidence[i] = 0 }
        var ambiguous: (CubeColor, CubeColor)?
        search: for a in 0..<4 {
            for b in (a + 1)..<4 where CubeColorMath.deltaE(r.means[a], r.means[b]) < ScanClusterer.ambiguousCenterDeltaE {
                ambiguous = (CubeColor(raw: UInt8(label[a])), CubeColor(raw: UInt8(label[b])))
                break search
            }
        }
        var result = ScanResult(facelets: .pyra(PyraFacelets(stickers: stickers)), palette: CubePalette(colors: colors),
                                confidence: confidence, ambiguousCenters: ambiguous, whiteReference: whiteRef)
        result.corrected = decoded.corrected
        return result
    }

    private struct Run {
        var assignment: [Int]
        var centroids: [SIMD3<Double>]
        /// Trung bình RGB (sau cân trắng nếu có) và RGB thô của mỗi nhóm.
        var means: [CubeRGB]
        var rawMeans: [CubeRGB]
        var confidence: [Double]
        /// Mẫu đã dùng để gom (sau cân trắng nếu có).
        var samples: [CubeRGB]
    }

    private static func run(_ samples: [CubeRGB], raw: [CubeRGB]? = nil) -> Run {
        let labs = samples.map(CubeColorMath.lab)
        func dist(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> Double {
            let d = a - b
            return (d * d).sum().squareRoot()
        }
        // Khởi tạo: mẫu nhiều sắc nhất, rồi lần lượt mẫu xa nhất các mốc đã chọn.
        var seeds = [samples.indices.max { CubeColorMath.chroma(samples[$0]) < CubeColorMath.chroma(samples[$1]) }!]
        while seeds.count < 4 {
            let next = labs.indices.max { a, b in
                seeds.map { dist(labs[a], labs[$0]) }.min()! < seeds.map { dist(labs[b], labs[$0]) }.min()!
            }!
            seeds.append(next)
        }
        var centroids = seeds.map { labs[$0] }
        var assignment = [Int](repeating: 0, count: 36)
        for _ in 0..<rounds {
            let cost = labs.map { l in (0..<36).map { col in dist(l, centroids[col / 9]) } }
            assignment = ScanHungarian.assign(cost: cost).map { $0 / 9 }
            for k in 0..<4 {
                let members = labs.indices.filter { assignment[$0] == k }
                centroids[k] = members.map { labs[$0] }.reduce(SIMD3<Double>(0, 0, 0), +) / Double(members.count)
            }
        }
        func mean(_ src: [CubeRGB], _ k: Int) -> CubeRGB {
            let m = src.indices.filter { assignment[$0] == k }
            let s = m.reduce((0.0, 0.0, 0.0)) { ($0.0 + src[$1].r, $0.1 + src[$1].g, $0.2 + src[$1].b) }
            return CubeRGB(r: s.0 / Double(m.count), g: s.1 / Double(m.count), b: s.2 / Double(m.count))
        }
        let confidence = labs.indices.map { i -> Double in
            let mine = dist(labs[i], centroids[assignment[i]])
            let second = (0..<4).filter { $0 != assignment[i] }.map { dist(labs[i], centroids[$0]) }.min()!
            return second - mine
        }
        return Run(assignment: assignment, centroids: centroids, means: (0..<4).map { mean(samples, $0) },
                   rawMeans: (0..<4).map { mean(raw ?? samples, $0) }, confidence: confidence, samples: samples)
    }
}
