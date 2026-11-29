import Foundation

/// Trạng thái theo ô của mọi loại khối (kiểu tổng bọc kiểu riêng; 3×3 giữ nguyên `CubeFacelets`).
enum PuzzleState: Hashable {
    case cube(CubeFacelets)

    var kind: PuzzleKind {
        switch self {
        case .cube: return .cube3
        }
    }

    var stickers: [CubeColor] {
        switch self {
        case .cube(let f): return f.stickers
        }
    }

    var isSolved: Bool {
        switch self {
        case .cube(let f): return f.isSolved
        }
    }

    /// Dựng lại cùng loại với mảng nhãn khác (màn kiểm tra, quét).
    func with(stickers s: [CubeColor]) -> PuzzleState {
        switch self {
        case .cube(let f): return .cube(CubeFacelets(n: f.n, stickers: s))
        }
    }

    static func make(_ kind: PuzzleKind, stickers s: [CubeColor]) -> PuzzleState {
        kind.solved.with(stickers: s)
    }

    func applying(_ m: PuzzleMove) -> PuzzleState {
        switch (self, m) {
        case let (.cube(f), .cube(c)): return .cube(f.applying(c))
        }
    }

    func applying(_ ms: [PuzzleMove]) -> PuzzleState { ms.reduce(self) { $0.applying($1) } }

    var cube: CubeFacelets? {
        switch self {
        case .cube(let f): return f
        }
    }
}

/// Cách cầm khối hiện ở chip "Hold: …".
enum PuzzleHold: Equatable {
    case cube(top: CubeColor, front: CubeColor)
}

/// Yêu cầu phát hoạt ảnh một bước. `token` đổi ⇒ chạy (lại) — Replay phát cùng bước với token mới.
struct PuzzleAnimation: Equatable {
    let move: PuzzleMove
    /// `true` ⇒ phát bước NGƯỢC (Back): khối đi từ `state.applying(move)` về `state`.
    let reverse: Bool
    let token: Int
}
