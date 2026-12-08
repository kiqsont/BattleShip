"""Battleship 应用图标 v3 — 灰舰体 + 墨边 + 朱红准星 + 舷号 B（64x64 逻辑网格）

按用户认可的构图重绘：大舰占满画面宽度，准星圈住船身，B 印在船体上，底部水线。
配色取自 src/ui/Theme.cpp。
"""
import os
from PIL import Image

INK        = (0x16, 0x13, 0x0f)
INK_SOFT   = (0x3f, 0x39, 0x32)
MUTED      = (0x8d, 0x85, 0x7a)
PAPER      = (0xfa, 0xf8, 0xf2)
PAPER_DEEP = (0xd8, 0xd1, 0xc2)
SEAL       = (0xb0, 0x38, 0x2a)

N = 64
CLEAR = (0, 0, 0, 0)


class Grid:
    def __init__(self, w=N, h=N, fill=PAPER):
        self.w, self.h = w, h
        self.px = [[fill for _ in range(w)] for _ in range(h)]

    def set(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.px[y][x] = c

    def rect(self, x0, y0, x1, y1, c):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                self.set(x, y, c)

    def ring(self, cx, cy, r_out, r_in, c):
        for y in range(self.h):
            for x in range(self.w):
                d2 = (x - cx) ** 2 + (y - cy) ** 2
                if r_in * r_in <= d2 <= r_out * r_out:
                    self.px[y][x] = c

    def bitmap(self, rows, ox, oy, c):
        for j, row in enumerate(rows):
            for i, ch in enumerate(row):
                if ch == '#':
                    self.set(ox + i, oy + j, c)

    def body_with_outline(self, spans, outline, body, t=2):
        """spans: [(y, x0, x1)] 先整体铺墨，再内缩 t 格填舰体色"""
        for y, x0, x1 in spans:
            self.rect(x0, y, x1, y, outline)
        ys = [s[0] for s in spans]
        for y, x0, x1 in spans:
            if y == min(ys) or y == max(ys):
                continue
            if x1 - x0 > 2 * t + 2:
                self.rect(x0 + t, y, x1 - t, y, body)

    def round_corners(self, r, fill=CLEAR):
        for y in range(self.h):
            for x in range(self.w):
                dx = x if x < r else (self.w - 1 - x if self.w - 1 - x < r else r)
                dy = y if y < r else (self.h - 1 - y if self.h - 1 - y < r else r)
                if dx < r and dy < r:
                    dcx, dcy = r - dx - 0.5, r - dy - 0.5
                    if dcx * dcx + dcy * dcy > r * r:
                        self.px[y][x] = fill

    def to_image(self, scale=1):
        im = Image.new('RGBA', (self.w, self.h), CLEAR)
        for y in range(self.h):
            for x in range(self.w):
                c = self.px[y][x]
                if c == CLEAR:
                    continue
                im.putpixel((x, y), (c[0], c[1], c[2], 255))
        return im if scale == 1 else im.resize((self.w * scale, self.h * scale), Image.NEAREST)


# 舷号 B：11 宽 x 12 高（横笔贯通右壁，腰线内收一格，读作 B 而非 E/8）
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

# 船体轮廓：逐行 x 起止（左端斜艏，右端舰尾）
HULL = [
    (32, 16, 56),   # 甲板（平直）
    (33, 14, 57),
    (34, 12, 58),   # 斜艏
    (35, 10, 58),
    (36,  8, 59),
    (37,  6, 59),
    (38,  5, 59),
    (39,  5, 59),
    (40,  5, 59),
    (41,  5, 59),
    (42,  5, 59),
    (43,  5, 59),
    (44,  5, 59),
    (45,  5, 59),
    (46,  5, 59),
    (47,  6, 59),
    (48,  8, 59),
]


def build():
    g = Grid()

    # ---------- 上层建筑（墨色块） ----------
    g.rect(16, 26, 25, 31, INK)      # 前主炮塔
    g.rect(8, 28, 15, 29, INK)       # 前炮管
    g.rect(44, 26, 53, 31, INK)      # 后主炮塔
    g.rect(54, 28, 59, 29, INK)      # 后炮管
    g.rect(26, 21, 40, 31, INK)      # 舰桥
    g.rect(36, 15, 40, 20, INK)      # 烟囱

    # ---------- 船体：墨边 + 灰体 ----------
    g.body_with_outline(HULL, INK, INK_SOFT, t=2)

    # ---------- 舷号 B（印在舰体上） ----------
    g.bitmap(GLYPH_B, 26, 35, PAPER)

    # ---------- 朱红准星：圈住船身中段 ----------
    cx, cy = 31.0, 40.5
    g.ring(cx, cy, 13.0, 9.6, SEAL)

    g.rect(30, 22, 33, 28, SEAL)     # 上
    g.rect(30, 52, 33, 57, SEAL)     # 下
    g.rect(14, 39, 20, 40, SEAL)     # 左
    g.rect(45, 39, 51, 40, SEAL)     # 右

    # ---------- 水线 ----------
    g.rect(8, 51, 16, 51, INK_SOFT)
    g.rect(22, 51, 30, 51, INK_SOFT)
    g.rect(36, 51, 44, 51, INK_SOFT)
    g.rect(50, 51, 56, 51, INK_SOFT)
    g.rect(14, 53, 22, 53, INK_SOFT)
    g.rect(30, 53, 38, 53, INK_SOFT)
    g.rect(44, 53, 52, 53, INK_SOFT)

    g.round_corners(10)
    return g


if __name__ == '__main__':
    out = os.path.dirname(os.path.abspath(__file__))
    g = build()
    g.to_image(16).save(os.path.join(out, 'v3_1024.png'))
    g.to_image(8).save(os.path.join(out, 'v3_512.png'))
    g.to_image(1).resize((256, 256), Image.NEAREST).save(os.path.join(out, 'v3_256.png'))
    print('ok')
