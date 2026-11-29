import Foundation

/// Hai mẫu của một ô: vùng giữa (thu 0,4) và dải viền (giữa thu 0,70 và 0,95).
struct ScanCellSample: Equatable {
    let center: CubeRGB
    let rim: CubeRGB
    /// Màu nhựa của cả ô (mode hue của pixel nhựa, `ScanSampler.plasticColor`); có thì dùng ở mọi kiểu.
    var plastic: CubeRGB? = nil
}

/// Kiểu màu của khối: `solid` = ô màu đặc (dán thường / không dán), `carbon` = miếng dán đen ở giữa, màu ở viền nhựa.
/// Tự nhận theo cả lần quét (spec Pyraminx §5.3), không hỏi người dùng.
enum ScanStyle: String, Equatable {
    case solid, carbon

    /// Vùng giữa gần như không màu (C* < 12): vân carbon chụp thật có L* 30–45, không đen tuyền (ảnh user 2026-11-29).
    static let centerMaxChroma = 12.0
    /// Viền có màu rõ hơn hẳn vùng giữa (nhựa màu)…
    static let rimChromaGain = 25.0
    /// …hoặc sáng hơn hẳn (nhựa trắng của 3×3 carbon).
    static let rimLightGain = 30.0
    /// Tỉ lệ ô trông carbon để coi cả lần quét là carbon.
    static let carbonShare = 2.0 / 3.0

    static func looksCarbon(_ s: ScanCellSample) -> Bool {
        let cc = CubeColorMath.chroma(s.center), rc = CubeColorMath.chroma(s.rim)
        let cl = CubeColorMath.lab(s.center).x, rl = CubeColorMath.lab(s.rim).x
        return cc < centerMaxChroma && (rc - cc > rimChromaGain || rl - cl > rimLightGain)
    }

    static func detect(_ cells: [ScanCellSample]) -> ScanStyle {
        guard !cells.isEmpty else { return .solid }
        let n = cells.filter(looksCarbon).count
        return Double(n) >= carbonShare * Double(cells.count) ? .carbon : .solid
    }

    func color(_ s: ScanCellSample) -> CubeRGB { s.plastic ?? (self == .carbon ? s.rim : s.center) }
}
