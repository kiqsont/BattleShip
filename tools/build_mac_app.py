"""组装 macOS .app bundle 并打 zip。

在 Windows 上无法 chmod 出 Unix 执行位，因此 zip 条目的 external_attr 手动写入 0755，
保证 Mac 端解压后 launcher 与可执行文件仍可运行。
"""
import os
import shutil
import stat
import time
import zipfile
from pathlib import Path

from PIL import Image

ROOT = Path(r"D:/Program/Qt/BattleShip-web")
DIST = ROOT / "dist"
MAC_OUT = DIST / "mac"
APP = MAC_OUT / "BattleShip.app"
VERSION = "1.0.1"

INFO_PLIST = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>CFBundleName</key>
\t<string>BattleShip</string>
\t<key>CFBundleDisplayName</key>
\t<string>BattleShip</string>
\t<key>CFBundleIdentifier</key>
\t<string>com.kiqsont.battleship.web</string>
\t<key>CFBundleVersion</key>
\t<string>{version}</string>
\t<key>CFBundleShortVersionString</key>
\t<string>{version}</string>
\t<key>CFBundlePackageType</key>
\t<string>APPL</string>
\t<key>CFBundleSignature</key>
\t<string>????</string>
\t<key>CFBundleExecutable</key>
\t<string>launcher</string>
\t<key>CFBundleIconFile</key>
\t<string>AppIcon</string>
\t<key>LSMinimumSystemVersion</key>
\t<string>13.0</string>
\t<key>NSHighResolutionCapable</key>
\t<true/>
</dict>
</plist>
""".format(version=VERSION)

LAUNCHER = r"""#!/bin/sh
# BattleShip Web —— macOS 启动入口
DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="$HOME/Library/Logs/BattleShipWeb.log"
mkdir -p "$HOME/Library/Logs" 2>/dev/null

case "$(uname -m)" in
  arm64) BIN="$DIR/battleship-arm64" ;;
  *)     BIN="$DIR/battleship-amd64" ;;
esac

if [ ! -f "$BIN" ]; then
  osascript -e 'display dialog "程序文件缺失，请重新解压完整压缩包后再试。" with title "BattleShip" buttons {"好"} default button 1' >/dev/null 2>&1
  exit 1
fi

# 部分解压工具会丢失执行权限，这里兜底补上
[ -x "$BIN" ] || chmod +x "$BIN" 2>/dev/null

echo "=== $(date) start ($(uname -m)) ===" >>"$LOG"
"$BIN" "$@" >>"$LOG" 2>&1 &
PID=$!
sleep 1
if ! kill -0 "$PID" 2>/dev/null; then
  osascript -e "display dialog \"启动失败，详细信息见日志：$LOG\" with title \"BattleShip\" buttons {\"好\"} default button 1" >/dev/null 2>&1
  exit 1
fi

wait "$PID"
echo "=== $(date) exit ===" >>"$LOG"
"""

README = """BattleShip Web —— macOS 版
=================================

怎么玩
------
1. 解压后把 BattleShip.app 拖到「应用程序」文件夹（可选，放哪里都能跑）；
2. 双击 BattleShip.app；
3. 会自动用默认浏览器打开游戏页面，玩完直接关标签页。

支持哪些 Mac
-------------
需要 macOS 13（Ventura）或更高版本。

Apple Silicon（M1/M2/M3/M4）与 Intel 都在同一个 .app 里，
启动脚本会自动选择对应架构，不需要你区分。

说明：程序本体是 Go 编译的静态可执行文件，不依赖任何运行库，
但 Go 1.27 生成的二进制要求系统不低于 macOS 13.0。
macOS 11 / 12 上会无法启动（不是配置问题，是二进制本身的下限）。

第一次打开被系统拦下怎么办
--------------------------
因为压缩包没有做开发者签名，首次双击可能提示「无法打开，因为无法验证开发者」。
任选一种放行：

  方式一：在 Finder 里右键 BattleShip.app → 选择「打开」→ 再点「打开」。
  方式二：打开「终端」执行（把路径换成你的实际路径）：
      xattr -cr /Applications/BattleShip.app

如果双击后完全没有反应
----------------------
任选一种：

  方式一：双击同一文件夹里的「启动游戏.command」。
          它会在「终端」里运行，能看到完整的启动信息；
          关掉那个终端窗口即停止服务。
  方式二：在终端补执行权限（路径按实际情况改）：
      chmod +x "/Applications/BattleShip.app/Contents/MacOS/launcher"
      chmod +x "/Applications/BattleShip.app/Contents/MacOS/"battleship-*
      然后重新双击 BattleShip.app。

怎么彻底退出
------------
关闭浏览器标签页只是关掉页面，本地服务仍在后台运行。要停止它：
  · 打开「活动监视器」，搜索 battleship，选中后点左上角 ⓧ 结束进程；
  · 或终端执行：pkill -f battleship-
重复双击不会启动多个实例，程序会自动复用已在运行的那个。

日志与排错
----------
  ~/Library/Logs/BattleShipWeb.log

其他说明
--------
· 纯本地离线运行，不联网、不收集任何数据、无存档。
· 推荐 Chrome / Edge；Safari 14 及以上也能正常显示。
· 版本 1.0.1
"""


def build_app() -> None:
    if APP.exists():
        shutil.rmtree(APP)
    macos_dir = APP / "Contents" / "MacOS"
    res_dir = APP / "Contents" / "Resources"
    macos_dir.mkdir(parents=True)
    res_dir.mkdir(parents=True)

    (APP / "Contents" / "Info.plist").write_text(INFO_PLIST, encoding="utf-8", newline="\n")

    launcher = macos_dir / "launcher"
    launcher.write_text(LAUNCHER, encoding="utf-8", newline="\n")
    os.chmod(launcher, 0o755)

    for name in ("battleship-arm64", "battleship-amd64"):
        src = MAC_OUT / name
        if not src.exists():
            raise SystemExit(f"缺少二进制：{src}")
        shutil.copy2(src, macos_dir / name)

    icon_src = ROOT / "build" / "web" / "icons" / "Icon-512.png"
    im = Image.open(icon_src).convert("RGB")
    im = im.resize((1024, 1024), Image.LANCZOS)
    im.save(res_dir / "AppIcon.icns")

    print("app 组装完成：", APP)
    total = sum(f.stat().st_size for f in APP.rglob("*") if f.is_file())
    print(f"  未压缩体积 {total / 1048576:.1f} MB")


EXECUTABLE_NAMES = {"launcher", "battleship-arm64", "battleship-amd64", "启动游戏.command"}

FALLBACK = r"""#!/bin/sh
# 备用启动方式：双击后会在「终端」里运行。
# 若 BattleShip.app 双击没有反应，用这个。
DIR="$(cd "$(dirname "$0")" && pwd)"
MACDIR="$DIR/BattleShip.app/Contents/MacOS"

if [ ! -d "$MACDIR" ]; then
  echo "找不到 BattleShip.app，请确认它和本文件在同一个文件夹里。"
  read -r _; exit 1
fi

case "$(uname -m)" in
  arm64) BIN="$MACDIR/battleship-arm64" ;;
  *)     BIN="$MACDIR/battleship-amd64" ;;
esac

chmod +x "$BIN" 2>/dev/null
echo "正在启动 BattleShip Web（$(uname -m)）……"
echo "游戏地址会打印在下面；关闭这个终端窗口即停止服务。"
echo
exec "$BIN" "$@"
"""


def add_entry(z: zipfile.ZipFile, full: Path, arc: str) -> None:
    st = full.stat()
    zi = zipfile.ZipInfo(arc, date_time=time.localtime(st.st_mtime)[:6])
    if full.is_dir():
        zi.external_attr = (0o40755 << 16) | 0x10
        zi.compress_type = zipfile.ZIP_STORED
        z.writestr(zi, b"")
        return
    mode = 0o755 if full.name in EXECUTABLE_NAMES else 0o644
    zi.external_attr = (mode << 16) | 0o100000
    zi.compress_type = zipfile.ZIP_STORED if full.suffix == ".icns" else zipfile.ZIP_DEFLATED
    with open(full, "rb") as fp:
        z.writestr(zi, fp.read())


def package() -> None:
    readme = MAC_OUT / "README-mac.txt"
    readme.write_text(README, encoding="utf-8", newline="\n")
    os.chmod(readme, 0o644)

    fallback = MAC_OUT / "启动游戏.command"
    fallback.write_text(FALLBACK, encoding="utf-8", newline="\n")
    os.chmod(fallback, 0o755)

    zpath = DIST / f"BattleShip-{VERSION}-web-macos.zip"
    if zpath.exists():
        zpath.unlink()
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        add_entry(z, APP, "BattleShip.app/")
        for full in sorted(APP.rglob("*")):
            arc = "BattleShip.app/" + full.relative_to(APP).as_posix()
            if full.is_dir():
                arc += "/"
            add_entry(z, full, arc)
        add_entry(z, readme, "README-mac.txt")
        add_entry(z, fallback, fallback.name)
    print(f"zip: {zpath.name}  {zpath.stat().st_size / 1048576:.1f} MB")


if __name__ == "__main__":
    build_app()
    package()
