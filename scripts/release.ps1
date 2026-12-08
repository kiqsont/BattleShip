<#
.SYNOPSIS
    把单文件 exe 发布到 GitHub Release（不依赖 gh CLI，直接走 REST API）。

.DESCRIPTION
    需要环境变量 GITHUB_TOKEN（Personal Access Token，勾选 repo 权限）。
    行为：找到或创建 tag v<Version> 的 Release → 删除同名旧资产 → 上传新资产 → 打印下载地址。
    不确定时先跑 -DryRun，只打印计划、不发请求。

.EXAMPLE
    $env:GITHUB_TOKEN = "ghp_xxx"
    .\scripts\release.ps1 -Version 1.0.1 -Notes "修复扫射遮盖的一处回归"
    .\scripts\release.ps1 -Version 1.0.1 -DryRun
#>
[CmdletBinding()]
param(
    [string]$Version = "1.0.0",
    [string]$Asset = "",
    [string]$Repo = "kiqsont/BattleShip",
    [string]$Target = "main",
    [string]$Notes = "",
    [string]$Token = $env:GITHUB_TOKEN,
    [switch]$Draft,
    [switch]$Prerelease,
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

function Write-Step($text) { Write-Host "==> $text" -ForegroundColor Cyan }
function Write-Ok($text)   { Write-Host "    $text" -ForegroundColor Green }
function Fail($text)       { Write-Host "!!  $text" -ForegroundColor Red; exit 1 }

$root = Split-Path -Parent $PSScriptRoot
$tag = "v$Version"
if (-not $Asset) {
    $Asset = Join-Path $root "dist\BattleShip-$Version-win64.exe"
}

if (-not (Test-Path $Asset)) {
    Fail "找不到产物 $Asset`n先跑 .\scripts\build_exe.ps1 -Version $Version"
}
$Asset = (Resolve-Path $Asset).Path
$assetName = Split-Path -Leaf $Asset
$sizeMb = [math]::Round((Get-Item $Asset).Length / 1MB, 2)
$hash = (Get-FileHash $Asset -Algorithm SHA256).Hash.ToLower()

if (-not $Notes) {
    $Notes = @"
从 ``$Target`` 分支源码编译（Qt 5.14.2 / MinGW 7.3 64-bit，Release）。

单文件 exe，双击即玩：运行库在启动时释放到 ``%TEMP%``，退出后自动清理。

- 大小：$sizeMb MB
- SHA-256：``$hash``
"@
}

Write-Step "发布计划"
Write-Ok "仓库   : $Repo"
Write-Ok "标签   : $tag → $Target"
Write-Ok "资产   : $assetName ($sizeMb MB)"
Write-Ok "SHA256 : $hash"
Write-Ok "草稿   : $($Draft.IsPresent)  预发布: $($Prerelease.IsPresent)"

if ($DryRun) {
    Write-Host ""
    Write-Host "DryRun：未发送任何请求。" -ForegroundColor Yellow
    exit 0
}

if (-not $Token) {
    Fail "缺少 GITHUB_TOKEN。`n请先生成 token（Settings → Developer settings → Personal access tokens，勾 repo），然后：`n  `$env:GITHUB_TOKEN = 'ghp_xxx'"
}

$headers = @{
    Authorization          = "Bearer $Token"
    Accept                 = "application/vnd.github+json"
    "X-GitHub-Api-Version" = "2022-11-28"
    "User-Agent"           = "BattleShip-release-script"
}
$apiBase = "https://api.github.com/repos/$Repo"

function Invoke-GitHub {
    param([string]$Method, [string]$Uri, $Body = $null, [switch]$AllowNotFound)
    $params = @{ Method = $Method; Uri = $Uri; Headers = $headers; ErrorAction = "Stop" }
    if ($Body) {
        $params.Body = ($Body | ConvertTo-Json -Depth 5)
        $params.ContentType = "application/json; charset=utf-8"
    }
    try {
        return Invoke-RestMethod @params
    } catch {
        $status = 0
        try { $status = [int]$_.Exception.Response.StatusCode } catch {}
        if ($status -eq 404 -and $AllowNotFound) { return $null }
        $detail = ""
        try {
            $reader = New-Object IO.StreamReader($_.Exception.Response.GetResponseStream())
            $detail = $reader.ReadToEnd()
        } catch {}
        Fail "请求失败（HTTP $status）：$Uri`n$detail"
    }
}

# ---- 1. 找到或创建 Release ----
Write-Step "查询 Release $tag"
$release = Invoke-GitHub -Method Get -Uri "$apiBase/releases/tags/$tag" -AllowNotFound
if ($release) {
    Write-Ok "已存在：#$($release.id)（$($release.name)）"
} else {
    Write-Step "创建 Release $tag"
    $release = Invoke-GitHub -Method Post -Uri "$apiBase/releases" -Body @{
        tag_name         = $tag
        target_commitish = $Target
        name             = "BattleShip $tag"
        body             = $Notes
        draft            = [bool]$Draft
        prerelease       = [bool]$Prerelease
    }
    Write-Ok "已创建：#$($release.id)"
}

# ---- 2. 覆盖同名资产 ----
$assets = Invoke-GitHub -Method Get -Uri "$apiBase/releases/$($release.id)/assets"
foreach ($existing in $assets) {
    if ($existing.name -eq $assetName) {
        Write-Step "删除旧资产 $assetName"
        Invoke-GitHub -Method Delete -Uri "$apiBase/releases/assets/$($existing.id)" | Out-Null
        Write-Ok "已删除"
    }
}

# ---- 3. 上传 ----
Write-Step "上传 $assetName"
$uploadUri = "https://uploads.github.com/repos/$Repo/releases/$($release.id)/assets?name=$assetName"
$result = Invoke-RestMethod -Method Post -Uri $uploadUri -Headers $headers -InFile $Asset `
    -ContentType "application/octet-stream" -TimeoutSec 600
Write-Ok "上传完成，$([math]::Round($result.size / 1MB, 2)) MB"

Write-Host ""
Write-Host "Release 页面：$($release.html_url)" -ForegroundColor Green
Write-Host "直接下载    ：$($result.browser_download_url)" -ForegroundColor Green
Write-Host "SHA-256     ：$hash"
