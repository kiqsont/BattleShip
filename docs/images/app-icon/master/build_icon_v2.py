"""Battleship 应用图标 v2 — 准星套住整舰 + 舷号 B（64x64 逻辑网格）

配色取自 src/ui/Theme.cpp：墨 / 墨软 / 灰 / 纸 / 纸深 / 朱红。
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

    def diag_tick(self, x0, y0, steps, dx, dy, thickness, c):
        """像素对角线刻度：每步行进 1 格，厚度沿垂直方向加宽"""
        for i in range(steps):
            x, y = x0 + dx * i, y0 + dy * i
            for t in range(thickness):
                if dx != 0 and dy != 0:
                    self.set(x + t, y, c)
                    self.set(x, y + t, c)
                else:
                    self.set(x, y, c)

    def round_corners(self, r, fill=CLEAR):
        for y in range(self.h):
            for x in range(self.w):
                dx = x if x < r else (self.w - 1 - x if self.w - 1 - x < r else r)
                dy = y if y < r else (self.h - 1 - y if self.h - 1 - y < r else r)
                if dx < r and dy < r:
                    dcx, dcy = r - dx - 0.5, r - dy - 0.5
                    if dcx * dcx + dcy * dcy > r * r:
                        self.px[y][x] = fill

    def to_image(self, scale):
        im = Image.new('RGBA', (self.w, self.h), CLEAR)
        for y in range(self.h):
            for x in range(self.w):
                c = self.px[y][x]
                if c == CLEAR:
                    continue
                im.putpixel((x, y), (c[0], c[1], c[2], 255))
        return im if scale == 1 else im.resize((self.w * scale, self.h * scale), Image.NEAREST)


# 舷号 B：13 宽 x 12 高。横笔贯通到右壁，腰线内收一格形成两段碗口
GLYPH_B = [
    "#############",
    "#############",
    "####......###",
    "####......###",
    "####......###",
    "############.",
    "############.",
    "####......###",
    "####......###",
    "####......###",
    "#############",
    "#############",
]

# 船体：逐行 x 起止（左端斜艏，右端舰尾内收）
HULL = [
    (30, 20, 51),
    (31, 17, 51),
    (32, 14, 52),
    (33, 12, 52),
    (34, 12, 52),
    (35, 12, 52),
    (36, 12, 52),
    (37, 12, 52),
    (38, 12, 52),
    (39, 12, 52),
    (40, 12, 52),
    (41, 12, 52),
    (42, 12, 52),
    (43, 12, 52),
    (44, 13, 51),
    (45, 15, 50),
    (46, 18, 50),
    (47, 22, 49),
    (48, 26, 48),
]


def build():
    g = Grid()

    # ---------- 上层建筑 ----------
    g.rect(31, 17, 35, 22, INK)      # 烟囱
    g.rect(29, 23, 38, 28, INK)      # 舰桥
    g.rect(22, 25, 29, 28, INK)      # 前主炮塔
    g.rect(14, 26, 21, 27, INK)      # 前炮管（长炮管是战舰的识别特征）
    g.rect(40, 25, 47, 28, INK)      # 后主炮塔
    g.rect(48, 26, 53, 27, INK)      # 后炮管

    # ---------- 船体 ----------
    for y, x0, x1 in HULL:
        g.rect(x0, y, x1, y, INK)
    g.rect(16, 29, 50, 29, INK)      # 甲板线

    # ---------- 舷号 B（上留 3 行、下留 2 行船体，不切断舰体） ----------
    g.bitmap(GLYPH_B, 26, 34, PAPER)

    # ---------- 朱红准星：套住整条船 ----------
    cx, cy = 32.0, 33.5
    g.ring(cx, cy, 26.6, 23.6, SEAL)

    g.rect(30, 1, 33, 8, SEAL)       # 上
    g.rect(30, 59, 33, 62, SEAL)     # 下
    g.rect(1, 33, 6, 34, SEAL)       # 左
    g.rect(58, 33, 62, 34, SEAL)     # 右

    # 四个斜向刻度（对应参考图的 X 形瞄线）
    g.diag_tick(51, 15, 4, 1, -1, 2, SEAL)    # 右上
    g.diag_tick(13, 15, 4, -1, -1, 2, SEAL)   # 左上
    g.diag_tick(51, 52, 4, 1, 1, 2, SEAL)     # 右下
    g.diag_tick(13, 52, 4, -1, 1, 2, SEAL)    # 左下

    g.round_corners(10)
    return g


if __name__ == '__main__':
    out = os.path.dirname(os.path.abspath(__file__))
    g = build()
    g.to_image(16).save(os.path.join(out, 'v2_1024.png'))
    g.to_image(8).save(os.path.join(out, 'v2_512.png'))
    print('ok')
