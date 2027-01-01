# Apple Box（Toonflow 版桌面程式）：找到它、打開它（Windows）。2027-01-01 F2 從舊畫布改過來。
# 順序：開著（127.0.0.1 固定 MCP 埠回 Apple Box 的配對入口）→ 不再啟動一次（Windows 版沒有單實例鎖），請他自己切過去；
#       有裝 → 開程式；都沒有 → 印下載網址（平台 /config 有就用，沒有給教學頁）。
# 輸出一行一欄：STATUS=running|installed|missing、PORT=／ORCA=on|off（開著時）、APP=／DOWNLOAD=／GUIDE=、ACTION=launch-app|none、HINT=switch、SKIP=（不認的安裝與原因，可多行）、（DRY=1）。結束碼一律 0。
# 只讀：不寫檔、不改登錄、不送金鑰；不讀 Toonflow 資料夾裡的檔（MCP 執行狀態檔裡有內部金鑰）。
#
# 「有裝」照 Toonflow 安裝程式的實際長相（apps/desktop/installer/installer.nsi、packages/i18n/src/brand.ts）：
#   預設 %LOCALAPPDATA%\cc.applebox.desktop\stable（安裝畫面可改目錄）、HKCU\...\Uninstall\cc.applebox.desktop.stable 的 appleboxInstallDirectory、
#   安裝根有識別檔 applebox.ini（[application] identifier=cc.applebox.desktop）、捷徑指 app\Resources\app\startupLauncher.exe。
#   登錄說的目錄也一定要有識別檔（identifier 對）＋啟動檔才算。
# 0101 資安低-1：
#   - 只認 %LOCALAPPDATA% 底下（預設位置、Programs 或 Uninstall 鍵指到的使用者路徑）；共用或其他目錄（C:\AppleBox、C:\Users\Public…）別的帳號可能換得掉啟動檔 → 不認、印 SKIP 原因。
#     從 %LOCALAPPDATA% 到安裝根之間有連結（junction／symlink）也不認（可能指到外面）。
#   - 啟動前核一致：app\Resources\version.json 的 identifier＝applebox.ini 的 identifier＝cc.applebox.desktop，applebox.ini 的 installDirectory（有寫的話）＝實際位置。
#   - 不驗程式簽章（目前發的安裝包沒有 Authenticode 簽章，記已知限制；正式版有簽章後再加）。
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Product = 'Apple Box'
$AppId = 'cc.applebox.desktop'
$InstallSub = "$AppId\stable"
$UninstallKey = "Microsoft\Windows\CurrentVersion\Uninstall\$AppId.stable"
$Launcher = 'app\Resources\app\startupLauncher.exe'
$Dry = $env:APPLEBOX_CANVAS_DRY -eq '1'
# Toonflow 的固定 MCP 埠：預設 10588，被佔就往後試 31 個（10588～10619）
$ProbePorts = 10588..10619
$Base = 'https://applebox.cc'
$Roots = @($env:LOCALAPPDATA)
$RegRoot = 'HKCU:\Software'
$UserRoot = $env:LOCALAPPDATA
# >>> DRY 測試覆寫（只有 APPLEBOX_CANVAS_DRY=1 才讀；正式跑一律用上面的固定值）
if ($Dry) {
  if ($env:APPLEBOX_CANVAS_PORT) { $ProbePorts = @([int]$env:APPLEBOX_CANVAS_PORT) }
  if ($env:APPLEBOX_BASE_URL) { $Base = $env:APPLEBOX_BASE_URL.TrimEnd('/') }
  if ($env:APPLEBOX_CANVAS_SEARCH_DIRS) { $Roots = @($env:APPLEBOX_CANVAS_SEARCH_DIRS -split ';' | Where-Object { $_ }) }
  if ($env:APPLEBOX_CANVAS_REG_ROOT) { $RegRoot = $env:APPLEBOX_CANVAS_REG_ROOT }
  if ($env:APPLEBOX_CANVAS_USER_ROOT) { $UserRoot = $env:APPLEBOX_CANVAS_USER_ROOT }
}
# <<< DRY 測試覆寫
$Guide = "$Base/lightcraft#/canvas-guide"

function Out-Field([string]$k, [string]$v) { [Console]::Out.WriteLine("$k=$v") }

# 1) 開著嗎：固定 MCP 埠的 GET /api/orca/pair 回 app=applebox-toonflow（允許 Orca 連線開）或 status=disabled（關）。別的程式佔了埠不算
function Find-Running {
  $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
  if (-not (Test-Path -LiteralPath $curl)) { return $null }
  foreach ($p in $ProbePorts) {
    $body = (& $curl -s -m 2 --noproxy '*' "http://127.0.0.1:$p/api/orca/pair" 2>$null | Out-String)
    if ($body -match '"app"\s*:\s*"applebox-toonflow"') { return @{ port = $p; orca = 'on' } }
    if ($body -match '"status"\s*:\s*"disabled"' -and $body -match 'Orca') { return @{ port = $p; orca = 'off' } }
  }
  return $null
}

$script:Skips = @()
function Add-Skip([string]$why) { $script:Skips += $why }
function Get-Norm([string]$p) { try { return ([System.IO.Path]::GetFullPath($p)).TrimEnd('\') } catch { return '' } }

# 安裝根在 %LOCALAPPDATA% 底下、中間沒有連結（0101 資安低-1）
function Test-UserPath([string]$dir) {
  $root = Get-Norm $UserRoot
  $full = Get-Norm $dir
  if (-not $root -or -not $full) { return $false }
  if (-not $full.StartsWith($root + '\', [System.StringComparison]::OrdinalIgnoreCase)) { return $false }
  $cur = $full
  while ($cur.Length -gt $root.Length) {
    $it = Get-Item -LiteralPath $cur -Force -ErrorAction SilentlyContinue
    if (-not $it -or ($it.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { return $false }
    $cur = Split-Path -Parent $cur
  }
  return $true
}

# 安裝根：要有 applebox.ini（[application] identifier=cc.applebox.desktop）＋啟動檔；
# 0101 資安低-1：還要在 %LOCALAPPDATA% 底下，而且 version.json／applebox.ini 對得上
function Test-InstallDir([string]$dir) {
  if (-not $dir) { return $null }
  $ini = Join-Path $dir 'applebox.ini'
  $exe = Join-Path $dir $Launcher
  if (-not (Test-Path -LiteralPath $ini -PathType Leaf) -or -not (Test-Path -LiteralPath $exe -PathType Leaf)) { return $null }
  $id = ''
  $instDir = ''
  $sec = ''
  foreach ($l in (Get-Content -LiteralPath $ini -Encoding UTF8)) {
    $t = "$l".Trim()
    if ($t -match '^\[(.+)\]$') { $sec = $Matches[1]; continue }
    if ($sec -eq 'application' -and $t -match '^identifier\s*=\s*(.+)$') { $id = $Matches[1].Trim() }
    if ($sec -eq 'application' -and $t -match '^installDirectory\s*=\s*(.+)$') { $instDir = $Matches[1].Trim() }
  }
  if ($id -ne $AppId) { return $null }
  $full = Get-Norm $dir
  if (-not (Test-UserPath $dir)) { Add-Skip "安裝位置不在你的使用者資料夾（%LOCALAPPDATA%）底下、或中間有連結，別的帳號可能換得掉啟動檔，不幫你開：$full"; return $null }
  $vj = Join-Path $dir 'app\Resources\version.json'
  $v = $null
  try { $v = [System.IO.File]::ReadAllText($vj, [System.Text.Encoding]::UTF8) | ConvertFrom-Json } catch { $v = $null }
  if (-not $v) { Add-Skip "安裝不完整：找不到或讀不懂 app\Resources\version.json，不幫你開：$full"; return $null }
  if ("$($v.identifier)" -ne $AppId) { Add-Skip "安裝檔案對不上：version.json 的識別名不是 $AppId，不幫你開：$full"; return $null }
  if ($instDir -and ((Get-Norm $instDir) -ine $full)) { Add-Skip "安裝檔案對不上：applebox.ini 寫的安裝位置跟實際位置不同，不幫你開：$full"; return $null }
  return [System.IO.Path]::GetFullPath($exe)
}

# 2) 有裝嗎：先看我們自己的 Uninstall 鍵（DisplayName 完全相等），再看預設資料夾
function Find-App {
  $un = Get-ItemProperty -LiteralPath "$RegRoot\$UninstallKey" -ErrorAction SilentlyContinue
  if ($un -and ("$($un.DisplayName)" -eq $Product) -and $un.appleboxInstallDirectory) {
    $exe = Test-InstallDir "$($un.appleboxInstallDirectory)"
    if ($exe) { return $exe }
  }
  foreach ($r in $Roots) {
    if (-not $r) { continue }
    $exe = Test-InstallDir (Join-Path $r $InstallSub)
    if ($exe) { return $exe }
  }
  return $null
}

# 3) 下載網址：平台 /lightcraft/api/config 的 canvas.download_url_win。
#    只收 https，主機只准 github.com（路徑 /<owner>/<repo>/releases/…）或跟平台同一台；其他一律給教學頁
function Test-DownloadUrl([string]$u) {
  try { $x = [System.Uri]$u } catch { return $false }
  if (-not $x.IsAbsoluteUri -or $x.Scheme -ne 'https') { return $false }
  $baseHost = ([System.Uri]$Base).Host
  if ($x.Host -ieq 'github.com') { return $x.AbsolutePath -match '^/[^/]+/[^/]+/releases/' }
  return $x.Host -ieq $baseHost
}
function Get-Download {
  try {
    $c = Invoke-RestMethod -Uri "$Base/lightcraft/api/config" -TimeoutSec 3 -UseBasicParsing
    $u = "$($c.canvas.download_url_win)"
    if ($u -and (Test-DownloadUrl $u)) { return $u }
  } catch { }
  return $Guide
}

$app = Find-App
$run = Find-Running
foreach ($s in $script:Skips) { Out-Field 'SKIP' $s }
if ($run) {
  # 使用者定維持 app（12/02）：不用瀏覽器開。Windows 版沒有單實例鎖，再啟動一次會多開一份 → 不啟動，請他從工作列切過去
  Out-Field 'STATUS' 'running'
  Out-Field 'PORT' "$($run.port)"
  Out-Field 'ORCA' $run.orca
  if ($app) { Out-Field 'APP' $app } else { Out-Field 'GUIDE' $Guide }
  Out-Field 'ACTION' 'none'
  if ($app) { Out-Field 'HINT' 'switch' }
  if ($Dry) { Out-Field 'DRY' '1' }
  exit 0
}
if ($app) {
  Out-Field 'STATUS' 'installed'
  Out-Field 'APP' $app
  Out-Field 'ACTION' 'launch-app'
  if ($Dry) { Out-Field 'DRY' '1' } else { Start-Process -FilePath $app }
  exit 0
}
Out-Field 'STATUS' 'missing'
Out-Field 'DOWNLOAD' (Get-Download)
Out-Field 'GUIDE' $Guide
Out-Field 'ACTION' 'none'
if ($Dry) { Out-Field 'DRY' '1' }
exit 0
