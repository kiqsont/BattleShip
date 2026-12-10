import json
import os
import sys
import urllib.request
import urllib.error

REPO = "kiqsont/BattleShip"
TAG = "v1.0.1"
TOKEN = os.environ.get("GITHUB_TOKEN", "").strip()
if not TOKEN:
    print("NO TOKEN")
    sys.exit(1)

HDR = {
    "Authorization": "Bearer " + TOKEN,
    "Accept": "application/vnd.github+json",
    "X-GitHub-Api-Version": "2022-11-28",
    "User-Agent": "battleship-release-body",
}

NEW_WEB = """---

**Web 版（浏览器）**

- **在线玩**：<https://kiqsont.github.io/BattleShip/> —— 任何设备（Windows / macOS / Linux / 手机）用浏览器打开即可，无需下载。首次加载需下载约 8MB 运行时，网速慢时约一分钟（页面有加载提示）；之后走本地缓存，几秒即进。
- **Windows 离线包**：`BattleShip-1.0.1-web-win64.zip` —— 解压后双击 `BattleShip-1.0.1-web.exe`，在本机拉起临时静态服务并自动打开默认浏览器；中文字体与 canvaskit 已内置，断网可玩。
"""


def call(method, url, data=None):
    body = json.dumps(data).encode("utf-8") if data is not None else None
    h = dict(HDR)
    if body:
        h["Content-Type"] = "application/json"
    req = urllib.request.Request(url, data=body, headers=h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            return r.status, r.read()
    except urllib.error.HTTPError as e:
        return e.code, e.read()


st, raw = call("GET", f"https://api.github.com/repos/kiqsont/BattleShip/releases/tags/{TAG}")
if st != 200:
    print("GET failed", st)
    sys.exit(1)
rel = json.loads(raw)
body = rel.get("body") or ""

idx = body.find("**Web 版（浏览器）**")
if idx != -1:
    head = body[:idx].rstrip()
    if head.endswith("---"):
        head = head[:-3].rstrip()
    body = head + "\n\n" + NEW_WEB
else:
    body = body.rstrip() + "\n\n" + NEW_WEB

st2, raw2 = call("PATCH", f"https://api.github.com/repos/kiqsont/BattleShip/releases/{rel['id']}", {"body": body})
print("PATCH", st2)
if st2 == 200:
    saved = json.loads(raw2).get("body", "")
    print("正文已更新，长度", len(saved))
    print("提及 macOS:", "macOS" in saved, "| 含在线地址:", "kiqsont.github.io" in saved)
else:
    print(raw2[:400].decode("utf-8", "replace"))
