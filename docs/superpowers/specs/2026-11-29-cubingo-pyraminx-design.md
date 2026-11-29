# Cubingo — Pyraminx (khối tam giác 4 mặt) và kiểu màu carbon

Ngày 2026-11-29 · nhánh `claude/rubik-triangular-4-face-cd1663` · spec gốc `2026-11-27-cubingo-design.md`, màn quét
`2026-11-28-cubingo-scan-redesign-design.md`. Ảnh khối thật của user: `assets/2026-11-29-pyraminx/carbon-face-{1..4}.jpg`.

## 1. Ý định

User đang cầm một Pyraminx kiểu **carbon** (ảnh): thân nhựa màu theo từng ô (xanh lá, vàng, đỏ, xanh dương), giữa mỗi ô
là miếng dán **đen vân carbon** — màu nhận dạng của ô là **viền nhựa** quanh miếng dán, không phải miếng dán. User muốn
**tự giải được khối này bằng app**: quét → app hiểu trạng thái → chỉ từng bước trên khối 3D cho tới khi xong, và **học
cách giải** (Teach me) chứ không chỉ chép lời giải.

Thành công = user quét đúng khối carbon của mình ở lần thử đầu (hoặc sửa vài ô bằng chạm), giải xong khối thật bằng cả
Just solve it lẫn Teach me.

## 2. Mục tiêu / không làm / phản mục tiêu

Mục tiêu
- Thẻ **Pyramid** ở màn chọn khối thành khối dùng được: quét 4 mặt → kiểm màu (sửa bằng chạm) → chọn cách giải →
  Just solve it (lời giải ngắn nhất) hoặc Teach me (4 chặng) → chỉ bước bằng khối 3D tứ diện → màn xong.
- **Kiểu màu carbon tự nhận ra** khi quét, cho MỌI loại khối (Pyraminx và 3×3 carbon): không công tắc, không hỏi user.
- Khối 3D vẽ theo kiểu khối thật: carbon ⇒ ô đen có viền màu; thường ⇒ ô màu đặc như hiện nay.
- Luồng thành **chung cho mọi loại khối** (user chọn cách B): một khuôn "loại khối" mà 3×3 và Pyraminx cùng cắm vào;
  thêm 2×2/4×4 sau này là thêm một loại, không sửa luồng.

Không làm (đợt này)
- 2×2, 4×4, Megaminx; Patterns cho Pyraminx; bấm giờ; chế độ tối.
- Không đổi bất kỳ hành vi nào của 3×3 ngoài việc quét được khối carbon.

Phản mục tiêu (làm được mà vẫn là hỏng)
- 3×3 bị hồi quy (lời giải khác, quét kém hơn trên khối thường, màn hình lệch) sau bước làm chung.
- App giả định bảng màu Pyraminx chuẩn — quy tắc 5.11 của spec gốc áp nguyên: bảng màu lấy từ chính lần quét, chữ nhắc
  màu là chuỗi có tham số.
- Bắt user chọn "khối carbon" ở đâu đó.

## 3. Ràng buộc

- Quy ước repo: `.claude/rules/conventions.core.md`, `conventions.app.md` (thư mục tính năng, tiền tố kiểu, `#if INTERNAL`
  một chỗ, chuỗi UI tiếng Anh qua `String(localized:)`, `.alert` cho xác nhận, iPhone + iPad, `scaledFont`, route
  preview, test Debug `-O0` nhanh, "phá code → đỏ" cho test bất biến).
- Bất biến điều hướng: mỗi chồng chỉ MỘT `RealityView` (`FlowRoute.hasRealityView`) — giữ cho Pyraminx.
- 3×3 chưa thử device (ROADMAP 2026-11-27/28) ⇒ bước làm chung phải là **tái cấu trúc giữ nguyên hành vi**, chứng minh
  bằng test (mục 6.1) trước khi cắm Pyraminx.
- Kociemba 3×3 và bảng 4,2 MB giữ nguyên; chỉ đổi cửa vào/ra.

## 4. Các cách đã cân nhắc

| Cách | Được | Mất |
|---|---|---|
| A. Pyraminx nhánh riêng, dùng lại phần màu/giao diện | Nhanh, không đụng 3×3 | Lặp code chỉ bước, thêm loại thứ ba phải lặp tiếp |
| **B. Làm luồng chung rồi cắm Pyraminx (user chọn)** | Một luồng cho mọi loại khối, đúng ý spec gốc (`PuzzleKind`) | Sửa sâu code 3×3 chưa thử device ⇒ cần lưới test hồi quy; việc nhiều hơn |

Trong B, cách "chung" chọn dạng **dữ liệu** (mỗi loại khối mô tả bằng bảng: ô, bước = hoán vị ô, hình học 3D, giao thức
quét) thay vì dạng **generic Swift** (`protocol PuzzleKind` có associatedtype, view generic). Lý do: view SwiftUI/RealityKit
generic theo kiểu khối lan khắp `FlowModel`/`GuideSession`/route, còn bảng dữ liệu cho phép mọi view nhận một giá trị
`Puzzle`. Đây là quyết định của Claude, người dựng được đổi nếu gặp lý do mạnh.

## 5. Thiết kế

### 5.1 Khuôn loại khối (thư mục mới `Features/Puzzle/`)

- `PuzzleKind` (enum: `cube3`, `pyraminx`; chừa chỗ `cube2`) — thay vai trò "loại" của `FlowPuzzle` (thẻ ở màn chọn vẫn
  liệt kê cả loại chưa có).
- `PuzzleState` — `kind` + mảng màu ô (`[CubeColor]`, 54 cho 3×3, 36 cho Pyraminx). `applying(move)`, `isSolved` (mỗi mặt
  một màu).
- `PuzzleMove` — bước của một loại: mã + số nấc; `inverse`, `notation`, `isRotation` (xoay cả khối). Hoán vị ô của mỗi
  bước lấy từ bảng của loại.
- `PuzzleSpec` (mỗi loại một giá trị tĩnh) gom: số ô, các mặt + ô thuộc mặt, danh sách bước + hoán vị, trạng thái đã giải,
  hình học 3D (mục 5.4), giao thức quét (5.3), lưới 2D cho màn kiểm màu, kiểm hợp lệ (5.2), bộ giải nhanh, giáo trình Teach me.
- 3×3 đi vào khuôn bằng **bộ chuyển**: `CubeFacelets`/`CubeMove`/`CubeCubies`/Kociemba/7 chặng giữ nguyên bên trong, spec
  của `cube3` dịch qua lại `PuzzleState` ↔ `CubeFacelets`. Không viết lại thuật toán 3×3.
- `FlowModel`, `GuideSession`, `SolverStage/Step`, màn quét, màn kiểm màu, màn chỉ bước, màn xong, khối 3D nhận
  `PuzzleState`/`PuzzleMove`/`PuzzleKind` thay vì kiểu 3×3. Chỗ nào chỉ đúng cho 3×3 (vd `SolverHold`, chữ giải thích
  chặng) chuyển vào spec của `cube3`.

### 5.2 Mô hình Pyraminx

- 36 ô = 4 mặt × 9 tam giác (6 ngửa, 3 úp mỗi mặt). Miếng: 4 **đỉnh nhỏ** (tip, 3 ô), 4 **tâm trục** (3 ô, chỉ xoay
  tại chỗ), 6 **cạnh** (2 ô). Thứ tự ô và đánh số do người dựng chốt, ghi trong file.
- Bước (ký hiệu WCA): `U L R B` (vặn 2 tầng quanh đỉnh: đỉnh nhỏ + tâm trục + 3 cạnh), `u l r b` (chỉ đỉnh nhỏ), mỗi bước
  120° với `'` = ngược. Thêm xoay cả khối nếu giáo trình cần đổi tay cầm (người dựng quyết bộ xoay tối thiểu).
- Kiểm hợp lệ (thông báo theo kiểu màn kiểm màu hiện có, có ô nghi ngờ để tô đỏ):
  1. Đếm màu: đúng 4 màu, mỗi màu 9 ô.
  2. Mỗi đỉnh nhỏ / tâm trục: 3 màu khác nhau, đúng chiều (khớp một bộ 3 màu có trong khối đã giải).
  3. Đỉnh nhỏ cùng bộ màu với tâm trục bên dưới nó.
  4. 6 cạnh: đúng 6 cặp màu khác nhau; tính chẵn của hoán vị cạnh và tổng lật cạnh chẵn (khối thật luôn thoả).
- Sửa hướng mặt khi quét: mặt chụp có thể lệch 120° (giống sửa U/D của 3×3) ⇒ thử các hướng của mặt đáy (và mặt khác nếu
  giao thức để ngỏ), nhận khi đúng một tổ hợp hợp lệ.

### 5.3 Quét

Giao thức Pyraminx (4 lần bấm ✓, cùng kiểu màn quét hiện có: camera trên, khối 3D sống dưới, mũi tên chỉ động tác):
1. Cầm khối đỉnh lên trên, một mặt hướng vào mình → chụp mặt trước.
2. Xoay khối sang trái (quanh trục đứng, 120°) → chụp; lặp lại → chụp (3 mặt bên).
3. Lật khối về phía mình cho mặt đáy hướng vào camera → chụp.
Hướng lưới tam giác mỗi mặt tính từ tư thế khối (như `ScanOrientation`); người dựng chốt tư thế lật cuối sao cho khung
tam giác trên camera trùng mặt đáy.

Khung trên camera: tam giác đều với 9 ô tam giác; lấy mẫu trong từng ô tam giác. Khung, vùng lấy mẫu và ánh xạ ô ảnh → ô
của khối là dữ liệu của spec loại khối (`ScanSampler` thành chung: nhận danh sách vùng ô thay vì giả định lưới vuông N×N).

**Gom màu** Pyraminx: 36 mẫu → 4 nhóm 9 ô (gán có ràng buộc, dùng lại Hungarian). Pyraminx không có tâm cố định làm mốc
⇒ mốc lấy từ chính mẫu (vd khởi tạo từ 4 đỉnh nhỏ của mặt trước hoặc k-means có ràng buộc — người dựng chọn, có test).
Cân trắng: chỉ khi có nhóm gần trắng; Pyraminx của user không có trắng ⇒ bỏ qua cân trắng mà không lỗi.

**Kiểu carbon (mọi loại khối)**: mỗi ô lấy HAI mẫu — vùng giữa và dải viền trong ô (sát mép ô nhưng tránh khe tối giữa
các miếng). Quyết định **theo cả lần quét** (không theo từng ô): đa số ô có vùng giữa tối + ít sắc độ VÀ viền có sắc độ ⇒
kiểu carbon, dùng mẫu viền cho mọi ô; ngược lại dùng vùng giữa như hiện nay (khối thường không đổi kết quả). Ngưỡng do
người dựng chốt bằng fixture: mẫu lấy từ 4 ảnh của user (crop nhỏ, ít KB, là code/fixture test, không phải resource app)
+ fixture 3×3 thường đang có. **3×3 carbon** (user xác nhận 2026-11-29: không có khối 3×3 carbon thật): chỉ hỗ trợ
kiểu giống Pyraminx của user (ô đen, viền nhựa màu); kiểm bằng fixture dựng tay từ màu viền ảnh user, ghi rõ "chưa thử
trên 3×3 carbon thật". Khối "carbon" dạng miếng dán màu phủ vân carbon là khối thường với bộ quét (không cần nhánh riêng). Kiểu được ghi vào kết quả quét (`ScanResult.style: .solid | .carbon`) và đi theo khối tới
khối 3D. Khối 3D sống trong lúc quét hiện màu viền ngay khi đã nhận ra carbon.

Màn kiểm màu: lưới phẳng 4 tam giác (mặt trước ở giữa, 3 mặt kia quanh nó) cho Pyraminx; chạm ô để đổi màu như 3×3;
"Enter manually" cũng có cho Pyraminx.

### 5.4 Khối 3D

`Cube3DView`/`Cube3DScene` thành chung: dựng miếng từ hình học của spec (mỗi miếng = thân + các ô của nó, ô là đa giác
phẳng 3D), bước = trục + góc + tập miếng quay. 3×3 giữ đúng hình hiện nay (ảnh trước/sau giống nhau).

Pyraminx: tứ diện đều, 14 miếng (đỉnh nhỏ, tâm trục, cạnh), thân miếng tối như 3×3; xoay 120° quanh trục đỉnh. Góc nhìn
chuẩn thấy 2 mặt bên + một phần mặt đáy không cần — người dựng chọn góc để thấy rõ đỉnh sắp vặn; kéo xoay xem, thả ra về.
Mũi tên, tô sáng lớp, nháy ô lệch, tư thế quét, tốc độ: như 3×3.

Kiểu carbon: mỗi ô vẽ tam giác/hình vuông đen thu nhỏ trên nền viền mang màu ô (viền ≈ 15–20 % cạnh, người dựng chỉnh theo
ảnh). Kiểu thường: như hiện nay. Màu viền = màu đo được của bảng màu (quy tắc 5.11).

### 5.5 Giải

**Just solve it**: lời giải ngắn nhất cho phần không tính đỉnh nhỏ (tối đa 11 bước) + vặn đỉnh nhỏ (≤ 4, đặt đầu tiên).
Tìm IDA*/BFS với bảng cắt tỉa nhỏ dựng lúc chạy (không nhúng resource); mục tiêu < 0,3 s trên máy thấp nhất; test ở
`-O0` không quá 2 s cả lớp.

**Teach me — 4 chặng** (cách cho người mới, kiến thức chuyển được, có quét kiểm tra sau chặng như 3×3):
1. **Tips** — vặn 4 đỉnh nhỏ cho khớp tâm trục bên dưới.
2. **Centers** — xoay tâm trục (bước to `U L R B`) cho CẢ 4 tâm trục khớp nhau (mỗi mặt có 3 tam giác tâm cùng màu);
   đỉnh nhỏ vặn lại theo nếu lệch. Mặt đáy chọn theo quy tắc màu nền hiện có — chữ: "Make the {color} centers line up".
   (Quyết định của Claude.)
3. **First layer** — đưa 3 cạnh của mặt đáy vào đúng chỗ ⇒ mặt đáy xong + tầng dưới khớp.
4. **Last layer** — 3 cạnh còn lại bằng tối đa 2 công thức có tên (vd hoán vị 3 cạnh theo chiều kim đồng hồ / ngược), lật
   cạnh nếu cần.
Quét kiểm tra sau chặng (quyết định của Claude): chụp MỘT mặt — mặt đáy của chặng — lưới được lệch theo nấc 120°; so phần
mục tiêu chặng nhìn thấy trên mặt đó (đỉnh nhỏ + tâm sau chặng 1–2, cả mặt sau chặng 3–4). `GuideCheck` thành chung theo
spec loại khối. Đổi tay cầm: giống 3×3 hôm nay — xoay cả khối là bước có hoạt ảnh trên khối 3D, không tính vào số bước
ước lượng và trần độ dài chặng.
Mỗi bước có câu giải thích (`SolverReason` mở rộng theo loại khối) + hướng cầm ("{color} face down"). Bộ giải theo luật
viết tay như 7 chặng; người dựng chọn công thức cụ thể, nhưng mỗi chặng PHẢI kết thúc đúng mục tiêu chặng trên mọi trạng
thái (test vét cạn được: không gian Pyraminx không tính đỉnh chỉ 933 120 trạng thái — vét cạn hoặc mẫu seed lớn).

### 5.6 Luồng, màn hình, đo lường

- Màn chọn khối: thẻ Pyramid bật (bỏ nhãn SOON); biểu tượng tam giác chia 9 ô màu thay cho `triangle.fill`.
- Màn chọn cách giải, chỉ bước, xong: dùng chung, ước lượng số bước theo loại; chữ nhắc loại khối ("Pyramid") qua
  `PuzzleKind`.
- Event hiện có thêm tham số loại khối (`puzzle: cube3|pyraminx`) và kiểu màu (`style: solid|carbon`) ở event quét xong;
  tuân quy ước catalog/taxonomy của app (test cross-catalog). Chưa có project Firebase/dashboard (ROADMAP) ⇒ thêm tham
  số không phải cổng user.
- Route preview mới: picker có Pyramid bật, quét Pyraminx (bước 1 và 4), kiểm màu Pyraminx có lỗi, chỉ bước Pyraminx
  (Just solve + Teach me chặng 2), cùng các route kiểu carbon cho 3×3 và Pyraminx. Ảnh iPhone dọc + iPad ngang mọi màn đổi.

## 6. Kiểm chứng

### 6.1 Lưới hồi quy cho bước làm chung (làm TRƯỚC tái cấu trúc)
- Ghi "vàng" từ code hiện tại: lời giải Kociemba + Teach me (từng chặng, từng bước, lý do) cho ≥ 200 khối seed cố định;
  kết quả gom màu cho fixture quét hiện có. Sau tái cấu trúc phải trùng từng ký tự.
- Bộ test 3×3 hiện có giữ ý nghĩa (chỉ đổi tên kiểu khi bắt buộc).
- Ảnh UI 3×3 trước/sau so bằng mắt (iPhone + iPad).

### 6.2 Pyraminx
- Mô hình: mỗi bước ×3 = đứng yên; bước và nghịch đảo; trạng thái ngẫu nhiên seed ⇔ kiểm hợp lệ nhận.
- Kiểm hợp lệ: mỗi loại lỗi có ca; "phá code → đỏ".
- Just solve it: áp lời giải lên hàng nghìn trạng thái seed ⇒ đã giải, độ dài ≤ 11 + 4; khối đã giải ⇒ 0 bước.
- Teach me: mỗi chặng đạt mục tiêu trên mọi trạng thái kiểm (vét cạn hoặc mẫu lớn) và độ dài có trần.
- Quét: ánh xạ ô ảnh → ô khối qua 4 tư thế; gom màu fixture; nhận carbon đúng trên crop ảnh user, KHÔNG nhận nhầm trên
  fixture 3×3 thường.
- L2 + `lint_localizable.py` + ảnh iPhone/iPad trước khi báo xong. Device (user): quét khối carbon thật ở ≥ 2 điều kiện
  sáng, giải xong bằng cả hai chế độ; 3×3 thường vẫn quét/giải như trước.

## 7. Trình tự đề xuất

Hai PR (quyết định của Claude): **PR 1** = bước 1–3 (lưới hồi quy, khuôn chung, quét carbon) qua L3 rồi merge `develop`
— lỗi 3×3 lúc thử device truy được về riêng phần làm chung; **PR 2** = bước 4–9 (Pyraminx). Không chờ device 3×3 giữa
hai PR.

1. Lưới hồi quy 3×3 (6.1). 2. Khuôn `Puzzle` + chuyển 3×3 sang (giữ vàng xanh). 3. Quét carbon chung (3×3 dùng được
ngay). 4. Mô hình + kiểm hợp lệ Pyraminx. 5. Just solve it. 6. Quét Pyraminx + màn kiểm màu. 7. Khối 3D Pyraminx + carbon.
8. Teach me 4 chặng. 9. Bật thẻ, route preview, đo lường, ảnh, L2, ROADMAP, checklist device.

## 8. Để người dựng quyết

Đánh số ô/miếng Pyraminx; mã hoá trạng thái cho bộ giải; cách khởi tạo mốc gom màu; ngưỡng nhận carbon (chốt bằng
fixture); hình miếng 3D và góc nhìn; công thức cụ thể của chặng 4; bộ xoay cả khối tối thiểu; tên file/kiểu trong
`Features/Puzzle/` (theo tiền tố `Puzzle…`); chi tiết ScanSampler chung.
