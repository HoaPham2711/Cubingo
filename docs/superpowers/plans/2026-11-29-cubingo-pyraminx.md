# Pyraminx + kiểu màu carbon — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or
> superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
> Trong repo này: chạy qua `/factory` (ledger + verifier theo task) là cách tương đương subagent-driven.

**Goal:** Luồng Cubingo chung cho mọi loại khối; quét được khối kiểu carbon (ô đen, viền màu); Pyraminx dùng được trọn
vẹn (quét → kiểm → Just solve it / Teach me 4 chặng → khối 3D tứ diện → xong).

**Architecture:** Kiểu tổng (sum type) `PuzzleState`/`PuzzleMove`/`PuzzleFace` bọc kiểu riêng từng loại (`CubeFacelets`
giữ nguyên + `PyraFacelets` mới); mọi màn/phiên/khối 3D nhận kiểu tổng, rẽ theo `PuzzleKind` ở chỗ thật sự khác nhau.
Khối 3D vẽ từ `Puzzle3DGeometry` (miếng ở vị trí gốc, tô màu theo trạng thái — đúng cách `Cube3DView` đang làm). Hai PR:
PR 1 = Task 1–6 (lưới hồi quy, làm chung, carbon), PR 2 = Task 7–14 (Pyraminx).

**Tech Stack:** Swift 6 / SwiftUI / RealityKit, XCTest, XcodeGen, `tools/dev/run_tests.py`, `tools/dev/ui_shots.py`.

**Spec:** `docs/superpowers/specs/2026-11-29-cubingo-pyraminx-design.md` (+ spec gốc `2026-11-27-cubingo-design.md`).

## Global Constraints

- Mọi kiểu mới nằm trong `AppHost/AppHost/Features/<Tên>/`, tiền tố = tên thư mục: `Puzzle…` (khuôn chung, thư mục
  `Puzzle/`), `Pyra…` (Pyraminx, thư mục `Pyra/`). Test ở `AppHost/AppHostTests/<Tên>/`. Thêm/xoá file ⇒ `cd AppHost &&
  xcodegen generate`.
- 3×3 không đổi hành vi: lưới vàng Task 1 xanh từng ký tự sau MỌI task của PR 1 và PR 2.
- Chuỗi UI tiếng Anh, qua biến `String` ⇒ `String(localized:)`; chữ nhắc màu là chuỗi có tham số từ `CubePalette`
  (không giả định bảng màu chuẩn). `python3 tools/i18n/lint_localizable.py` sạch.
- `scaledFont`, `.alert` cho xác nhận, bố cục theo size class; ảnh iPhone dọc + iPad ngang mọi màn đổi.
- Mỗi chồng điều hướng chỉ một `RealityView` (`FlowRoute.hasRealityView` giữ nguyên).
- Không `public`, không `@EnvironmentObject` cho đối tượng nghiệp vụ; seed preview tên `…PreviewSeed`, trong
  `#if targetEnvironment(simulator)`; `#if INTERNAL` chỉ ở `AppInternalEntry.swift`.
- Test ở Debug `-O0`; một class > 2 s cần lý do ghi ở đầu class (như `SolverQuickTests`). Test bất biến mới qua
  "phá code → đỏ" bằng `tools/factory/mutate.py`.
- Pyraminx: tối đa 11 bước to + 4 bước đỉnh cho Just solve it; Teach me đúng 4 chặng (Tips, Centers, First layer,
  Last layer); quét 4 lần bấm.
- Kiểu carbon tự nhận theo CẢ lần quét; không công tắc, không hỏi user.
- Không thêm event analytics (spec 5.6 đã sửa: app chưa có event ngoài tên màn); tên màn giữ nguyên.

## Review Focus

1. **Khối 3×3 thường có ô tối (xanh dương đậm, đỏ đậm) dưới đèn yếu** — không được nhận nhầm là carbon. Test ở Task 5:
   `testKhoiThuongToiKhongPhaiCarbon` (fixture 3×3 hiện có, giảm sáng 40 %).
2. **Khối carbon chụp nghiêng/xa làm dải viền lẫn khe tối giữa miếng** — vẫn ra đúng màu viền. Test ở Task 5:
   `testVienCarbonLanKheToi` (vòng viền có 40 % pixel đen).
3. **Pyraminx quét lệch hướng mặt đáy (120°)** — tự sửa khi đúng một hướng hợp lệ, không hỏi. Test ở Task 10:
   `testSuaHuongMatDay`.
4. **Bấm ✓ hai lần trên cùng một mặt Pyraminx** (không có tâm cố định để so) — bị từ chối là mặt trùng. Test ở Task 10:
   `testMatTrungBiTuChoi` (cùng mặt, lưới xoay 120°).
5. **Next/Back nhanh trên khối 3D Pyraminx** khi bước đang quay — khối dừng đúng trạng thái cuối. Test ở Task 11:
   `testBamNhanhKhongLechTrangThai` (như test tương ứng của 3×3).

---

# PR 1 — Làm chung + carbon

### Task 1: Lưới hồi quy vàng 3×3

**Files:**
- Create: `AppHost/AppHostTests/Puzzle/PuzzleGoldenTests.swift`, `AppHost/AppHostTests/Puzzle/PuzzleGoldenData.swift`

**Interfaces:**
- Produces: `PuzzleGolden.digest(_ s: String) -> UInt64` (FNV-1a 64) và các test vàng dùng lại ở mọi task sau.

- [ ] **Step 1: Viết test ghi/đối chiếu.** Ba test, mỗi test dựng chuỗi mô tả cho từng seed rồi so digest với mảng trong
  `PuzzleGoldenData` (mảng rỗng ⇒ test FAIL và in ra literal Swift của mảng để dán vào — chế độ ghi):
  - `testTeachMeVang`: `CubeRandom(seed: 2029)`, 200 trạng thái; mô tả = với mỗi chặng `kind.rawValue` + mỗi bước
    `move.notation` + `String(describing: reason)` + `algorithm`.
  - `testJustSolveVang`: `CubeRandom(seed: 2030)`, 20 trạng thái; mô tả = notation lời giải `SolverQuick` (bảng
    `solverTestTables`). Ghi lý do > 2 s ở đầu class.
  - `testQuetVang`: mọi fixture trong `ScanFixtures` → `ScanClusterer.cluster` → mô tả = nhãn 54 ô + confidence làm tròn
    0,01 + palette RGB làm tròn 0,001 + kết quả `ScanReviewModel(scan:).validate()`.
- [ ] **Step 2:** `tools/dev/run_tests.py PuzzleGoldenTests` ⇒ FAIL, in literal. Dán vào `PuzzleGoldenData.swift`.
- [ ] **Step 3:** Chạy lại ⇒ PASS. Phá thử: `mutate.py` đổi một hằng trong `SolverBeginnerF2L` ⇒ `testTeachMeVang` đỏ.
- [ ] **Step 4: Commit** `test: lưới vàng 3×3 trước khi làm chung`.

### Task 2: Kiểu chung `Puzzle…` + bộ giải/phiên chỉ bước theo kiểu chung

**Files:**
- Create: `Features/Puzzle/PuzzleKind.swift`, `PuzzleState.swift`, `PuzzleMove.swift`, `PuzzleFace.swift`,
  `Features/Puzzle/README.md`
- Modify: `Solver/SolverStage.swift`, `Solver/SolverBeginner*.swift` (chỉ chỗ dựng `SolverStage`), `Guide/GuideSession.swift`,
  `Guide/GuideCheck.swift`, `Guide/GuideText.swift`, `Cube3D/Cube3DView.swift` (`Cube3DAnimation` → `PuzzleAnimation`)
- Test: `AppHostTests/Puzzle/PuzzleStateTests.swift`; sửa kiểu ở `GuideSessionTests`, `SolverBeginnerTests`, `GuideTextTests`

**Interfaces (Produces):**
```swift
enum PuzzleKind: String, CaseIterable, Hashable { case cube3 }          // Task 7 thêm .pyraminx
enum PuzzleState: Hashable { case cube(CubeFacelets) }                   // Task 7 thêm .pyra(PyraFacelets)
  var kind: PuzzleKind; var stickers: [CubeColor]; var isSolved: Bool
  func applying(_ m: PuzzleMove) -> PuzzleState; func applying(_ ms: [PuzzleMove]) -> PuzzleState
  var cube: CubeFacelets? { get }                                        // nil với loại khác
enum PuzzleMove: Hashable { case cube(CubeMove) }                        // Task 7 thêm .pyra(PyraMove)
  var inverse: PuzzleMove; var notation: String; var isRotation: Bool; var cube: CubeMove? { get }
enum PuzzleFace: Hashable { case cube(CubeFace) }                        // Task 7 thêm .pyra(PyraFace)
enum PuzzleHold: Equatable { case cube(top: CubeColor, front: CubeColor) } // Task 13 thêm .pyra(bottom:front:)
struct PuzzleAnimation: Equatable { let move: PuzzleMove; let reverse: Bool; let token: Int }
```
- `SolverStep.move: PuzzleMove`; `SolverStage.start: PuzzleState`; `SolverStageBuilder` GIỮ `CubeFacelets` bên trong,
  chỉ bọc khi xuất `stage`. `SolverReason.hold` giữ nguyên tên/ý nghĩa (3×3).
- `GuideSession`: `state: PuzzleState`, `animation: PuzzleAnimation?`, `hold: PuzzleHold` (3×3 = `SolverHold.hold`).
- `GuideCheckSpec.face: PuzzleFace`; thêm `rotations: Int` (3×3: `anyRotation ? 4 : 1`) thay `anyRotation`; `matches`
  nhận `expected: PuzzleState`. Hàm xoay lưới lấy từ `PuzzleKind` (`func rotateGrid(_ g: [CubeColor]) -> [CubeColor]`).
- `GuideText.sentence(_ m: PuzzleMove)` (3×3 nhánh cũ), `GuideText.hold(_ h: PuzzleHold, palette:)`.

- [ ] **Step 1:** Test `PuzzleStateTests`: `testBocKhongDoiNghia` — với 50 dãy bước ngẫu nhiên seed 7,
  `PuzzleState.cube(f).applying(ms.map(PuzzleMove.cube)).cube == f.applying(ms)`; `isSolved`, `inverse`, `notation`
  trùng `CubeMove`.
- [ ] **Step 2:** Chạy ⇒ không biên dịch. Tạo các file `Puzzle/`, `xcodegen generate`.
- [ ] **Step 3:** Chuyển `SolverStage/Step`, `GuideSession`, `GuideCheck`, `GuideText`, `Cube3DAnimation` sang kiểu chung;
  cửa vào/ra (`FlowModel`, view) bọc/mở tạm bằng `.cube(...)`/`.cube` để vẫn biên dịch (Task 3 làm sạch).
- [ ] **Step 4:** `tools/dev/run_tests.py PuzzleStateTests PuzzleGoldenTests GuideSessionTests SolverBeginnerTests GuideTextTests GuideCheckFlowTests` ⇒ PASS.
- [ ] **Step 5: Commit** `refactor(puzzle): kiểu chung cho trạng thái, bước, chặng, phiên chỉ bước`.

### Task 3: Luồng và quét theo kiểu chung

**Files:**
- Modify: `Flow/FlowModel.swift`, `Flow/FlowRoute.swift`, `Flow/FlowModeView.swift`, `Scan/ScanClusterer.swift`
  (`ScanResult`), `Scan/ScanProtocol.swift`, `Scan/ScanOrientation.swift`, `Scan/ScanCaptureModel.swift`,
  `Scan/ScanReviewModel.swift`, `Scan/ScanReviewView.swift`, `Scan/ScanNetView.swift`, `Scan/ScanView.swift`,
  `Scan/ScanPreviewSeed.swift`, `Guide/GuideCheckFlow.swift`, `Guide/GuidePreviewSeed.swift`, `Guide/GuideView.swift`,
  `Guide/GuideDoneView.swift`, `AppPreview.swift`
- Create: `Features/Puzzle/PuzzleValidation.swift` (rẽ theo kind; 3×3 = `CubeValidation`)
- Test: sửa kiểu ở `FlowModelTests`, `FlowEndToEndTests`, `ReviewFixTests`, các test trong `AppHostTests/Scan/`

**Interfaces (Produces):**
- `FlowPuzzle.kind: PuzzleKind?` (`cube3 → .cube3`, còn lại `nil`); `isAvailable == (kind != nil)`.
- `FlowModel`: `puzzle: FlowPuzzle?`, `state: PuzzleState?` (đổi tên từ `cube`), `palette`, `style: ScanStyle`
  (Task 5 điền; tạm `.solid`).
- `ScanResult.facelets: PuzzleState`; `ScanStep.face: PuzzleFace`; `ScanProtocol.steps(for: PuzzleKind) -> [ScanStep]`;
  `ScanProtocol.assemble(_ images: [[CubeRGB]], kind:) -> [CubeRGB]`; `ScanClusterer.cluster(_ samples:, kind:)`.
- `ScanCaptureModel(kind: PuzzleKind)`; quy tắc mặt trùng/đã xoay qua
  `ScanFaceRules.isSameFace(_ a: [CubeRGB], _ b: [CubeRGB], kind:) -> Bool` (3×3: ΔE tâm ô 4 < 10 — đúng hành vi cũ).
- `ScanReviewModel`: số ô và ô cố định theo `kind` (`PuzzleKind.faceletCount`, `PuzzleKind.isFixed(_ i: Int)`);
  `validate()` gọi `PuzzleValidation.firstIssue(_:confidence:)` và `PuzzleValidation.repairScanOrientation(_:)` (3×3 =
  `CubeValidation`). `ScanReviewOutcome.ok/autoFixed` mang `PuzzleState`.

- [ ] **Step 1:** Chuyển kiểu; bỏ hết chỗ bọc/mở tạm của Task 2 ở Flow/Scan/Guide.
- [ ] **Step 2:** `tools/dev/run_tests.py --full` ⇒ PASS (L1 leo thang vì đổi nhiều file); `PuzzleGoldenTests` xanh.
- [ ] **Step 3: Commit** `refactor(flow,scan): luồng và quét theo PuzzleState`.

### Task 4: Khối 3D từ hình học chung

**Files:**
- Create: `Features/Puzzle/Puzzle3DGeometry.swift`
- Modify: `Cube3D/Cube3DView.swift` (controller dựng từ geometry), `Cube3D/Cube3DArrow.swift`, `Cube3D/Cube3DIsoView.swift`
  (nhận `PuzzleState`; nhánh 3×3 giữ code vẽ), `Cube3D/README.md`
- Test: `AppHostTests/Puzzle/Puzzle3DGeometryTests.swift`; sửa kiểu ở `Cube3DSceneTests`

**Interfaces (Produces):**
```swift
struct Puzzle3DSticker { let facelet: Int; let shape: Puzzle3DShape; let center: SIMD3<Float>; let normal: SIMD3<Float> }
enum Puzzle3DShape { case roundedSquare(side: Float, corner: Float); case triangle([SIMD3<Float>]) } // điểm trong khung miếng
enum Puzzle3DBody { case roundedBox(size: Float, corner: Float); case convex([[SIMD3<Float>]]) }    // convex = các mặt đa giác
struct Puzzle3DPiece { let id: Int; let home: SIMD3<Float>; let body: Puzzle3DBody; let stickers: [Puzzle3DSticker] }
struct Puzzle3DGeometry {
  let pieces: [Puzzle3DPiece]; let faceFrames: [PuzzleFace: [SIMD3<Float>]]; let radius: Float
  func members(_ m: PuzzleMove) -> [Int]                        // id miếng quay
  func axisAngle(_ m: PuzzleMove) -> (axis: SIMD3<Float>, radians: Float)
  func quarterSteps(_ m: PuzzleMove) -> [PuzzleMove]            // 3×3: kép = 2 nấc; Pyraminx: [m]
  static func of(_ kind: PuzzleKind) -> Puzzle3DGeometry
}
```
- 3×3: dựng từ `Cube3DScene(.solved(n: 3))` — `home` = position/2, body `.roundedBox(0.95, 0.12)`, sticker
  `.roundedSquare(0.8, 0.1)` đặt ở `normal * 0.48`, `members` = `Cube3DScene.members`, `axisAngle` = `Cube3DScene.axisAngle`,
  `radius` 2,8 (hằng camera hiện có). Mọi hằng hiện có giữ đúng số.
- Controller: màu sticker = `palette.rgb(state.stickers[sticker.facelet])` (miếng luôn ở vị trí gốc khi đứng yên — như
  hiện nay `show(Cube3DScene(start))`); hoạt ảnh: id miếng lấy MỘT lần, quay lần lượt `quarterSteps`, xong ⇒ `show(state)`.
  `Cube3DScene` giữ lại làm mô hình kiểm của 3×3.

- [ ] **Step 1:** Test `Puzzle3DGeometryTests.testCube3TrungCanhCu`: với mọi `CubeMove.faceMoves + rotations`, tập
  `members` (theo vị trí gốc) và `axisAngle` trùng `Cube3DScene`; mỗi facelet 0…53 xuất hiện đúng một sticker.
- [ ] **Step 2:** Implement, `xcodegen generate`, chạy `Puzzle3DGeometryTests Cube3DSceneTests Cube3DArrowTests` ⇒ PASS.
- [ ] **Step 3:** Ảnh `ui_shots.py` route `mode`, `guide`, `scan` iPhone + iPad; so bằng mắt với ảnh chụp ở `develop`
  (chụp trước khi sửa, lưu ngoài repo) — giống hệt.
- [ ] **Step 4: Commit** `refactor(cube3d): khối 3D dựng từ Puzzle3DGeometry`.

### Task 5: Quét kiểu carbon (mọi loại khối)

**Files:**
- Create: `Features/Scan/ScanCellLayout.swift`, `Features/Scan/ScanStyle.swift`, `AppHostTests/Scan/ScanCarbonFixtures.swift`,
  `AppHostTests/Scan/ScanStyleTests.swift`
- Modify: `Scan/ScanSampler.swift`, `Scan/ScanCamera.swift`, `Scan/ScanCameraPanel.swift` (`ScanFrameOverlay` vẽ từ
  layout), `Scan/ScanCaptureModel.swift`, `Scan/ScanClusterer.swift` (`ScanResult.style`), `Flow/FlowModel.swift`

**Interfaces (Produces):**
```swift
struct ScanCellLayout { let cells: [[CGPoint]]                  // đa giác mỗi ô, toạ độ 0…1 trong khung, thứ tự ảnh
  static func of(_ kind: PuzzleKind) -> ScanCellLayout }       // 3×3: 9 ô vuông, đúng cellRects hiện tại
struct ScanCellSample: Equatable { let center: CubeRGB; let rim: CubeRGB }
enum ScanStyle: String, Equatable { case solid, carbon
  static func detect(_ cells: [ScanCellSample]) -> ScanStyle
  func color(_ s: ScanCellSample) -> CubeRGB }                  // solid → center, carbon → rim
ScanSampler.sample(_ buffer: CVPixelBuffer, layout: ScanCellLayout) -> [ScanCellSample]
ScanResult.style: ScanStyle                                     // mặc định .solid
```
- Vùng giữa = đa giác ô thu 0,4 quanh trọng tâm (đúng `sampleFraction` cũ với ô vuông). Dải viền = giữa đa giác thu 0,85
  và 0,6. Cả hai qua `robustColor` (giữ nguyên dải 0,45…0,92).
- Một ô "trông carbon" khi L*(center) < 30, C*(center) < 15 và L*(rim) − L*(center) > 25. `detect` ⇒ `.carbon` khi
  ≥ 2/3 số ô trông carbon. Ngưỡng chốt bằng fixture; đổi ngưỡng ⇒ ghi lý do trong comment.
- `ScanCaptureModel` giữ `[[ScanCellSample]]`; màu sống và ảnh dùng `ScanStyle.detect` của khung hiện tại; `finish` quyết
  kiểu theo TẤT CẢ ô của mọi ảnh rồi lấy màu theo kiểu đó trước khi gom màu. `FlowModel.style` = `scan.style`.
- Fixture carbon: crop nhỏ (≤ 24×24 px mỗi ô, mảng `[(Int, Int, Int)]` trong Swift) lấy từ
  `docs/superpowers/specs/assets/2026-11-29-pyraminx/carbon-face-*.jpg` — một ô mỗi màu (xanh lá, vàng, đỏ, xanh dương)
  + một ô nền carbon vân sáng nhất. Fixture 3×3 carbon dựng tay: lõi đen vân + viền trắng/cam/xanh lá/đỏ/xanh dương/vàng.

- [ ] **Step 1:** Test `ScanStyleTests`: `testNhanCarbonTuAnhUser` (4 màu ảnh user ⇒ `.carbon`, màu ra gần viền ΔE < 10),
  `testKhoiThuongKhongDoi` (mọi fixture 3×3 hiện có ⇒ `.solid`, màu == kết quả cũ), `testKhoiThuongToiKhongPhaiCarbon`,
  `testVienCarbonLanKheToi`, `testCarbon3x3VienTrang` (viền trắng vẫn `.carbon`), `testLayoutVuongTrungCellRectsCu`.
- [ ] **Step 2:** Chạy ⇒ FAIL. Implement. Chạy `ScanStyleTests ScanSamplerTests ScanCaptureModelTests PuzzleGoldenTests` ⇒
  PASS. Phá ngưỡng bằng `mutate.py` ⇒ `testNhanCarbonTuAnhUser` hoặc `testKhoiThuongToiKhongPhaiCarbon` đỏ.
- [ ] **Step 3: Commit** `feat(scan): tự nhận kiểu carbon, lấy màu ở viền ô`.

### Task 6: Vẽ carbon trên khối 3D + cổng PR 1

**Files:**
- Modify: `Cube3D/Cube3DView.swift` (tham số `style: ScanStyle = .solid`), `Cube3D/Cube3DIsoView.swift`, mọi nơi dựng
  `Cube3DView`/`Cube3DIsoView` (truyền `flow.style`), `Scan/ScanPreviewSeed.swift`, `AppPreview.swift`,
  `Features/Scan/README.md`, `Features/Guide/README.md`
- Test: `AppHostTests/Cube3D/Cube3DCarbonTests.swift`

**Interfaces:**
- Carbon: mỗi sticker = hình màu (viền) + hình đen `UIColor(white: 0.06)` thu 0,72 quanh tâm, nổi 0,004 phía ngoài; iso
  view vẽ tương tự. `displayedStickerRGB` vẫn trả màu viền (test cũ không đổi).
- Route preview mới: `scanCarbon`, `guideCarbon` (3×3, kiểu carbon) — README dòng tương ứng.

- [ ] **Step 1:** Test `testCarbonCoLopDen` (controller ở `.carbon` tạo đúng 54 entity lõi đen; `.solid` ⇒ 0).
- [ ] **Step 2:** Implement, chạy L1 ⇒ PASS.
- [ ] **Step 3: Cổng L2:** `tools/dev/run_tests.py --full` PASS; `lint_localizable.py` sạch; ảnh iPhone dọc + iPad ngang
  route `home mode guide scan review scanCarbon guideCarbon` — xem từng ảnh; 3×3 thường giống `develop`.
- [ ] **Step 4:** Workflow `factory-review` (L3) trên nhánh; sửa phát hiện; mở PR 1 vào `develop` (push/merge = cổng user).
- [ ] **Step 5: Commit** `feat(cube3d): vẽ kiểu carbon; route preview carbon`.

---

# PR 2 — Pyraminx

Hình học chốt cho mọi task dưới (đơn vị: bán kính ngoại tiếp 3, tâm ở gốc, x phải, y lên, z về phía camera):
đỉnh `U = (0, 3, 0)`, `L = (−√6, −1, √2)`, `R = (√6, −1, √2)`, `B = (0, −1, −2√2)`. Mặt đặt tên theo đỉnh đối diện:
`f` = (U, L, R), `r` = (U, R, B), `l` = (U, B, L), `d` = (L, R, B); thứ tự raw `f r l d` = 0…3; facelet = `face * 9 + cell`.
Ô mỗi mặt nhìn từ ngoài, đỉnh "apex" ở trên (`f r l`: apex U; `d`: apex B), hai đỉnh đáy BL/BR chọn sao cho
`cross(BL − apex, BR − apex) · normal > 0`. Ô: hàng 0 `[0]`; hàng 1 `[1 ▲, 2 ▼, 3 ▲]`; hàng 2 `[4 ▲, 5 ▼, 6 ▲, 7 ▼, 8 ▲]`.
Miếng: đỉnh nhỏ = ô `0, 4, 8`; tâm trục = ô `2, 5, 7` (▼ kề đỉnh); cạnh = ô `1, 3, 6`. Lớp theo đỉnh V với
`t = dot(p, V/3)`: đỉnh nhỏ `t > 5/3`, hai tầng (bước to) `t > 1/3`. Bước `U L R B u l r b`: chiều kim đồng hồ nhìn đỉnh từ
ngoài = quay `−2π/3` quanh `+V/|V|`; `'` = ngược. Xoay cả khối: `[U] [L] [R] [B]` (quay cả khối quanh trục đỉnh, cùng chiều
với bước cùng tên), `'` = ngược.

### Task 7: Mô hình ô và bước Pyraminx

**Files:**
- Create: `Features/Pyra/PyraFace.swift`, `PyraMove.swift`, `PyraGeometry.swift`, `PyraFacelets.swift`, `Features/Pyra/README.md`
- Modify: `Puzzle/PuzzleKind.swift`, `PuzzleState.swift`, `PuzzleMove.swift`, `PuzzleFace.swift` (thêm case Pyraminx; xử
  lý mọi `switch` — trình biên dịch chỉ chỗ)
- Test: `AppHostTests/Pyra/PyraModelTests.swift`

**Interfaces (Produces):**
```swift
enum PyraFace: Int, CaseIterable { case f, r, l, d }
enum PyraVertex: Int, CaseIterable { case u, l, r, b }   // vị trí U L R B
struct PyraMove: Hashable { enum Kind: Hashable { case big(PyraVertex), tip(PyraVertex), rotation(PyraVertex) }
  let kind: Kind; let turns: Int  /* 1 | 2 (= ') */; var inverse: PyraMove; var notation: String  // "U", "u'", "[R]"
  var isRotation: Bool; static func parse(_ s: String) -> [PyraMove]?
  static let bigMoves: [PyraMove]; static let tipMoves: [PyraMove]; static let rotations: [PyraMove] }
struct PyraGeometry { static let shared: PyraGeometry
  let centroids: [SIMD3<Float>]        // 36, theo thứ tự facelet
  let normals: [PyraFace: SIMD3<Float>]; let vertices: [PyraVertex: SIMD3<Float>]
  func permutation(_ m: PyraMove) -> [Int]    // perm[i] = ô nguồn của ô i, như CubeGeometry
  func cellRotation(_ face: PyraFace) -> [Int] } // xoay lưới mặt 120°
struct PyraFacelets: Hashable { var stickers: [CubeColor]  // 36
  static let solved: PyraFacelets; func applying(_ m: PyraMove) -> PyraFacelets; var isSolved: Bool
  func color(_ f: PyraFace, _ cell: Int) -> CubeColor }
```
- Hoán vị tính từ hình học (quay trọng tâm ô thuộc lớp, ghép trọng tâm gần nhất ≤ 1e-3), không viết bảng tay.

- [ ] **Step 1:** Test: `testBaLanVeChoCu` (mọi bước ×3 = đứng yên), `testNghichDao`, `testDinhNhoChiDoi3O`
  (`u` đổi đúng ô `0` của `f r l`), `testBuocToDoi12O`: `U` đổi chỗ đúng 12 ô (đỉnh nhỏ 3 + tâm trục 3 + 3 cạnh × 2), `testThuTuO` (ô 0/4/8 của mặt `f` nằm gần U/BL/BR), `testParse` (`"U l' [B]"`),
  `testXoayCaKhoiGiuDaGiai`.
- [ ] **Step 2:** Chạy ⇒ FAIL; implement; `xcodegen generate`; chạy `PyraModelTests PuzzleStateTests PuzzleGoldenTests` ⇒ PASS.
- [ ] **Step 3: Commit** `feat(pyra): mô hình ô và bước Pyraminx`.

### Task 8: Miếng, kiểm hợp lệ, sửa hướng quét

**Files:**
- Create: `Features/Pyra/PyraPieces.swift`, `Features/Pyra/PyraValidation.swift`
- Modify: `Puzzle/PuzzleValidation.swift` rẽ sang `PyraValidation`
- Test: `AppHostTests/Pyra/PyraValidationTests.swift`

**Interfaces (Produces):**
```swift
struct PyraPieces: Hashable {
  var ep: [Int]; var eo: [Int]      // 6 cạnh: hoán vị + lật 0/1
  var co: [Int]                     // 4 tâm trục: 0…2
  var to: [Int]                     // 4 đỉnh nhỏ: 0…2
  static let solved: PyraPieces
  init(facelets: PyraFacelets) throws(PyraPieceError)   // màu mặt suy từ tâm trục: mặt đối diện V = màu tâm V thiếu
  func applying(_ m: PyraMove) -> PyraPieces; func facelets(faceColors: [PyraFace: CubeColor]) -> PyraFacelets }
enum PyraPieceError: Error, Equatable { case impossiblePiece([Int]), flippedEdge, swappedPieces }
enum PyraValidation { static func firstIssue(_ f: PyraFacelets, confidence: [Double]?) -> CubeIssue?
  static func repairScanOrientation(_ f: PyraFacelets) -> PyraFacelets? }
```
- Thứ tự kiểm theo spec 5.2: đếm màu (4 màu × 9, `CubeIssue.colorCount`, ô nghi = độ tin cậy thấp nhất, KHÔNG loại ô nào
  là "tâm"), miếng không thể (`impossiblePiece`, gồm đỉnh nhỏ khác bộ màu với tâm trục dưới nó), lật cạnh lẻ
  (`flippedEdge`), hoán vị cạnh lẻ (`swappedPieces`). `twistedCorner` không dùng.
- `repairScanOrientation`: thử 3 hướng lưới (`cellRotation`) của mặt `d`; nhận khi đúng một hướng hợp lệ.

- [ ] **Step 1:** Test: `testTrangThaiNgauNhienHopLe` (1000 dãy ngẫu nhiên seed 31 ⇒ `nil`; `PyraPieces(facelets:)` rồi
  `facelets(faceColors:)` ra lại đúng), `testDemMau`, `testMieangKhongThe`, `testDinhLechBoMau`, `testLatCanh`,
  `testDoiHaiCanh`, `testSuaHuongMatDay` (xoay lưới `d` 120° và 240° ⇒ sửa được), `testKhongSuaKhiMoHo`.
- [ ] **Step 2:** FAIL → implement → PASS. Phá `flippedEdge` bằng `mutate.py` ⇒ đỏ.
- [ ] **Step 3: Commit** `feat(pyra): miếng, kiểm hợp lệ, sửa hướng mặt đáy`.

### Task 9: Just solve it Pyraminx

**Files:**
- Create: `Features/Pyra/PyraSolver.swift`
- Modify: `Flow/FlowModel.swift` (`startGuide(.quick)` rẽ theo `kind`)
- Test: `AppHostTests/Pyra/PyraSolverTests.swift`

**Interfaces (Produces):**
```swift
enum PyraSolver { static func solve(_ p: PyraPieces) -> [PyraMove] }   // bước đỉnh nhỏ trước, rồi bước to
```
- Bước đỉnh: mỗi đỉnh `(co[v] − to[v]) mod 3` ⇒ `v`/`v'`. Phần còn lại: IDA* trên (ep, eo, co) với 8 bước to; heuristic =
  max(bảng cạnh 360×32 = 11 520 ô, bảng tâm 81 ô), dựng một lần lười (`static let`); không bước cùng đỉnh liền nhau.
- `FlowModel`: Pyraminx quick ⇒ chạy trong `Task.detached`, một chặng `SolverStage(kind: .pyraQuick, …)`; lỗi
  `PyraPieces` ⇒ `alert = .solverFailed`.

- [ ] **Step 1:** Test: `testLuonGiaiDuoc` (2000 trạng thái seed 41 ⇒ áp lời giải ⇒ `isSolved`; số bước to ≤ 11, bước đỉnh
  ≤ 4), `testDaGiaiRong`, `testMotBuoc` (mỗi bước to/đỉnh ⇒ đúng nghịch đảo), `testKhongDaiHonDayXao` (200 trạng thái sinh từ dãy ngẫu nhiên
  ≤ 6 bước to: số bước to của lời giải ≤ độ dài dãy). Class < 2 s ở `-O0`.
- [ ] **Step 2:** FAIL → implement → PASS.
- [ ] **Step 3: Commit** `feat(pyra): lời giải ngắn nhất`.

### Task 10: Quét Pyraminx và màn kiểm màu

**Files:**
- Create: `Features/Pyra/PyraScanProtocol.swift`, `Features/Pyra/PyraClusterer.swift`, `Features/Pyra/PyraNetView.swift`
- Modify: `Scan/ScanProtocol.swift`, `Scan/ScanOrientation.swift` (`ScanTurn.leftThird`), `Scan/ScanCellLayout.swift`
  (layout tam giác), `Scan/ScanCaptureModel.swift` (`ScanFaceRules`), `Scan/ScanClusterer.swift` (rẽ kind),
  `Scan/ScanReviewModel.swift`, `Scan/ScanReviewView.swift`, `Scan/ScanView.swift` (`ScanText.turn`), `Scan/ScanPreviewSeed.swift`
- Test: `AppHostTests/Pyra/PyraScanTests.swift`

**Interfaces / quyết định:**
- Bước quét: `f` (`.none`), `r` (`.leftThird` = quay −2π/3 quanh y), `l` (`.leftThird`), `d` (`.tiltAwayFromYou`). Ánh xạ ô
  ảnh → facelet tính từ tư thế như `ScanOrientation.imageIndices` (mặt có pháp tuyến z lớn nhất; xếp hàng theo y, trong
  hàng theo x). Chữ `ScanText.turn(.leftThird)` = "Turn it left" (đúng chữ của `.left`).
- `ScanCellLayout.of(.pyraminx)`: tam giác đều, đáy nằm ngang, cạnh = cạnh khung vuông cũ, căn giữa; 9 ô theo thứ tự ảnh
  (hàng trên → dưới, trái → phải).
- `ScanFaceRules` Pyraminx: cùng mặt ⇔ min qua 3 hướng xoay lưới của ΔE trung bình 9 ô < 10; "đã xoay" ⇔ ≥ 10 trong 3 khung
  liên tiếp (giữ `turnFrames`).
- `PyraClusterer.cluster(_ samples: [CubeRGB]) -> ScanResult` (36 mẫu): mốc khởi tạo = điểm xa nhất (Lab) bắt đầu từ mẫu
  sắc độ cao nhất; 6 vòng Hungarian 36×36 (mỗi nhóm 9) + tính lại trọng tâm; cân trắng chỉ khi có nhóm L* > 50 và C* < 40;
  nhãn nhóm 0…3 xếp theo hue tăng dần (xác định); `ambiguousCenters` = hai nhóm có trọng tâm ΔE < 15.
- `ScanReviewModel` Pyraminx: không ô cố định; nhập tay = 4 chip màu (mặc định green/yellow/red/blue, đổi tên như
  `setCenter`) + 36 ô trống; mơ hồ ⇒ xoá khi người dùng sửa một ô đang mang một trong hai nhãn đó.
- `PyraNetView`: lưới phẳng — `f` ở giữa (apex lên), `l` bên trái, `r` bên phải, `d` phía dưới (lật), cạnh kề đúng như khối;
  chạm ô ⇒ chọn màu như `ScanNetView`.

- [ ] **Step 1:** Test: `testAnhXaOAnh` (4 bước phủ đủ 36 ô, mỗi ô một lần), `testGomMauBaoMau` (mẫu sinh từ trạng thái
  ngẫu nhiên + nhiễu ΔE ≤ 6, bảng màu xanh lá/vàng/đỏ/xanh dương VÀ bảng khác chuẩn tím/cam/trắng/hồng ⇒ đúng nhãn ở
  ≥ 99 % ô), `testMatTrungBiTuChoi`, `testSuaHuongMatDay` (qua `ScanReviewModel.validate` ⇒ `.autoFixed`),
  `testNhapTayPyra`, `testCarbonPyraTuAnhUser` (ô fixture Task 5 ⇒ `.carbon`).
- [ ] **Step 2:** FAIL → implement → PASS; ảnh route `scanPyra`, `scanPyraTurn`, `reviewPyra` (thêm ở Task 14 nếu chưa) để
  xem khung tam giác.
- [ ] **Step 3: Commit** `feat(pyra): quét 4 mặt, gom màu không cần tâm, màn kiểm màu`.

### Task 11: Khối 3D tứ diện

**Files:**
- Create: `Features/Pyra/Pyra3DGeometry.swift`, `Features/Pyra/Pyra3DArrow.swift`, `Features/Pyra/PyraIsoView.swift`
- Modify: `Puzzle/Puzzle3DGeometry.swift` (`of(.pyraminx)`), `Cube3D/Cube3DView.swift` (mũi tên + khung sáng theo kind;
  `Puzzle3DBody.convex` ⇒ `MeshDescriptor`), `Cube3D/Cube3DIsoView.swift` (rẽ sang `PyraIsoView`)
- Test: `AppHostTests/Pyra/Pyra3DGeometryTests.swift`

**Interfaces / quyết định:**
- 14 miếng: thân = ô lồi cắt tứ diện bằng nửa không gian (đỉnh nhỏ: `t_V ≥ 5/3`; tâm trục: `1/3 ≤ t_V ≤ 5/3`, `t_W ≤ 1/3`
  với W ≠ V; cạnh VW: `t_V ≥ 1/3`, `t_W ≥ 1/3`, hai đỉnh còn lại `≤ 1/3`), co 0,96 quanh trọng tâm; lõi bát diện (mọi
  `t ≤ 1/3`) không vẽ. Sticker = tam giác ô co 0,82 quanh trọng tâm, nổi 0,01. Scale cả khối để `radius` ≈ 2,8 như 3×3.
- `axisAngle`: (`V/|V|`, `−2π/3` × hướng); `members`: miếng có trọng tâm thuộc lớp của bước; `quarterSteps(m) = [m]`.
- Góc nhìn chuẩn Pyraminx: yaw −25°, pitch 15° (thấy `f` và `r`); hằng riêng theo kind trong controller.
- `Pyra3DArrow.make(_ m: PyraMove) -> Entity`: cung 100° quanh trục đỉnh, đặt ngay dưới lớp quay, đầu mũi tên theo chiều
  quay; dùng `Cube3DArrow.color`.
- `faceFrames`: tam giác viền mỗi mặt (khung sáng lúc quét).

- [ ] **Step 1:** Test: `testMoiOMotSticker` (36), `testMembersKhopHoanVi` (mỗi bước: tập ô của miếng quay = tập ô
  `permutation` đổi chỗ), `testQuayTrongTamVeO` (quay trọng tâm sticker bằng `axisAngle` rơi đúng trọng tâm ô đích của
  `permutation`), `testBamNhanhKhongLechTrangThai` (controller, Next/Back nhanh ⇒ `displayedFacelets` cuối == state).
- [ ] **Step 2:** FAIL → implement → PASS; ảnh `guidePyra` iPhone + iPad (thêm route ở Task 14 nếu cần), cả solid lẫn
  carbon — so với ảnh user.
- [ ] **Step 3: Commit** `feat(pyra): khối 3D tứ diện, mũi tên, kiểu carbon`.

### Task 12: Teach me 4 chặng

**Files:**
- Create: `Features/Pyra/PyraBeginner.swift`, `Features/Pyra/PyraHold.swift`
- Modify: `Solver/SolverStage.swift` (`SolverStageKind` thêm `pyraTips = 101, pyraCenters, pyraFirstLayer, pyraLastLayer,
  pyraQuick`; chỗ đang dùng `SolverStageKind.allCases` làm danh sách 7 chặng 3×3 đổi sang `SolverStageKind.cube3Stages`;
  `SolverReason` thêm case Pyraminx), `Solver/SolverAlgorithm.swift` (2 công thức Pyraminx), `Flow/FlowModel.swift`
  (`startGuide(.teach)` + `replan` rẽ kind), `Guide/GuideCheck.swift` (spec Pyraminx)
- Test: `AppHostTests/Pyra/PyraBeginnerTests.swift`

**Interfaces / quyết định:**
```swift
enum PyraBeginner { static func solve(_ f: PyraFacelets, base: CubeColor) -> [SolverStage] }  // luôn 4 chặng
enum PyraHold { static func hold(of f: PyraFacelets) -> (bottom: CubeColor, front: CubeColor)
  static func rotations(from f: PyraFacelets, bottom: CubeColor) -> [PyraMove] }
```
- Chặng 1 Tips: bước đỉnh như `PyraSolver`; lý do `.pyraTip(CubeColor, CubeColor, CubeColor)`.
- Chặng 2 Centers: mỗi tâm trục lệch ⇒ một bước to của đỉnh đó (đỉnh nhỏ đi theo nên giữ khớp); lý do
  `.pyraCenter(…)`. Sau chặng: mỗi mặt 3 ô tâm cùng màu.
- Đổi tay cầm trước chặng 3: `PyraHold.rotations` đưa mặt màu `base` xuống dưới (bước xoay cả khối, mang `.hold`).
- Chặng 3 First layer: từng cạnh mặt đáy (3 cạnh có màu `base`), mỗi cạnh tìm IDA* độ sâu ≤ 7 trên 8 bước to với đích "cạnh
  này + cạnh đã đặt + tâm đúng"; lý do `.pyraBottomEdge(CubeColor, CubeColor)`.
- Chặng 4 Last layer: setup `U^k` (k = 0…2) + tối đa 2 công thức có tên: `pyraCycleLeft` = `R U R' U R U R'`,
  `pyraCycleRight` = `R' U' R U' R' U' R`; nếu test vét cạn chỉ ra ca không phủ ⇒ thêm `pyraFlip` = `R' L R L' U L' U' L`
  (kiểm bằng test trước khi giữ); cuối chặng căn `U` cho khối đã giải. Lý do `.pyraLastEdges`.
- `GuideCheck.spec` Pyraminx: chặng 1–2 ⇒ mặt `d`, ô `[0, 2, 4, 5, 7, 8]`; chặng 3 ⇒ `d`, 9 ô; chặng 4 ⇒ `f`, 9 ô; mọi chặng
  `rotations: 3`. `GuideCheckFlow.checkTurn` Pyraminx: `d` ⇒ `.tiltAwayFromYou`, `f` ⇒ `.none`.
- Bảng màu nền: `palette.baseColor` (quy tắc hiện có).

- [ ] **Step 1:** Test: `testMoiChangDatMucTieu` — vét cạn 933 120 trạng thái (bỏ đỉnh) là quá chậm ở `-O0` ⇒ 3000 trạng
  thái seed 53 + MỌI ca tầng cuối cho chặng 4 (liệt kê bằng BFS từ khối đã giải trong không gian "mặt đáy, tâm, đỉnh
  đúng"; số ca ghi thành hằng trong test); sau mỗi chặng
  đúng mục tiêu; tổng bước to ≤ 40; `testBangMauKhacChuan` (tím/cam/trắng/hồng); `testDaGiaiBonChangRong`;
  `testCheckSpecKhopMucTieu` (trạng thái cuối mỗi chặng qua `GuideCheck.matches` với lưới đúng / xoay 120° / sai một ô).
- [ ] **Step 2:** FAIL → implement → PASS. Phá chặng 3 bằng `mutate.py` ⇒ đỏ.
- [ ] **Step 3: Commit** `feat(pyra): Teach me 4 chặng`.

### Task 13: Chữ, tay cầm, bảng ký hiệu Pyraminx

**Files:**
- Modify: `Guide/GuideText.swift`, `Guide/GuideStepCard.swift`, `Guide/GuideHoldChip.swift`, `Guide/GuideNotationSheet.swift`,
  `Guide/GuideStageDoneView.swift`, `Puzzle/PuzzleState.swift` (`PuzzleHold.pyra`), `Guide/GuideSession.swift`
- Test: `AppHostTests/Pyra/PyraTextTests.swift`

**Chữ (tiếng Anh, có tham số màu):**
- Bước: to `U` ⇒ "Turn the top corner clockwise", `U'` ⇒ "…counterclockwise"; `L R B` ⇒ "front-left / front-right / back
  corner"; đỉnh nhỏ `u` ⇒ "Twist the top tip clockwise"; xoay `[L]` ⇒ "Turn the whole puzzle around the front-left corner".
- Tay cầm: "{color} face down, {color} face toward you".
- Chặng: "Tips" / "Line up the tips with their centers"; "Centers" / "Make the {color} centers line up"; "First layer" /
  "Finish the {color} face"; "Last layer" / "Solve the last three edges".
- Lý do: `.pyraTip` "Twist this tip until it matches the {a}, {b} and {c} centers"; `.pyraCenter` "Turn this corner so
  its centers match their faces"; `.pyraBottomEdge` "Bring the {a}–{b} edge down to the {base} face"; `.pyraLastEdges`
  "Cycle the top edges into place".
- Bảng ký hiệu: hình đỉnh + `U L R B`, chữ thường = tip, `'` = ngược, `[X]` = xoay cả khối.

- [ ] **Step 1:** Test: mỗi `PyraMove` có câu; mọi chữ chặng/lý do chứa đúng tên màu từ bảng màu khác chuẩn; không còn chữ
  "cube" ở chữ Pyraminx.
- [ ] **Step 2:** FAIL → implement → PASS; `lint_localizable.py` sạch.
- [ ] **Step 3: Commit** `feat(pyra): chữ hướng dẫn, tay cầm, bảng ký hiệu`.

### Task 14: Bật thẻ Pyramid, route preview, cổng cuối

**Files:**
- Modify: `Flow/FlowRoute.swift` (`FlowPuzzle.pyramid.kind = .pyraminx`), `Flow/FlowPickerView.swift` (biểu tượng: tam giác
  9 ô, 4 màu, thân tối — thay `triangle.fill`), `Flow/FlowModeView.swift` (ước lượng theo kind), `Guide/GuideDoneView.swift`,
  `AppPreview.swift`, `Guide/GuidePreviewSeed.swift`, `Scan/ScanPreviewSeed.swift`, README của `Flow/ Scan/ Guide/ Pyra/`,
  `docs/ROADMAP.md`
- Create: `docs/superpowers/plans/2026-11-29-cubingo-pyraminx-device-checklist.md`
- Test: `AppHostTests/Flow/FlowPyraEndToEndTests.swift`, `SmokeTests.swift` (route mới)

**Route preview mới:** `scanPyra`, `scanPyraTurn`, `reviewPyra` (có lỗi đếm màu), `modePyra`, `guidePyra` (Just solve),
`guidePyraTeach` (chặng 2), `guidePyraCarbon`, `donePyra`.

- [ ] **Step 1:** Test `FlowPyraEndToEndTests`: chọn Pyramid → `didScan` (mẫu từ trạng thái seed) → `.mode` → `startGuide`
  cả hai chế độ → bấm Next tới hết → `.done`, `state.isSolved`; quét kiểm tra lệch ⇒ `replan` giữ màu nền.
- [ ] **Step 2:** FAIL → implement → PASS.
- [ ] **Step 3: Cổng L2:** `tools/dev/run_tests.py --full` PASS, `PuzzleGoldenTests` xanh, `lint_localizable.py` sạch; ảnh
  iPhone dọc + iPad ngang mọi route mới + `home`, xem từng ảnh; `--content-size accessibility-extra-large` cho `home`,
  `guidePyra`.
- [ ] **Step 4:** ROADMAP (≤ 12 dòng) + checklist device (quét khối carbon thật ở ≥ 2 điều kiện sáng; giải xong bằng cả hai
  chế độ; 3×3 thường vẫn quét/giải như trước; ghi rõ "3×3 carbon chưa thử khối thật").
- [ ] **Step 5:** `factory-review` (L3), sửa phát hiện, mở PR 2 (push/merge = cổng user).
- [ ] **Step 6: Commit** `feat(flow): bật Pyraminx; route preview; ROADMAP`.
