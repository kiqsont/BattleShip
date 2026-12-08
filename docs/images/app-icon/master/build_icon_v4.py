"""从认可的 v3 原型里提取舰体剪影，重绘为干净的像素母版。

做法：
1. 把 1024 原型降采样到 64x64，按最近调色板分类；
2. 取深色块作为舰体掩膜，闭运算补上准星环切断的缝，填内洞；
3. 只保留最大连通块（去掉水线与水印碎块）；
4. 按掩膜重绘：外缘墨色描边 + 内部墨软填充；
5. 准星环、四臂、舷号 B、水线全部用代码重画，保证圆、准、无歧义。
"""
import os
from collections import deque

import numpy as np
from PIL import Image

INK        = (0x16, 0x13, 0x0f)
INK_SOFT   = (0x3f, 0x39, 0x32)
MUTED      = (0x8d, 0x85, 0x7a)
PAPER      = (0xfa, 0xf8, 0xf2)
PAPER_DEEP = (0xd8, 0xd1, 0xc2)
SEAL       = (0xb0, 0x38, 0x2a)

SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..',
                   'round4', '16_bit_pixel_art_square_app_ic_2026-12-08T17-28-15.png')

N = 64
CLEAR = (0, 0, 0, 0)
PALETTE = [INK, INK_SOFT, MUTED, PAPER, PAPER_DEEP, SEAL]


def classify(rgb):
    best, bd = 0, 1e9
    for i, p in enumerate(PALETTE):
        d = sum((int(rgb[k]) - p[k]) ** 2 for k in range(3))
        if d < bd:
            bd, best = d, i
    return best


def load_mask():
    im = Image.open(SRC).convert('RGB').resize((N, N), Image.BOX)
    a = np.array(im)
    cls = np.zeros((N, N), dtype=np.uint8)
    for y in range(N):
        for x in range(N):
            cls[y, x] = classify(a[y, x])
    # 深色（墨 / 墨软 / 灰）= 舰体；剔除朱红
    ship = np.isin(cls, [0, 1, 2])
    return ship, cls


def dilate(m):
    o = m.copy()
    o[1:, :] |= m[:-1, :]; o[:-1, :] |= m[1:, :]
    o[:, 1:] |= m[:, :-1]; o[:, :-1] |= m[:, 1:]
    return o


def erode(m):
    o = m.copy()
    o[1:, :] &= m[:-1, :]; o[:-1, :] &= m[1:, :]
    o[:, 1:] &= m[:, :-1]; o[:, :-1] &= m[:, 1:]
    o[0, :] = o[-1, :] = False
    o[:, 0] = o[:, -1] = False
    return o


def close(m, r):
    for _ in range(r):
        m = dilate(m)
    for _ in range(r):
        m = erode(m)
    return m


def fill_holes(m):
    h, w = m.shape
    out = np.zeros_like(m)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if not m[y, x] and not out[y, x]:
                out[y, x] = True; q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if not m[y, x] and not out[y, x]:
                out[y, x] = True; q.append((y, x))
    while q:
        y, x = q.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and not m[ny, nx] and not out[ny, nx]:
                out[ny, nx] = True; q.append((ny, nx))
    return ~out


def largest_component(m):
    h, w = m.shape
    seen = np.zeros_like(m)
    best, bestn = None, 0
    for sy in range(h):
        for sx in range(w):
            if m[sy, sx] and not seen[sy, sx]:
                q = deque([(sy, sx)]); seen[sy, sx] = True
                cells = []
                while q:
                    y, x = q.popleft(); cells.append((y, x))
                    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ny, nx = y + dy, x + dx
                        if 0 <= ny < h and 0 <= nx < w and m[ny, nx] and not seen[ny, nx]:
                            seen[ny, nx] = True; q.append((ny, nx))
                if len(cells) > bestn:
                    bestn, best = len(cells), cells
    out = np.zeros_like(m)
    for y, x in best:
        out[y, x] = True
    return out


def detect_ring(cls):
    ys, xs = np.where(cls == 5)
    if len(xs) == 0:
        return 32.0, 34.0, 12.0
    cx, cy = xs.mean(), ys.mean()
    r = np.percentile(np.hypot(xs - cx, ys - cy), 80)
    return float(cx), float(cy), float(r)


GLYPH_B = [
    "###########",
    "###########",
    "###.....###",
    "###.....###",
    "###.....###",
    "##########.",
    "##########.",
    "###.....###",
    "###.....###",
    "###.....###",
    "###########",
    "###########",
]


def main():
    ship, cls = load_mask()
    cx, cy, ring_r = detect_ring(cls)
    print(f'ring center=({cx:.1f},{cy:.1f}) r80={ring_r:.1f}')

    # 只在准星环经过的环形带内补缝，保留原型轮廓的阶梯感
    band = np.zeros_like(ship)
    for y in range(N):
        for x in range(N):
            d = np.hypot(x - cx, y - cy)
            if ring_r - 5.0 <= d <= ring_r + 2.0:
                band[y, x] = True
    patched = close(ship, 4) & band
    ship = ship | patched

    ship = fill_holes(ship)
    ship = largest_component(ship)

    rows = np.where(ship.any(axis=1))[0]
    cols = np.where(ship.any(axis=0))[0]
    print('ship bbox y', rows.min(), rows.max(), ' x', cols.min(), cols.max())

    # 粗略外轮廓描边：对掩膜做 2 次腐蚀，差值即为描边带
    inner = ship.copy()
    inner = erode(inner); inner = erode(inner)

    grid = [[PAPER for _ in range(N)] for _ in range(N)]
    for y in range(N):
        for x in range(N):
            if ship[y, x]:
                grid[y][x] = INK_SOFT if inner[y, x] else INK

    # 舷号 B：以准星中心对齐
    bx = int(round(cx)) - len(GLYPH_B[0]) // 2
    by = int(round(cy)) - len(GLYPH_B) // 2
    for j, row in enumerate(GLYPH_B):
        for i, ch in enumerate(row):
            if ch == '#':
                yy, xx = by + j, bx + i
                if 0 <= yy < N and 0 <= xx < N:
                    grid[yy][xx] = PAPER

    def put(x0, y0, x1, y1, c):
        for yy in range(y0, y1 + 1):
            for xx in range(x0, x1 + 1):
                if 0 <= yy < N and 0 <= xx < N:
                    grid[yy][xx] = c

    # ---- 准星：粗环 + 四条贯通长臂 + 东北/西南斜向锁定线 ----
    R_OUT, R_IN = 15.0, 11.8
    for y in range(N):
        for x in range(N):
            d2 = (x - cx) ** 2 + (y - cy) ** 2
            if R_IN * R_IN <= d2 <= R_OUT * R_OUT:
                grid[y][x] = SEAL

    icx, icy = int(round(cx)), int(round(cy))
    ARM = 3                      # 臂宽
    OUT = 4                      # 伸出环外的长度
    INN = 2                      # 伸入环内的长度

    # 上 / 下
    put(icx - 1, icy - int(R_OUT) - OUT, icx + ARM - 2, icy - int(R_IN) + INN, SEAL)
    put(icx - 1, icy + int(R_IN) - INN, icx + ARM - 2, icy + int(R_OUT) + OUT, SEAL)
    # 左 / 右
    put(icx - int(R_OUT) - OUT, icy - 1, icx - int(R_IN) + INN, icy + ARM - 2, SEAL)
    put(icx + int(R_IN) - INN, icy - 1, icx + int(R_OUT) + OUT, icy + ARM - 2, SEAL)

    # 斜向锁定线（东北 / 西南，穿过环角向外延伸）
    def diag(sx, sy, steps, dx, dy, t):
        for i in range(steps):
            for k in range(t):
                for m in range(t):
                    yy, xx = sy + dy * i + m * (1 if dy > 0 else -1), sx + dx * i + k * (1 if dx > 0 else -1)
                    if 0 <= yy < N and 0 <= xx < N:
                        grid[yy][xx] = SEAL

    diag(icx + 9, icy - 9, 7, 1, -1, 3)     # 东北
    diag(icx - 9, icy + 9, 7, -1, 1, 3)     # 西南

    # 水线：两排有节奏的短划
    base = rows.max() + 5
    for a, b in ((8, 16), (22, 30), (36, 44), (50, 56)):
        put(a, base, b, base, INK_SOFT)
    for a, b in ((14, 21), (29, 36), (43, 50)):
        put(a, base + 2, b, base + 2, INK_SOFT)

    # 圆角
    R = 10
    for y in range(N):
        for x in range(N):
            dx = x if x < R else (N - 1 - x if N - 1 - x < R else R)
            dy = y if y < R else (N - 1 - y if N - 1 - y < R else R)
            if dx < R and dy < R:
                dcx, dcy = R - dx - 0.5, R - dy - 0.5
                if dcx * dcx + dcy * dcy > R * R:
                    grid[y][x] = CLEAR

    im = Image.new('RGBA', (N, N), CLEAR)
    for y in range(N):
        for x in range(N):
            c = grid[y][x]
            if c != CLEAR:
                im.putpixel((x, y), (c[0], c[1], c[2], 255))

    out = os.path.dirname(os.path.abspath(__file__))
    im.resize((1024, 1024), Image.NEAREST).save(os.path.join(out, 'v4_1024.png'))
    im.resize((512, 512), Image.NEAREST).save(os.path.join(out, 'v4_512.png'))
    im.save(os.path.join(out, 'v4_master64.png'))

    # 导出全套尺寸 + ico
    export = os.path.join(os.path.dirname(out), 'export-v4')
    os.makedirs(export, exist_ok=True)
    for s in (1024, 512, 256, 128, 64, 48, 32, 24, 16):
        (im if s <= 64 else im.resize((s, s), Image.NEAREST)).resize((s, s), Image.NEAREST) \
            .save(os.path.join(export, f'battleship-icon-{s}.png'))
    im.resize((256, 256), Image.NEAREST).save(
        os.path.join(export, 'battleship.ico'),
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])

    # 对照图：原型 | 优化版
    src = Image.open(SRC).convert('RGB').resize((512, 512), Image.LANCZOS)
    new = im.resize((512, 512), Image.NEAREST)
    sheet = Image.new('RGB', (1044, 512), (0x1c, 0x1a, 0x18))
    sheet.paste(src, (0, 0))
    sheet.paste(new, (532, 0), new)
    sheet.save(os.path.join(out, 'v4_compare.png'))
    print('ok')


if __name__ == '__main__':
    main()
