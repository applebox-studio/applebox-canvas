# Apple Box 桌面程式一鍵安裝（Windows）。1202 施工4 起；2027-01-01 F2 改裝 Toonflow 版 Apple Box。
# 四步：1 下載＋核 sha256 → 2 執行安裝檔（只裝給目前這個帳號，不跳 UAC）→ 3 連線（用帳號登入，這步只印提醒）→ 4 打開（叫既有 find-canvas）。
# 規矩：下載網址與 sha256 寫死在這一版（不從網站、不從平台讀）；sha 不對就刪檔、停，不重試、不換網址。
#       不提權、不動系統的安全設定；暫存檔放 %TEMP%，結束一律刪。
# 輸出一行一欄：STEP=…、RESULT=…、MESSAGE=…（白話）。成功結束碼 0。
# 用法：powershell.exe -NoProfile -ExecutionPolicy Bypass -File install-canvas.ps1              正式裝
#       ... -File install-canvas.ps1 -PrintPlan     只印要連的網址和 sha256，不下載
#       ... -File install-canvas.ps1 -CheckOnly     下載＋核 sha256＋看下載標記，不執行安裝檔（本機測試用）
param([switch]$PrintPlan, [switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Product = 'Apple Box'
# >>> 發行設定（只有這一段；跟 install-canvas.sh 同一組）
# 頻道：beta＝測試倉庫的固定 tag（每次覆蓋）；stable＝正式倉庫（G3 才切：把 $Channel 改 stable、填 $StableTag 與正式版的 $Sha256）
$Channel = 'beta'
$BetaRepo = 'applebox-studio/applebox-desktop-beta'
$BetaTag = 'applebox-beta'
$StableRepo = 'applebox-studio/applebox-desktop'
$StableTag = ''
$File = 'AppleBox-win-x64-Setup.exe'
$Sha256 = 'e517bf75429eeefb28ce842a412d04be935af2293d33379f417eef6ac3728713'
# <<< 發行設定
$Repo = if ($Channel -eq 'stable') { $StableRepo } else { $BetaRepo }
$Tag = if ($Channel -eq 'stable') { $StableTag } else { $BetaTag }
$Url = "https://github.com/$Repo/releases/download/$Tag/$File"
$Guide = 'https://applebox.cc/lightcraft#/canvas-guide'
$Proto = '=https'
# Toonflow 的固定 MCP 埠：預設 10588，被佔就往後試 31 個（Toonflow apps/server/src/utils/mcp/runtime.ts、control.ts）
$ProbePorts = 10588..10619
$TmpParent = $env:TEMP
$Dry = $env:APPLEBOX_CANVAS_DRY -eq '1'
$Find = Join-Path $PSScriptRoot '..\..\canvas\scripts\find-canvas.ps1'

function Out-Field([string]$k, [string]$v) { [Console]::Out.WriteLine("$k=$v") }
function Stop-Install([string]$result, [string]$msg, [int]$code = 1) {
  Out-Field 'RESULT' $result
  Out-Field 'MESSAGE' $msg
  throw [System.OperationCanceledException]::new("$code")
}

# >>> 乾跑覆寫（只有 APPLEBOX_CANVAS_DRY=1 才讀；乾跑核完 sha 就停，一律不執行、不打開）
if ($Dry) {
  if ($env:APPLEBOX_INSTALL_URL) {
    # 只准 http://127.0.0.1:<數字埠>/<路徑>：真的解析主機（資安 P9 低-2：127.0.0.1:1@example.com 的主機是 example.com），
    # 另外不准 @、反斜線、空白，埠後面一定要接 /
    $u = $env:APPLEBOX_INSTALL_URL
    $x = $null
    $portPart = if ($u.StartsWith('http://127.0.0.1:')) { $u.Substring('http://127.0.0.1:'.Length) } else { '' }
    $okDry = $u.StartsWith('http://127.0.0.1:') -and ($u -notmatch '[@\\\s]') -and ($portPart -match '^[0-9]{1,5}/') -and
      [System.Uri]::TryCreate($u, [System.UriKind]::Absolute, [ref]$x) -and $x.Scheme -eq 'http' -and $x.Host -eq '127.0.0.1' -and -not $x.UserInfo
    if ($okDry) { $Url = $u; $Proto = '=http' }
    else { Out-Field 'RESULT' 'bad-dry-url'; Out-Field 'MESSAGE' '乾跑網址只准本機 127.0.0.1，不認，停止'; exit 3 }
  }
  if ($env:APPLEBOX_INSTALL_SHA256) { $Sha256 = $env:APPLEBOX_INSTALL_SHA256 }
  if ($env:APPLEBOX_INSTALL_TMP) { $TmpParent = $env:APPLEBOX_INSTALL_TMP }
  if ($env:APPLEBOX_CANVAS_PORT) { $ProbePorts = @([int]$env:APPLEBOX_CANVAS_PORT) }
}
# <<< 乾跑覆寫

# 使用者名稱有中文時 %TEMP% 會是 8.3 短路徑（像 C:\Users\AB0161~1\...），Remove-Item 認不得 → 先轉成長路徑
try { $TmpParent = (Get-Item -LiteralPath $TmpParent).FullName } catch { }

if ($PrintPlan) {
  Out-Field 'CHANNEL' $Channel
  Out-Field 'URL' $Url
  Out-Field 'SHA256' $Sha256
  exit 0
}

# Apple Box（Toonflow 版）開著嗎：固定 MCP 埠的 GET /api/orca/pair 回 app=applebox-toonflow（開關開）或 status=disabled（開關關）。
# 只連 127.0.0.1、不帶任何秘密；不讀 Toonflow 資料夾裡的檔案
function Test-Running {
  $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
  if (-not (Test-Path -LiteralPath $curl)) { return $false }
  foreach ($p in $ProbePorts) {
    $body = (& $curl -s -m 2 --noproxy '*' "http://127.0.0.1:$p/api/orca/pair" 2>$null | Out-String)
    if ($body -match '"app"\s*:\s*"applebox-toonflow"' -or ($body -match '"status"\s*:\s*"disabled"' -and $body -match 'Orca')) { return $true }
  }
  return $false
}

$work = $null
$exitCode = 0
try {
  if ($Channel -eq 'stable' -and -not $StableTag) { Stop-Install 'not-released' "正式版還沒發，請到教學頁下載：$Guide" }
  # 0) 開著就先停：開著的程式換不了檔案
  if (Test-Running) { Stop-Install 'canvas-running' 'Apple Box 現在開著，請先關掉（右上角 ×，再到右下角圖示按結束），再叫我裝一次' 2 }

  # 1) 下載＋核 sha256（用 Windows 內建的 curl.exe，只准 https、不重試）
  Out-Field 'STEP' "download CHANNEL=$Channel URL=$Url"
  $curl = Join-Path $env:SystemRoot 'System32\curl.exe'
  if (-not (Test-Path -LiteralPath $curl)) { Stop-Install 'no-curl' "這台 Windows 沒有內建 curl（Windows 10 1803 以前），請改到教學頁下載安裝：$Guide" }
  $work = Join-Path $TmpParent ('applebox-install-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $work | Out-Null
  $exe = Join-Path $work $File
  & $curl -fsSL --proto $Proto --max-redirs 5 -m 900 -o $exe $Url
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe)) {
    Stop-Install 'download-failed' '下載失敗（網路或 GitHub 連不上），停止安裝；不會自動重試'
  }
  $got = (Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant()
  if ($got -ne $Sha256) {
    Remove-Item -LiteralPath $exe -Force
    Out-Field 'STEP' 'verify MISMATCH'
    Stop-Install 'sha-mismatch' "檔案跟公布的不一樣，停止安裝。下載的檔案已經刪掉，不會重試、不會換網址。請到教學頁回報：$Guide"
  }
  Out-Field 'STEP' "verify SHA256=$got OK"
  # 只看、不改：有沒有「從網路下載」的標記（給測試記錄用）
  $motw = $null -ne (Get-Item -LiteralPath $exe -Stream * -ErrorAction SilentlyContinue | Where-Object { $_.Stream -eq 'Zone.Identifier' })
  Out-Field 'MOTW' $(if ($motw) { 'yes' } else { 'no' })
  if ($Dry) { Out-Field 'RESULT' 'dry-ok'; Out-Field 'MESSAGE' '乾跑：核對過了，不執行、不打開'; return }
  if ($CheckOnly) { Out-Field 'RESULT' 'check-ok'; Out-Field 'MESSAGE' '只核對：下載和 sha256 都對，沒有執行安裝檔'; return }

  # 2) 安裝：執行安裝檔（裝到 %LOCALAPPDATA%\cc.applebox.desktop\stable、只寫 HKCU，不跳 UAC；安裝畫面要客人自己按）
  Out-Field 'STEP' 'install'
  # 不用 -Wait（資安 P9 觀-1）：Windows PowerShell 5.1 的 -Wait 會等整棵子程序樹，安裝檔裝完可能自己開程式，
  # 會卡到客人關掉程式才往下。改成只等安裝程序本身；先讀一次 Handle，之後 ExitCode 才讀得到
  $p = Start-Process -FilePath $exe -PassThru
  $null = $p.Handle
  $p.WaitForExit()
  if ($p.ExitCode -ne 0) { Stop-Install 'install-failed' "安裝檔沒有裝完（結束碼 $($p.ExitCode)，按了取消也會這樣），停止；暫存檔已刪" }
  Out-Field 'STEP' 'install OK'

  # 3) 連線：Apple Box 用帳號登入，不用帶金鑰；這步只印提醒
  Out-Field 'STEP' 'key SKIP'
  Out-Field 'MESSAGE_KEY' '打開 Apple Box 後，到「設定 › Apple Box 帳號」按「登入 Apple Box 帳號」，在瀏覽器核對確認碼一樣再按「確認連接」，回到程式就連上了（不用貼金鑰）'

  # 4) 打開：叫既有 find-canvas（開著就不動，沒開就啟動）
  Out-Field 'STEP' 'open'
  Start-Sleep -Seconds 3
  $res = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $Find 2>&1 | Out-String
  foreach ($l in ($res -split "`r?`n")) { if ($l) { [Console]::Out.WriteLine("FIND_$l") } }
  if ($res -match 'STATUS=(installed|running)') {
    Out-Field 'RESULT' 'installed'
    Out-Field 'MESSAGE' "裝好了（$Channel 頻道），Apple Box 正在打開"
  } else {
    Stop-Install 'installed-not-found' "裝完了，但找不到剛裝的程式；請從桌面或開始功能表打開「$Product」"
  }
} catch [System.OperationCanceledException] {
  $exitCode = [int]$_.Exception.Message
} catch {
  Out-Field 'RESULT' 'error'
  Out-Field 'MESSAGE' "安裝中斷：$($_.Exception.Message)"
  $exitCode = 1
} finally {
  if ($work -and (Test-Path -LiteralPath $work)) { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}
exit $exitCode
