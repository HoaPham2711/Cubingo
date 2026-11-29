# Roadmap & trạng thái

Đây là doc trạng thái của Cubingo: mỗi việc lớn một mục, mới nhất ở trên, ≤ 12 dòng; chi tiết để ở spec/plan
trong `docs/superpowers/`. Mẫu tiêu đề: `## <ngày> — <tiêu đề> (<nhánh>, <merged?>, <device?>)`. Nợ còn mở đọc nhanh
bằng `python3 tools/factory/roadmap.py debt`. App sinh từ template tag `v0.6.0-1-g20b1621` ngày 2026-11-27; việc tay trước bản
đầu tiên ở `docs/NEW_APP_CHECKLIST.md`.

## 2026-11-29 — Pyraminx + kiểu màu carbon (claude/rubik-triangular-4-face-cd1663, merged, device một phần)

Luồng thành chung cho mọi loại khối (`Features/Puzzle/`: `PuzzleState/Move/Face`, `Puzzle3DGeometry`); lưới vàng 3×3
(`PuzzleGoldenTests`) chứng minh 3×3 không đổi. Quét tự nhận kiểu carbon (ô đen, màu ở viền nhựa) cho mọi loại khối,
ngưỡng chốt bằng pixel thật từ ảnh khối của user. Pyraminx (`Features/Pyra/`): quét 4 mặt khung tam giác, gom màu không
cần tâm, kiểm hợp lệ bằng bảng BFS, Just solve it ngắn nhất (IDA*, ≤ 11 + 4 đỉnh), Teach me 4 chặng (tầng cuối 3 công
thức có tên, test vét cạn), khối 3D tứ diện 14 miếng. Spec `docs/superpowers/specs/2026-11-29-cubingo-pyraminx-design.md`,
plan `docs/superpowers/plans/2026-11-29-cubingo-pyraminx.md`. Kế tiếp: user chạy
`docs/superpowers/plans/2026-11-29-cubingo-pyraminx-device-checklist.md`.
Thử BonGao: quét đầu kém ⇒ sửa (1) mặt đáy khung tam giác đỉnh xuống, (2) không cân trắng theo viền xanh dương,
(3) giải mẫu ra khối hợp lệ khớp nhất `PyraDecoder`, (4) màu ô = mode hue pixel nhựa, (5) tự tìm tam giác trong ảnh
`ScanTriangle`; mẫu thật ở `PyraDeviceScans`. User: "ổn hơn". Chưa: giải xong trọn khối thật bằng Teach me.
Nợ: 3×3 carbon chưa thử khối thật; nhập tay Pyraminx chỉ 4 màu mặc định; chữ to nhất ngắt "counterclockwise" giữa từ (cả 3×3).

## 2026-11-28 — Thiết kế lại màn quét: khối 3D sống, nút ✓, mũi tên (claude/scan-redesign, chưa merge, chưa device)

Màn quét "không cần đọc chữ": camera ở trên, khối 3D RealityKit ở dưới nhận màu camera sống; bấm ✓ từng mặt; mũi tên
cong + khối diễn mẫu động tác tới mặt kế tiếp. 6 lần bấm (bỏ bước quay về mặt đầu), hướng lưới U/D tính từ hướng khối.
Quét hợp lệ đi thẳng sang màn chọn cách giải; quét kiểm tra sau chặng làm ngay trong màn giải. Điều hướng THAY `path`
để luôn chỉ một RealityView mỗi chồng. Spec `docs/superpowers/specs/2026-11-28-cubingo-scan-redesign-design.md`, plan
`docs/superpowers/plans/2026-11-28-cubingo-scan-redesign.md`. Kế tiếp: user thử trên BonGao, rồi áp nguyên tắc hình ảnh
cho màn chỉ bước giải.

## 2026-11-27 — Đợt A: 3×3 trọn vẹn đã code xong, chờ thử device (claude/plan-dot-a, chưa merge, chưa device)

Luồng chọn khối → quét (camera, tự chụp, phân nhóm Hungarian) / nhập tay → kiểm tra → Teach me (7 chặng, daisy, quét
kiểm tra + lập lại lời giải) / Just solve it (Kociemba hai pha tự viết, bảng 4,2 MB nhúng) → chỉ bước bằng khối 3D
RealityKit → màn xong. Plan `docs/superpowers/plans/2026-11-27-cubingo-dot-a.md`; quyết định khi làm ở mục "Rulings"
của báo cáo nhánh. Kiểm: L2 + ảnh iPhone/iPad; vét cạn 62 208 ca tầng cuối. Kế tiếp: user chạy
`docs/superpowers/plans/2026-11-27-cubingo-dot-a-device-checklist.md`, rồi Đợt B (2×2, Patterns, vi, đo lường, mẫu màu
thật), Đợt C (store/ASO, web, 1.0). Spec: `docs/superpowers/specs/2026-11-27-cubingo-design.md`.
Lõi template `v0.6.1`. Remote GitHub `HoaPham2711/Cubingo` (main + develop, 2026-11-27).
Nợ: tên miền chưa mua (`cubingo.io`/`.co`/`getcubingo.com` còn trống 2026-11-27) ⇒ `web.host_prod` còn giữ chỗ.
Project Firebase chưa tạo. Chặng 2 Teach me có ca ~100 bước (lặp right trigger) — xem lại sau thử device.

## Nợ đã biết
