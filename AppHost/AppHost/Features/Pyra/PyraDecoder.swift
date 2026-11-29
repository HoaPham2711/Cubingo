import Foundation

/// Giải mẫu quét ra trạng thái Pyraminx HỢP LỆ khớp mẫu nhất (khả năng cực đại): thay vì gán từng ô màu gần nhất rồi
/// mới kiểm, chấm điểm mọi trạng thái hợp lệ — 24 cách gán màu cho mặt × (tâm, đỉnh: 3 hướng mỗi miếng, chọn riêng) ×
/// 11 520 cấu hình cạnh — và lấy trạng thái có tổng ΔE nhỏ nhất. Vài ô đọc nhầm tự sửa; `corrected` = các ô kết quả khác
/// màu gần nhất của chính ô đó (màn kiểm tra tô cam để người dùng liếc lại).
enum PyraDecoder {
    struct Result: Equatable {
        let facelets: PyraFacelets
        let corrected: Set<Int>
    }

    /// ΔE trần mỗi ô: một mẫu hỏng hẳn (chói, lẫn nền) không được kéo cả lời giải.
    static let costCap = 60.0

    /// Nhãn chuẩn hoá (= chỉ số mặt) của 3 ô tâm / đỉnh của đỉnh V sau k nấc vặn, k = 0…2.
    private static let centerPatterns: [PyraVertex: [[UInt8]]] = patterns(PyraPieces.centers) { PyraMove(.big($0)) }
    private static let tipPatterns: [PyraVertex: [[UInt8]]] = patterns(PyraPieces.tips) { PyraMove(.tip($0)) }

    private static func patterns(_ cells: [PyraVertex: [Int]], _ move: (PyraVertex) -> PyraMove)
        -> [PyraVertex: [[UInt8]]] {
        var out: [PyraVertex: [[UInt8]]] = [:]
        for v in PyraVertex.allCases {
            var s = PyraFacelets.solved
            var list: [[UInt8]] = []
            for _ in 0..<3 {
                list.append(cells[v]!.map { s.stickers[$0].raw })
                s = s.applying(move(v))
            }
            out[v] = list
        }
        return out
    }

    private static let permutations: [[Int]] = {
        func perms(_ a: [Int]) -> [[Int]] {
            guard a.count > 1 else { return [a] }
            return a.indices.flatMap { i -> [[Int]] in
                var rest = a
                let x = rest.remove(at: i)
                return perms(rest).map { [x] + $0 }
            }
        }
        return perms([0, 1, 2, 3])
    }()

    /// `samples`: 36 mẫu theo thứ tự facelet; `centroids`: màu đại diện của nhãn 0…3.
    static func decode(_ samples: [CubeRGB], centroids: [CubeRGB]) -> Result {
        let labs = samples.map(CubeColorMath.lab), cl = centroids.map(CubeColorMath.lab)
        let cost: [[Double]] = labs.map { l in
            cl.map { c in
                let d = l - c
                return min((d * d).sum().squareRoot(), costCap)
            }
        }
        let edgeCells = PyraPieces.edges.flatMap { $0 }
        let keys = PyraTables.shared.edgeKeys
        var best = Double.infinity
        var bestStickers = [UInt8](repeating: 0, count: 36)
        for pi in permutations {
            var total = 0.0
            var stickers = [UInt8](repeating: 0, count: 36)
            for (cells, pats) in [(PyraPieces.centers, centerPatterns), (PyraPieces.tips, tipPatterns)] {
                for v in PyraVertex.allCases {
                    let ix = cells[v]!
                    var bk = 0, bc = Double.infinity
                    for (k, p) in pats[v]!.enumerated() {
                        var c = 0.0
                        for j in 0..<3 { c += cost[ix[j]][pi[Int(p[j])]] }
                        if c < bc { bc = c; bk = k }
                    }
                    total += bc
                    for j in 0..<3 { stickers[ix[j]] = UInt8(pi[Int(pats[v]![bk][j])]) }
                }
            }
            guard total < best else { continue }
            // Bảng 12 ô cạnh × 4 nhãn chuẩn hoá cho cách gán màu này.
            var table = [Double](repeating: 0, count: 48)
            for j in 0..<12 { for l in 0..<4 { table[j * 4 + l] = cost[edgeCells[j]][pi[l]] } }
            var be = 0, bc = Double.infinity
            for (e, key) in keys.enumerated() {
                var c = 0.0
                for j in 0..<12 { c += table[j * 4 + Int(key[j])] }
                if c < bc { bc = c; be = e }
            }
            total += bc
            if total < best {
                best = total
                for j in 0..<12 { stickers[edgeCells[j]] = UInt8(pi[Int(keys[be][j])]) }
                bestStickers = stickers
            }
        }
        let f = PyraFacelets(stickers: bestStickers.map { CubeColor(raw: $0) })
        let corrected = Set((0..<36).filter { i in
            let nearest = (0..<4).min { cost[i][$0] < cost[i][$1] }!
            return nearest != Int(bestStickers[i])
        })
        return Result(facelets: f, corrected: corrected)
    }
}
