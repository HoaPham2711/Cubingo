import Foundation

/// Kiểm hợp lệ Pyraminx (spec §5.2): đếm màu ⇒ miếng không thể (tâm, đỉnh nhỏ, cạnh) ⇒ lật cạnh ⇒ đổi chỗ cạnh. Cấu
/// hình cạnh hợp lệ ⇔ có trong bảng BFS (`PyraTables`) — đúng theo cách dựng, không cần đại số chẵn lẻ viết tay.
enum PyraValidation {
    static func firstIssue(_ f: PyraFacelets, confidence: [Double]?) -> CubeIssue? {
        var counts: [CubeColor: Int] = [:]
        for c in f.stickers { counts[c, default: 0] += 1 }
        var colors = Set(counts.keys)
        if colors.count < 4 { for k in 0..<4 { colors.insert(CubeColor(raw: UInt8(k))) } }
        let sorted = colors.sorted { $0.raw < $1.raw }
        if colors.count != 4 || sorted.contains(where: { counts[$0, default: 0] != 9 }) {
            let over = sorted.max { counts[$0, default: 0] < counts[$1, default: 0] }!
            let under = sorted.min { counts[$0, default: 0] < counts[$1, default: 0] }!
            let extra = counts[over, default: 0] - 9
            var suspects: [Int] = []
            if let confidence, extra > 0 {
                suspects = f.stickers.indices.filter { f.stickers[$0] == over }
                    .sorted { confidence[$0] < confidence[$1] }.prefix(extra).sorted()
            }
            return .colorCount(over: over, under: under, overCount: counts[over, default: 0],
                               underCount: counts[under, default: 0], suspects: suspects)
        }
        guard let n = PyraPieces.normalized(f) else {
            // Tâm trục nào không đủ 3 màu khác nhau / trùng bộ với tâm khác.
            let bad = PyraVertex.allCases.first { Set(PyraPieces.centers[$0]!.map { f.stickers[$0] }).count < 3 }
            return .impossiblePiece(stickers: PyraPieces.centers[bad ?? .u]!)
        }
        let tables = PyraTables.shared
        for v in PyraVertex.allCases {
            let ix = PyraPieces.centers[v]!
            if !tables.centerTriples[v]!.contains(ix.map { n.stickers[$0].raw }) { return .impossiblePiece(stickers: ix) }
        }
        for v in PyraVertex.allCases where PyraPieces.tipTurns(n, v) == nil {
            return .impossiblePiece(stickers: PyraPieces.tips[v]! + PyraPieces.centers[v]!)
        }
        var pairs = Set<Set<UInt8>>()
        for e in PyraPieces.edges {
            let p = Set(e.map { n.stickers[$0].raw })
            if p.count != 2 || !pairs.insert(p).inserted { return .impossiblePiece(stickers: e) }
        }
        if tables.edgeIndex[PyraTables.edgeKey(n)] != nil { return nil }
        for e in PyraPieces.edges {
            var t = n
            t.stickers.swapAt(e[0], e[1])
            if tables.edgeIndex[PyraTables.edgeKey(t)] != nil { return .flippedEdge }
        }
        return .swappedPieces
    }

    /// Mặt đáy chụp lệch 120°/240° hay gặp nhất khi quét: trả hướng KHÁC hướng gốc nếu nó là hướng hợp lệ DUY NHẤT.
    static func repairScanOrientation(_ f: PyraFacelets) -> PyraFacelets? {
        var found: PyraFacelets?
        var foundIsIdentity = false
        var hits = 0
        var g = f
        for k in 0..<3 {
            if firstIssue(g, confidence: nil) == nil {
                hits += 1
                if hits > 1 { return nil }
                found = g
                foundIsIdentity = k == 0
            }
            g = rotatingGrid(g, .d)
        }
        return foundIsIdentity ? nil : found
    }

    /// Xoay lưới ô của một mặt 120°.
    static func rotatingGrid(_ f: PyraFacelets, _ face: PyraFace) -> PyraFacelets {
        let rot = PyraGeometry.shared.cellRotation(face)
        var out = f
        let base = face.rawValue * 9
        for c in 0..<9 { out.stickers[base + rot[c]] = f.stickers[base + c] }
        return out
    }
}
