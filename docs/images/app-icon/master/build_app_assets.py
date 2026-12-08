"""从 64 格像素母版导出各平台 App 图标资源。

输出到 app-assets/：
  windows/   battleship.ico（16~256 七档）、battleship-256.png（窗口图标）
  android/   mipmap-*/ic_launcher.png（48~192，传统图标）
             mipmap-*/ic_launcher_foreground.png（108~432，自适应图标前景）
             mipmap-anydpi-v26/ic_launcher.xml
             values/colors.xml
  store/     play-store-512.png
"""
import os

from PIL import Image

INK      = (0x16, 0x13, 0x0f)
INK_SOFT = (0x3f, 0x39, 0x32)
PAPER    = (0xfa, 0xf8, 0xf2)
SEAL     = (0xb0, 0x38, 0x2a)
PALETTE  = [INK, INK_SOFT, PAPER, SEAL]

HERE = os.path.dirname(os.path.abspath(__file__))
MASTER = os.path.join(HERE, 'v4_1024.png')
OUT = os.path.join(os.path.dirname(HERE), 'app-assets')

# 传统图标：Android 各密度
LEGACY = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
# 自适应图标前景：108dp 画布
FOREGROUND = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}


def quantize(im):
    """把插值产生的过渡色收回到 4 色调色板，保住像素风的硬边。"""
    im = im.convert('RGBA')
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
                continue
            best, bd = PALETTE[0], 1 << 30
            for p in PALETTE:
                d = (r - p[0]) ** 2 + (g - p[1]) ** 2 + (b - p[2]) ** 2
                if d < bd:
                    bd, best = d, p
            px[x, y] = (best[0], best[1], best[2], 255)
    return im


def resample(master, size):
    """64 的整数倍用最近邻（像素块均匀），否则插值后收色。"""
    if size % 64 == 0:
        return master.resize((size, size), Image.NEAREST)
    return quantize(master.resize((size, size), Image.LANCZOS))


def flatten_corners(im, color=PAPER):
    """把圆角外的透明区填成纸色，供自适应图标前景使用（与背景同色，无接缝）。"""
    out = Image.new('RGBA', im.size, color + (255,))
    out.paste(im, (0, 0), im)
    return out


def main():
    master = Image.open(MASTER).convert('RGBA')

    # ---------- Windows ----------
    win = os.path.join(OUT, 'windows')
    os.makedirs(win, exist_ok=True)
    master.resize((256, 256), Image.NEAREST).save(
        os.path.join(win, 'battleship.ico'),
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    master.resize((256, 256), Image.NEAREST).save(os.path.join(win, 'battleship-256.png'))
    # 多尺寸 PNG：供 Qt 用 QIcon::addFile 逐档注册，避免缩放发虚
    for s_ in (16, 24, 32, 48, 64, 128, 256):
        resample(master, s_).save(os.path.join(win, f'battleship-{s_}.png'))

    # ---------- Android 传统图标 ----------
    for dpi, size in LEGACY.items():
        p = os.path.join(OUT, 'android', f'mipmap-{dpi}')
        os.makedirs(p, exist_ok=True)
        resample(master, size).save(os.path.join(p, 'ic_launcher.png'))

    # ---------- Android 自适应图标前景 ----------
    flat = flatten_corners(master)
    for dpi, canvas in FOREGROUND.items():
        p = os.path.join(OUT, 'android', f'mipmap-{dpi}')
        os.makedirs(p, exist_ok=True)
        art = int(round(canvas * 0.66))
        layer = Image.new('RGBA', (canvas, canvas), (0, 0, 0, 0))
        sprite = resample(flat, art)
        off = (canvas - art) // 2
        layer.paste(sprite, (off, off), sprite)
        layer.save(os.path.join(p, 'ic_launcher_foreground.png'))

    # ---------- Android 自适应图标定义 ----------
    anydpi = os.path.join(OUT, 'android', 'mipmap-anydpi-v26')
    os.makedirs(anydpi, exist_ok=True)
    xml = '''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
'''
    for name in ('ic_launcher.xml', 'ic_launcher_round.xml'):
        with open(os.path.join(anydpi, name), 'w', encoding='utf-8') as f:
            f.write(xml)

    values = os.path.join(OUT, 'android', 'values')
    os.makedirs(values, exist_ok=True)
    with open(os.path.join(values, 'colors.xml'), 'w', encoding='utf-8') as f:
        f.write('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- 与图标纸底同色，自适应图标背景层 -->
    <color name="ic_launcher_background">#FAF8F2</color>
</resources>
''')

    # ---------- 商店 512 ----------
    store = os.path.join(OUT, 'store')
    os.makedirs(store, exist_ok=True)
    resample(master, 512).save(os.path.join(store, 'play-store-512.png'))

    print('assets ->', OUT)
    for root, _, files in os.walk(OUT):
        for f in sorted(files):
            p = os.path.join(root, f)
            print(' ', os.path.relpath(p, OUT), Image.open(p).size if f.endswith('.png') else '')


if __name__ == '__main__':
    main()
