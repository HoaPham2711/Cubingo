import simd

/// Hình một sticker, trong khung của miếng (gốc = tâm miếng ở vị trí gốc).
enum Puzzle3DShape: Equatable {
    /// Hộp mỏng vuông bo góc, đặt ở `normal * offset`, mặt quay theo `normal` (3×3).
    case roundedSquare(side: Float, corner: Float, offset: Float)
    /// Tam giác phẳng (toạ độ trong khung miếng), nổi theo `normal`.
    case triangle([SIMD3<Float>])
}

/// Thân miếng.
enum Puzzle3DBody: Equatable {
    case roundedBox(size: Float, corner: Float)
    /// Đa diện lồi: các mặt đa giác (đỉnh theo chiều ngược kim đồng hồ nhìn từ ngoài), toạ độ trong khung miếng.
    case convex([[SIMD3<Float>]])
}

struct Puzzle3DSticker: Equatable {
    /// Ô (facelet) mà sticker này hiện khi miếng ở vị trí gốc.
    let facelet: Int
    let normal: SIMD3<Float>
    let shape: Puzzle3DShape
}

struct Puzzle3DPiece: Equatable {
    let id: Int
    let home: SIMD3<Float>
    let body: Puzzle3DBody
    let stickers: [Puzzle3DSticker]
}

/// Hình học khối 3D của một loại khối. Miếng LUÔN đứng ở vị trí gốc khi không quay; màu sticker lấy từ trạng thái
/// (`state.stickers[sticker.facelet]`) — quay xong thì dựng lại ở gốc với trạng thái mới.
struct Puzzle3DGeometry {
    let kind: PuzzleKind
    let pieces: [Puzzle3DPiece]
    private let membersOf: (PuzzleMove) -> [Int]
    private let axisAngleOf: (PuzzleMove) -> (axis: SIMD3<Float>, radians: Float)
    private let quarterOf: (PuzzleMove) -> [PuzzleMove]

    init(kind: PuzzleKind, pieces: [Puzzle3DPiece], membersOf: @escaping (PuzzleMove) -> [Int],
         axisAngleOf: @escaping (PuzzleMove) -> (axis: SIMD3<Float>, radians: Float),
         quarterOf: @escaping (PuzzleMove) -> [PuzzleMove]) {
        self.kind = kind
        self.pieces = pieces
        self.membersOf = membersOf
        self.axisAngleOf = axisAngleOf
        self.quarterOf = quarterOf
    }

    /// Id các miếng quay theo bước.
    func members(_ m: PuzzleMove) -> [Int] { membersOf(m) }
    /// Trục + góc của cả bước (quy tắc bàn tay phải).
    func axisAngle(_ m: PuzzleMove) -> (axis: SIMD3<Float>, radians: Float) { axisAngleOf(m) }
    /// Các nấc phát hoạt ảnh (3×3: bước kép = hai nấc).
    func quarterSteps(_ m: PuzzleMove) -> [PuzzleMove] { quarterOf(m) }

    static func of(_ kind: PuzzleKind) -> Puzzle3DGeometry {
        switch kind {
        case .cube3: return cube3
        case .pyraminx: return Pyra3DGeometry.geometry
        }
    }

    private static let cube3: Puzzle3DGeometry = {
        let scene = Cube3DScene(.solved(n: 3))
        let pieces = scene.cubies.map { c in
            Puzzle3DPiece(
                id: c.id,
                home: SIMD3<Float>(Float(c.position.x), Float(c.position.y), Float(c.position.z)) / 2,
                body: .roundedBox(size: 0.95, corner: 0.12),
                stickers: c.stickers.keys.sorted { ($0.x, $0.y, $0.z) < ($1.x, $1.y, $1.z) }.map { n in
                    Puzzle3DSticker(facelet: scene.faceletIndex(cubie: c.id, local: n),
                                    normal: SIMD3<Float>(Float(n.x), Float(n.y), Float(n.z)),
                                    shape: .roundedSquare(side: 0.8, corner: 0.1, offset: 0.48))
                })
        }
        return Puzzle3DGeometry(
            kind: .cube3, pieces: pieces,
            membersOf: { m in scene.members(m.cube!).map { scene.cubies[$0].id } },
            axisAngleOf: { m in Cube3DScene.axisAngle(m.cube!) },
            quarterOf: { m in
                let c = m.cube!
                return c.turns == 2 ? [.cube(CubeMove(c.axis, 1)), .cube(CubeMove(c.axis, 1))] : [m]
            })
    }()
}
