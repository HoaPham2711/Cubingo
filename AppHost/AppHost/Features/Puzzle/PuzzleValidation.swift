import Foundation

/// Kiểm hợp lệ và tự sửa hướng quét, rẽ theo loại khối (3×3 = `CubeValidation`).
enum PuzzleValidation {
    static func firstIssue(_ s: PuzzleState, confidence: [Double]?) -> CubeIssue? {
        switch s {
        case .cube(let f): return CubeValidation.firstIssue(f, confidence: confidence)
        case .pyra(let p): return PyraValidation.firstIssue(p, confidence: confidence)
        }
    }

    /// Đúng MỘT cách xoay lại các mặt quét dễ lệch làm khối hợp lệ ⇒ trạng thái đã sửa.
    static func repairScanOrientation(_ s: PuzzleState) -> PuzzleState? {
        switch s {
        case .cube(let f): return CubeValidation.repairScanOrientation(f).map(PuzzleState.cube)
        case .pyra(let p): return PyraValidation.repairScanOrientation(p).map(PuzzleState.pyra)
        }
    }
}
