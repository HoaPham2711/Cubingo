import Foundation

/// Kết quả kiểm tra khối ở màn review.
enum ScanReviewOutcome: Equatable {
    case ok(PuzzleState)
    /// Đi từ quét, đếm màu đúng mà còn lỗi, và đúng MỘT cách xoay lại mặt U/D làm khối hợp lệ ⇒ tự sửa, không hỏi.
    case autoFixed(PuzzleState)
    case issue(CubeIssue)
    case incomplete(missing: Int)
    case ambiguousCenters
}

/// Trạng thái màn kiểm tra màu / nhập tay (spec 5.4).
@MainActor
final class ScanReviewModel: ObservableObject {
    @Published private(set) var facelets: [CubeColor?]
    @Published private(set) var palette: CubePalette
    @Published private(set) var issue: CubeIssue?
    @Published private(set) var suspects: Set<Int> = []
    /// Ô bộ giải mẫu đã tự sửa và người dùng chưa chạm (tô cam kể cả khi khối hợp lệ).
    @Published private(set) var autoCorrected: Set<Int> = []
    let isManual: Bool
    let kind: PuzzleKind
    /// Mốc cân trắng của lần quét (nhập tay ⇒ `nil`).
    let whiteReference: CubeRGB?
    private var confidence: [Double]?
    /// Hai tâm quá giống nhau — chặn cho tới khi người dùng chạm sửa một ô của hai mặt đó.
    private var pendingAmbiguous: (CubeFace, CubeFace)?
    /// Pyraminx: hai nhóm màu quá giống nhau — chặn tới khi người dùng sửa một ô đang mang một trong hai nhãn.
    private var pendingAmbiguousColors: (CubeColor, CubeColor)?

    static let defaultManualCenters: [CubeFace: CubeColorName] = [
        .u: .white, .r: .red, .f: .green, .d: .yellow, .l: .orange, .b: .blue,
    ]

    init(scan: ScanResult) {
        kind = scan.facelets.kind
        facelets = scan.facelets.stickers.map { Optional($0) }
        autoCorrected = scan.corrected
        palette = scan.palette
        confidence = scan.confidence
        isManual = false
        whiteReference = scan.whiteReference
        if let (a, b) = scan.ambiguousCenters {
            switch kind {
            case .cube3: pendingAmbiguous = (CubeFace(rawValue: Int(a.raw))!, CubeFace(rawValue: Int(b.raw))!)
            case .pyraminx: pendingAmbiguousColors = (a, b)
            }
        }
    }

    /// Nhập tay: tâm tô sẵn theo `centers`, 48 ô còn trống.
    init(manualCenters: [CubeFace: CubeColorName]) {
        var f = [CubeColor?](repeating: nil, count: 54)
        var colors: [CubeColor: CubeRGB] = [:]
        for face in CubeFace.allCases {
            f[face.rawValue * 9 + 4] = CubeColor(face)
            colors[CubeColor(face)] = (manualCenters[face] ?? .white).standardRGB
        }
        facelets = f
        palette = CubePalette(colors: colors)
        isManual = true
        kind = .cube3
        whiteReference = nil
    }

    /// Nhập tay theo loại khối (3×3: tâm tô sẵn; Pyraminx: 4 màu mặc định, 36 ô trống).
    convenience init(manual kind: PuzzleKind) {
        switch kind {
        case .cube3: self.init(manualCenters: Self.defaultManualCenters)
        case .pyraminx: self.init(manualPyra: Self.defaultPyraColors)
        }
    }

    static let defaultPyraColors: [CubeColorName] = [.green, .yellow, .red, .blue]

    init(manualPyra names: [CubeColorName]) {
        facelets = [CubeColor?](repeating: nil, count: 36)
        palette = CubePalette(colors: Dictionary(uniqueKeysWithValues: names.enumerated().map {
            (CubeColor(raw: UInt8($0.offset)), $0.element.standardRGB)
        }))
        isManual = true
        kind = .pyraminx
        whiteReference = nil
    }

    /// Nhãn màu chọn được ở màn kiểm tra.
    var labels: [CubeColor] { palette.colors.keys.sorted { $0.raw < $1.raw } }

    static func isCenter(_ i: Int) -> Bool { i % 9 == 4 }

    /// Đặt màu một ô (tâm không đổi được ở đây — `setCenter`).
    func set(_ index: Int, to c: CubeColor) {
        guard !kind.isFixed(index) else { return }
        if let (a, b) = pendingAmbiguousColors, [a, b].contains(facelets[index]) || [a, b].contains(c) {
            pendingAmbiguousColors = nil
        }
        facelets[index] = c
        confidence?[index] = 100
        if let (a, b) = pendingAmbiguous, [a.rawValue, b.rawValue].contains(index / 9) { pendingAmbiguous = nil }
        suspects.remove(index)
        autoCorrected.remove(index)
    }

    /// Nhập tay: đổi màu tâm sang tên khác (không đen, không trùng tâm khác).
    func setCenter(_ face: CubeFace, to name: CubeColorName) {
        guard isManual, name != .black else { return }
        let others = CubeFace.allCases.filter { $0 != face }.map { palette.colorName(CubeColor($0)) }
        guard !others.contains(name) else { return }
        var colors = palette.colors
        colors[CubeColor(face)] = name.standardRGB
        palette = CubePalette(colors: colors)
    }

    /// Tên các màu còn chọn được cho tâm của `face` (nhập tay).
    func centerChoices(for face: CubeFace) -> [CubeColorName] {
        let others = CubeFace.allCases.filter { $0 != face }.map { palette.colorName(CubeColor($0)) }
        return CubeColorName.allCases.filter { $0 != .black && !others.contains($0) }
    }

    @discardableResult
    func validate() -> ScanReviewOutcome {
        let missing = facelets.filter { $0 == nil }.count
        if missing > 0 {
            issue = nil
            suspects = []
            return .incomplete(missing: missing)
        }
        if pendingAmbiguous != nil || pendingAmbiguousColors != nil {
            issue = nil
            suspects = []
            return .ambiguousCenters
        }
        let f = PuzzleState.make(kind, stickers: facelets.map { $0! })
        guard let found = PuzzleValidation.firstIssue(f, confidence: confidence) else {
            issue = nil
            suspects = autoCorrected
            return .ok(f)
        }
        if !isManual, !Self.isColorCount(found), let fixed = PuzzleValidation.repairScanOrientation(f) {
            facelets = fixed.stickers.map { Optional($0) }
            issue = nil
            suspects = []
            return .autoFixed(fixed)
        }
        issue = found
        switch found {
        case let .colorCount(_, _, _, _, s): suspects = Set(s)
        case let .impossiblePiece(stickers): suspects = Set(stickers)
        case .twistedCorner, .flippedEdge, .swappedPieces: suspects = []
        }
        return .issue(found)
    }

    private static func isColorCount(_ i: CubeIssue) -> Bool {
        if case .colorCount = i { return true }
        return false
    }
}

/// Chữ thông báo của màn kiểm tra (chép đúng spec 5.4).
enum ScanReviewText {
    /// Pyraminx: "triangle"/"puzzle" thay cho "square"/"cube"; `nil` ⇒ dùng chữ chung.
    private static func pyraMessage(_ o: ScanReviewOutcome, palette: CubePalette, fixed: Int) -> String? {
        switch o {
        case .ok where fixed > 0, .autoFixed where fixed > 0:
            return String(localized: "\(fixed) triangles looked off, so we fixed them. Check the orange ones, then continue.")
        case .incomplete(let missing):
            return String(localized: "\(missing) triangles left to fill.")
        case .ambiguousCenters:
            return String(localized: "Two colors look the same. Tap the triangles to fix them.")
        case .issue(let i):
            switch i {
            case let .colorCount(over, under, overCount, underCount, _):
                let overName = palette.name(over), underName = palette.name(under)
                return String(localized:
                    "You have \(overCount) \(overName) and \(underCount) \(underName). One triangle is probably wrong.")
            case .impossiblePiece:
                return String(localized: "These triangles can't be on the same piece. Check their colors.")
            case .flippedEdge:
                return String(localized:
                    "One edge is flipped — this happens when a puzzle was taken apart and put back. Flip that edge to fix it.")
            case .swappedPieces:
                return String(localized: "Two edges are swapped — this happens when a puzzle was taken apart and put back.")
            case .twistedCorner:
                return nil
            }
        case .ok, .autoFixed:
            return nil
        }
    }

    static func message(_ o: ScanReviewOutcome, palette: CubePalette, kind: PuzzleKind = .cube3, fixed: Int = 0) -> String {
        if kind == .pyraminx, let s = pyraMessage(o, palette: palette, fixed: fixed) { return s }
        switch o {
        case .ok, .autoFixed:
            return String(localized: "Looks right — let's go!")
        case .incomplete(let missing):
            return String(localized: "\(missing) squares left to fill.")
        case .ambiguousCenters:
            return String(localized: "Two centers look the same color. Tap the squares to fix them.")
        case .issue(let i):
            switch i {
            case let .colorCount(over, under, overCount, underCount, _):
                let overName = palette.name(over), underName = palette.name(under)
                return String(localized:
                    "You have \(overCount) \(overName) and \(underCount) \(underName). One square is probably wrong.")
            case .impossiblePiece:
                return String(localized: "These squares can't be on the same piece. Check their colors.")
            case .twistedCorner:
                return String(localized:
                    "One corner is twisted — this happens when a cube was taken apart and put back. Twist that corner to fix it.")
            case .flippedEdge:
                return String(localized:
                    "One edge is flipped — this happens when a cube was taken apart and put back. Flip that edge to fix it.")
            case .swappedPieces:
                return String(localized: "Two pieces are swapped — this happens when a cube was taken apart and put back.")
            }
        }
    }
}
