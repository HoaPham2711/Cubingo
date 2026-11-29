# Pyra

Pyraminx (khối tam giác 4 mặt) — spec `docs/superpowers/specs/2026-11-29-cubingo-pyraminx-design.md`.

- `PyraGeometry`: tứ diện đều bán kính ngoại tiếp 3; ô mỗi mặt nhìn từ ngoài, apex ở trên (`f r l`: U; `d`: B). Đỉnh
  nhỏ = ô 0/4/8, tâm trục = ô 2/5/7, cạnh = ô 1/3/6. Hoán vị bước tính từ hình học.
- `PyraMove`: `U L R B` (hai tầng), `u l r b` (đỉnh nhỏ), xoay cả khối quanh trục đỉnh; dấu `'` = ngược.

| Route preview | Màn |
|---|---|
| `scanPyra` | Quét Pyraminx (carbon), đã chụp 2 mặt |
| `scanPyraTurn` | Quét Pyraminx, đang chờ xoay |
| `reviewPyra` | Màn kiểm tra màu Pyraminx, một ô đọc sai |
| `modePyra` | Chọn cách giải Pyraminx |
| `guidePyra` | Just solve it Pyraminx, bước 2 |
| `guidePyraTeach` | Teach me Pyraminx, chặng 2 (Centers) |
| `guidePyraCarbon` | Teach me Pyraminx, khối 3D kiểu carbon |
| `donePyra` | Màn xong sau Just solve it Pyraminx |
