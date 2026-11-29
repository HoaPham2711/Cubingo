import Foundation

#if targetEnvironment(simulator)
/// Nguồn giả cho màn quét trên Simulator (không có camera): một trạng thái mẫu cố định (`CubeRandom(seed: 2026)`,
/// bảng màu `manualDefault`, ánh sáng ban ngày), quyền camera luôn có.
enum ScanPreviewSeed {
    static let state: CubeFacelets = {
        var rng = CubeRandom(seed: 2026)
        let centers = Dictionary(uniqueKeysWithValues: CubeFace.allCases.map { ($0, CubeColor($0)) })
        return CubeRandom.state(using: &rng).facelets(centers: centers)
    }()

    static let cameraAuth = ScanCameraAuth(status: { .authorized }, request: { true })

    /// Pyraminx mẫu cố định + bảng màu xanh lá / vàng / đỏ / xanh dương (như khối của user).
    static let pyraState = PyraFacelets.solved.applying(PyraMove.parse("U l R' b B L' u r' U' R")!)
    static let pyraPalette = CubePalette(colors: [
        CubeColor(raw: 0): CubeColorName.green.standardRGB, CubeColor(raw: 1): CubeColorName.yellow.standardRGB,
        CubeColor(raw: 2): CubeColorName.red.standardRGB, CubeColor(raw: 3): CubeColorName.blue.standardRGB,
    ])

    /// 36 mẫu Pyraminx theo thứ tự ô.
    static var samples36: [CubeRGB] {
        (0..<36).map { i in
            let c = pyraPalette.rgb(pyraState.stickers[i])
            let j = Double((i * 7) % 5) * 0.006
            return CubeRGB(r: min(c.r * 0.88 + j, 1), g: min(c.g * 0.88 + j, 1), b: min(c.b * 0.88 + j, 1))
        }
    }

    /// Kết quả quét đầy đủ của Pyraminx mẫu.
    static var pyraScanResult: ScanResult { PyraClusterer.cluster(samples36) }

    /// Như `pyraScanResult` nhưng một ô bị đọc sai (route `reviewPyra`).
    static var pyraScanResultWithMistake: ScanResult {
        let r = pyraScanResult
        var f = r.facelets.pyra!
        let i = (0..<36).first { f.stickers[$0] != f.stickers[0] }!
        f.stickers[i] = f.stickers[0]
        var conf = r.confidence
        conf[i] = 1
        return ScanResult(facelets: .pyra(f), palette: r.palette, confidence: conf, ambiguousCenters: nil)
    }

    private static func samples(for face: PuzzleFace) -> [CubeRGB] {
        switch face {
        case .cube: return samples54
        case .pyra: return samples36
        }
    }

    /// Lưới 9 mẫu của một mặt: RGB chuẩn × 0,88 (phơi sáng) + lệch nhỏ tất định theo ô.
    static func grid(_ face: CubeFace) -> [CubeRGB] {
        (0..<9).map { i in
            let c = CubePalette.manualDefault.rgb(state.color(face, i))
            let j = Double((i * 7 + face.rawValue * 3) % 5) * 0.006
            return CubeRGB(r: min(c.r * 0.88 + j, 1), g: min(c.g * 0.88 + j, 1), b: min(c.b * 0.88 + j, 1))
        }
    }

    /// 54 mẫu theo thứ tự Kociemba.
    static var samples54: [CubeRGB] { CubeFace.allCases.flatMap { grid($0) } }

    /// Ảnh camera thấy ở một bước quét (thứ tự đọc ảnh).
    static func image(_ step: ScanStep) -> [CubeRGB] {
        let s = samples(for: step.face)
        return step.image.map { s[$0] }
    }

    /// Trạng thái dựng sẵn của màn quét để chụp ảnh UI.
    enum Preset { case midScan, turning }

    /// Đặt bởi `AppPreview` (route `scan` / `scanTurn`).
    static var preset: Preset?

    /// Route `scanCarbon`: nguồn giả phát ô kiểu carbon (lõi xám vân carbon, màu ở viền).
    static var carbon = false
    static let carbonCore = CubeRGB(r: 0.33, g: 0.33, b: 0.36)

    /// Hai mẫu một ô của nguồn giả.
    static func cell(_ c: CubeRGB) -> ScanCellSample {
        ScanCellSample(center: carbon ? carbonCore : c, rim: c)
    }

    /// Kết quả quét của trạng thái mẫu, kiểu carbon (route `guideCarbon`).
    static var carbonScanResult: ScanResult {
        var r = scanResult
        r.style = .carbon
        return r
    }

    /// Ảnh camera khi quét kiểm tra mặt `face` trong màn giải (cùng phép chiếu với `GuideCheckFlow`).
    static func checkImage(_ face: PuzzleFace) -> [CubeRGB] {
        let s = samples(for: face)
        return GuideCheckFlow.imageIndices(face).map { s[$0] }
    }

    /// Đã chụp 2 mặt, đang nhận màu mặt 3 (`midScan`) / đã chụp 3 mặt, đang chờ xoay (`turning`).
    @MainActor
    static func apply(to m: ScanCaptureModel, camera: ScanCamera) {
        guard let preset, m.capturedCount == 0 else { return }
        let k = preset == .midScan ? 2 : 3
        let k2 = min(k, m.steps.count - 1)
        for st in m.steps.prefix(k2) {
            for _ in 0..<3 { m.observe(cells: image(st).map(cell)) }
            m.capture()
        }
        camera.freezeSeed(image(m.steps[min(2, m.steps.count - 1)]))
        m.observe(cells: image(m.steps[min(2, m.steps.count - 1)]).map(cell))
    }

    /// Kết quả quét đầy đủ của trạng thái mẫu (route `review`).
    static var scanResult: ScanResult { ScanClusterer.cluster(samples54, n: 3) }

    /// Như `scanResult` nhưng một ô bị đọc sai màu (route `review` có thông báo lỗi để chụp).
    static var scanResultWithMistake: ScanResult {
        let r = scanResult
        var f = r.facelets.cube!
        let i = (0..<54).first { $0 % 9 != 4 && f.stickers[$0] != f.stickers[CubeFace.u.rawValue * 9 + 4] }!
        f.stickers[i] = f.center(.u)
        var conf = r.confidence
        conf[i] = 1
        return ScanResult(facelets: .cube(f), palette: r.palette, confidence: conf, ambiguousCenters: nil)
    }
}
#endif
