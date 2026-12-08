"""BattleShip 应用图标 — 像素母版生成器

在 32x32 逻辑网格上逐格绘制，再以 NEAREST 放大到目标尺寸。
调色板严格取自 src/ui/Theme.cpp：墨 / 墨软 / 灰 / 纸 / 纸深 / 朱红。
"""
import os
from PIL import Image

INK        = (0x16, 0x13, 0x0f)
INK_SOFT   = (0x3f, 0x39, 0x32)
MUTED      = (0x8d, 0x85, 0x7a)
PAPER      = (0xfa, 0xf8, 0xf2)
PAPER_DEEP = (0xd8, 0xd1, 0xc2)
SEAL       = (0xb0, 0x38, 0x2a)

N = 32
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

    def round_corners(self, r, fill=CLEAR):
        for y in range(self.h):
            for x in range(self.w):
                dx = x if x < r else (self.w - 1 - x if self.w - 1 - x < r else r)
                dy = y if y < r else (self.h - 1 - y if self.h - 1 - y < r else r)
                if dx < r and dy < r and (r - dx - 0.5) ** 2 + (r - dy - 0.5) ** 2 > r * r:
                    self.px[y][x] = fill

    def to_image(self, scale):
        im = Image.new('RGBA', (self.w, self.h), CLEAR)
        for y in range(self.h):
            for x in range(self.w):
                c = self.px[y][x]
                if c == CLEAR:
                    continue
                im.putpixel((x, y), (c[0], c[1], c[2], 255))
        if scale == 1:
            return im
        return im.resize((self.w * scale, self.h * scale), Image.NEAREST)


# 字母 B：7 宽 x 8 高，方肩粗笔画（左竖 2px、中腰 1px、右壁 2px）
GLYPH_B = [
    "#######",
    "##...##",
    "##...##",
    "#######",
    "##...##",
    "##...##",
    "##...##",
    "#######",
]


def build():
    g = Grid()

    # ================= 舰体（按行定义轮廓，保证连续无断块） =================
    rows = [
        (19, 18, 19, INK),      # 烟囱
        (20, 17, 20, INK),      # 舰桥
        (21, 17, 20, INK),
        (21, 12, 15, INK),      # 主炮塔
        (22, 10, 11, INK),      # 炮管（朝舰首）
        (22, 12, 15, INK),
        (22, 17, 20, INK),
        (23, 6, 27, INK),       # 甲板
        (24, 4, 27, INK),
        (25, 3, 27, INK),
        (26, 3, 27, INK),
        (27, 5, 27, INK),       # 船首下缘
        (28, 7, 27, INK_SOFT),  # 船底阴影
    ]
    for y, x0, x1, c in rows:
        g.rect(x0, y, x1, y, c)

    # ================= 准星环 =================
    cx, cy = 15.0, 10.5
    g.ring(cx, cy, 8.4, 6.4, SEAL)

    # ================= 准星十字刻度（四臂等长，与环相接） =================
    g.rect(14, 1, 15, 2, SEAL)             # 上
    g.rect(14, 19, 15, 20, SEAL)           # 下（指向前后炮塔之间）
    g.rect(4, 10, 6, 11, SEAL)             # 左
    g.rect(24, 10, 26, 11, SEAL)           # 右

    # ================= 字母 B（叠在准星之上，笔画完整） =================
    g.bitmap(GLYPH_B, 12, 7, INK)

    g.round_corners(6)
    return g


if __name__ == '__main__':
    out = os.path.dirname(os.path.abspath(__file__))
    g = build()
    g.to_image(32).save(os.path.join(out, 'preview_1024.png'))
    g.to_image(8).save(os.path.join(out, 'preview_32_x8.png'))

    # ---- 导出全套尺寸 ----
    export = os.path.join(os.path.dirname(out), 'export')
    os.makedirs(export, exist_ok=True)
    base = g.to_image(32)
    for s in (1024, 512, 256, 128, 64, 48, 32, 24, 16):
        if s <= 32:
            im = g.to_image(1).resize((s, s), Image.NEAREST)
        else:
            im = base.resize((s, s), Image.NEAREST)
        im.save(os.path.join(export, f'battleship-icon-{s}.png'))

    # ---- .ico（多尺寸，Windows 任务栏 / exe 图标）----
    ico = base.resize((256, 256), Image.NEAREST)
    ico.save(os.path.join(export, 'battleship.ico'),
             sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print('exported ->', export)
