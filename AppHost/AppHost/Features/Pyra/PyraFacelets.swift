import Foundation

/// Trạng thái Pyraminx theo ô: 36 nhãn màu, `face * 9 + ô` (thứ tự mặt `f r l d`, ô theo `PyraGeometry`).
struct PyraFacelets: Hashable {
    var stickers: [CubeColor]

    init(stickers: [CubeColor]) {
        precondition(stickers.count == 36, "sai số ô")
        self.stickers = stickers
    }

    /// Đã giải: ô của mặt k mang `CubeColor(raw: k)`.
    static let solved = PyraFacelets(stickers: (0..<36).map { CubeColor(raw: UInt8($0 / 9)) })

    func applying(_ m: PyraMove) -> PyraFacelets {
        let perm = PyraGeometry.shared.permutation(m)
        return PyraFacelets(stickers: perm.map { stickers[$0] })
    }

    func applying(_ ms: [PyraMove]) -> PyraFacelets { ms.reduce(self) { $0.applying($1) } }

    /// Mỗi mặt một màu.
    var isSolved: Bool {
        (0..<4).allSatisfy { f in stickers[(f * 9)..<(f * 9 + 9)].allSatisfy { $0 == stickers[f * 9] } }
    }

    func color(_ f: PyraFace, _ cell: Int) -> CubeColor { stickers[f.rawValue * 9 + cell] }
}
