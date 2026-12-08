<#
.SYNOPSIS
    把当前项目编译并打包成一个独立的单文件 exe（不依赖 Qt、不依赖任何 DLL）。

.DESCRIPTION
    流程：CMake Release 构建 → windeployqt 收集运行库 → 生成负载包 →
    windres 把负载编进 Win32 启动器 → 输出 dist\BattleShip-<version>-win64.exe。
    生成的 exe 双击后会把运行库释放到 %TEMP%，退出时自动清理。

.EXAMPLE
    .\scripts\build_exe.ps1
    .\scripts\build_exe.ps1 -Version 1.0.1 -QtDir "D:\Qt\5.14.2\mingw73_64"
#>
[CmdletBinding()]
param(
    [string]$Version = "1.0.0",
    [string]$QtDir = $env:QTDIR,
    [string]$MingwDir = "",
    [switch]$KeepStage
)

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Write-Step($text) { Write-Host "==> $text" -ForegroundColor Cyan }
function Write-Ok($text)   { Write-Host "    $text" -ForegroundColor Green }
function Fail($text)       { Write-Host "!!  $text" -ForegroundColor Red; exit 1 }

$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
    # ---- 0. 工具链 ----
    Write-Step "检查工具链"

    if (-not $QtDir) {
        $guess = @(
            "D:\Qt\5.14.2\mingw73_64",
            "C:\Qt\5.14.2\mingw73_64",
            "D:\QT\5.14.2\mingw73_64"
        ) | Where-Object { Test-Path (Join-Path $_ "bin\windeployqt.exe") } | Select-Object -First 1
        if ($guess) { $QtDir = $guess }
    }
    if (-not $QtDir -or -not (Test-Path (Join-Path $QtDir "bin\windeployqt.exe"))) {
        Fail "找不到 Qt：请用 -QtDir 指定，例如 -QtDir D:\Qt\5.14.2\mingw73_64（需要 windeployqt.exe）"
    }
    $QtDir = (Resolve-Path $QtDir).Path

    # 架构必须和 Qt 对齐：Qt 目录叫 mingw73_64 就只用 *_64 的 MinGW，混用会报 undefined reference
    $qtLeaf = Split-Path $QtDir -Leaf
    $bits = "64"
    if ($qtLeaf -match "_(32|64)$") { $bits = $Matches[1] }

    if (-not $MingwDir) {
        $qtRoot = Split-Path -Parent (Split-Path -Parent $QtDir)
        $candidates = @()
        $toolsDir = Join-Path $qtRoot "Tools"
        if (Test-Path $toolsDir) {
            $candidates += Get-ChildItem $toolsDir -Directory -Filter "mingw*" |
                Where-Object { $_.Name -match "_$bits$" -and (Test-Path (Join-Path $_.FullName "bin\g++.exe")) } |
                Sort-Object Name -Descending |
                Select-Object -ExpandProperty FullName
        }
        $candidates += @("D:\Qt\Tools\mingw730_64", "C:\Qt\Tools\mingw730_64")
        $MingwDir = $candidates | Where-Object {
            $_ -and (Test-Path (Join-Path $_ "bin\g++.exe")) -and ((Split-Path $_ -Leaf) -match "_$bits$")
        } | Select-Object -First 1
    }
    if (-not $MingwDir -or -not (Test-Path (Join-Path $MingwDir "bin\g++.exe"))) {
        Fail "找不到 $bits 位 MinGW：请用 -MingwDir 指定，例如 -MingwDir D:\Qt\Tools\mingw730_64"
    }
    $MingwDir = (Resolve-Path $MingwDir).Path

    $machine = & (Join-Path $MingwDir "bin\g++.exe") -dumpmachine
    if ($LASTEXITCODE -ne 0 -or ($bits -eq "64" -and $machine -notmatch "x86_64")) {
        Fail "MinGW 架构与 Qt 不匹配（g++ 目标是 $machine，Qt 需要 $bits 位）"
    }

    $cmake = (Get-Command cmake -ErrorAction SilentlyContinue).Source
    if (-not $cmake) { Fail "找不到 cmake，请先安装并加入 PATH" }

    $env:Path = "$MingwDir\bin;$QtDir\bin;$env:Path"
    Write-Ok "Qt    $QtDir"
    Write-Ok "MinGW $MingwDir ($machine)"
    Write-Ok "版本  $Version"

    # ---- 1. Release 构建 ----
    Write-Step "编译 Release"
    $buildDir = Join-Path $root "build\release-exe"
    $cache = Join-Path $buildDir "CMakeCache.txt"
    if (Test-Path $cache) {
        $cached = Select-String -Path $cache -Pattern "CMAKE_CXX_COMPILER:FILEPATH" -SimpleMatch |
                  Select-Object -First 1
        # CMake 缓存里写的是正斜杠，先统一再比，避免每次都误判成"编译器变了"
        $cachedLine = if ($cached) { $cached.Line.Replace('/', '\') } else { "" }
        if ($cachedLine -and $cachedLine -notlike "*$MingwDir*") {
            Write-Ok "编译器变了，清掉旧缓存重新配置"
            Remove-Item $buildDir -Recurse -Force
        }
    }

    & $cmake -S $root -B $buildDir -G "MinGW Makefiles" -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$QtDir"
    if ($LASTEXITCODE -ne 0) { Fail "CMake 配置失败" }

    & $cmake --build $buildDir --target BattleShip -j 8
    if ($LASTEXITCODE -ne 0) { Fail "编译失败" }

    $appExe = Join-Path $buildDir "BattleShip.exe"
    if (-not (Test-Path $appExe)) { Fail "没有找到产物 $appExe" }
    Write-Ok "BattleShip.exe $([math]::Round((Get-Item $appExe).Length / 1MB, 2)) MB"

    # ---- 2. 收集运行库 ----
    Write-Step "windeployqt 收集运行库"
    $stage = Join-Path $root "build\sfx\stage"
    if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
    New-Item -ItemType Directory -Path $stage -Force | Out-Null
    Copy-Item $appExe $stage

    # 这里刻意不加 --release：这套 Qt 的插件被 windeployqt 判成 debug，
    # 指定 --release 反而会报 "Unable to find the platform plugin"。
    & (Join-Path $QtDir "bin\windeployqt.exe") --no-translations --no-system-d3d-compiler --no-opengl-sw --compiler-runtime (Join-Path $stage "BattleShip.exe")
    if ($LASTEXITCODE -ne 0) { Fail "windeployqt 失败" }

    foreach ($junk in @("opengl32sw.dll", "d3dcompiler_47.dll", "translations", "*.pdb")) {
        $junkPath = Join-Path $stage $junk
        if (Test-Path $junkPath) { Remove-Item $junkPath -Recurse -Force }
    }
    if (-not (Test-Path (Join-Path $stage "platforms\qwindows.dll"))) {
        Fail "运行库不完整：缺少 platforms\qwindows.dll"
    }

    # ---- 3. 打包负载 ----
    Write-Step "生成负载包"
    $sfxDir = Join-Path $root "build\sfx"
    $payload = Join-Path $sfxDir "payload.bin"
    $files = Get-ChildItem $stage -Recurse -File | Sort-Object FullName

    $stream = [IO.File]::Create($payload)
    $writer = New-Object IO.BinaryWriter($stream)
    try {
        $writer.Write([Text.Encoding]::ASCII.GetBytes("BSSFX001"))
        $writer.Write([uint32]$files.Count)
        foreach ($file in $files) {
            $relative = $file.FullName.Substring($stage.Length + 1)
            $nameBytes = [Text.Encoding]::UTF8.GetBytes($relative)
            $writer.Write([uint32]$nameBytes.Length)
            $writer.Write($nameBytes)
            $writer.Write([uint64]$file.Length)
            $writer.Write([IO.File]::ReadAllBytes($file.FullName))
        }
    } finally {
        $writer.Dispose()
        $stream.Dispose()
    }
    Write-Ok "$($files.Count) 个文件，负载 $([math]::Round((Get-Item $payload).Length / 1MB, 2)) MB"

    # ---- 4. 编进启动器 ----
    Write-Step "生成单文件 exe"
    # 资源 ID 必须和 launcher.cpp 里的 kPayloadResId 一致（数字 1）
    # 同批把应用图标编进启动器：资源管理器 / 任务栏看到的就是这个 exe
    $iconSrc = Join-Path $root "resources\icon\battleship.ico"
    if (-not (Test-Path $iconSrc)) { Fail "缺少图标文件 resources\icon\battleship.ico" }
    Copy-Item $iconSrc (Join-Path $sfxDir "battleship.ico") -Force
    @('1 RCDATA "payload.bin"', 'IDI_ICON1 ICON "battleship.ico"') |
        Set-Content -Path (Join-Path $sfxDir "payload.rc") -Encoding ASCII
    $resObj = Join-Path $sfxDir "payload_res.o"

    Push-Location $sfxDir
    try {
        & (Join-Path $MingwDir "bin\windres.exe") payload.rc -O coff -o payload_res.o
        if ($LASTEXITCODE -ne 0) { Fail "windres 编译资源失败" }
    } finally {
        Pop-Location
    }

    $distDir = Join-Path $root "dist"
    New-Item -ItemType Directory -Path $distDir -Force | Out-Null
    $target = Join-Path $distDir "BattleShip-$Version-win64.exe"

    & (Join-Path $MingwDir "bin\g++.exe") (Join-Path $root "tools\sfx\launcher.cpp") $resObj -o $target -municode -mwindows -O2 -static -static-libgcc -static-libstdc++ -s
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $target)) { Fail "链接单文件 exe 失败" }

    $info = Get-Item $target
    $hash = (Get-FileHash $target -Algorithm SHA256).Hash.ToLower()
    Write-Host ""
    Write-Host "完成 $target" -ForegroundColor Green
    Write-Host ("大小 {0} MB" -f [math]::Round($info.Length / 1MB, 2))
    Write-Host "SHA-256 $hash"
    Write-Host ""
    Write-Host "拷到任意 Windows 双击即可运行（首次启动解包到 %TEMP%，约 1-2 秒）。"

    if (-not $KeepStage) {
        Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    }
} finally {
    Pop-Location
}
