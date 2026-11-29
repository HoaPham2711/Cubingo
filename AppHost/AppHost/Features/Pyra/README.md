# Pyra

Pyraminx (khối tam giác 4 mặt) — spec `docs/superpowers/specs/2026-11-29-cubingo-pyraminx-design.md`.

- `PyraGeometry`: tứ diện đều bán kính ngoại tiếp 3; ô mỗi mặt nhìn từ ngoài, apex ở trên (`f r l`: U; `d`: B). Đỉnh
  nhỏ = ô 0/4/8, tâm trục = ô 2/5/7, cạnh = ô 1/3/6. Hoán vị bước tính từ hình học.
- `PyraMove`: `U L R B` (hai tầng), `u l r b` (đỉnh nhỏ), xoay cả khối quanh trục đỉnh; dấu `'` = ngược.
