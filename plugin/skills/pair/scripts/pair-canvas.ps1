# Apple Box（Toonflow 版桌面程式）：外掛一行配對（Windows）。2027-01-01 F2 從舊畫布改過來，配對走 Toonflow g9 #31。
# 用 Apple Box「設定 › Orca 連線」的 6 位數配對碼（60 秒、一次性）換一把連線密碼（tfo_…），寫進 ~/.applebox-canvas，再登記到 Claude Code（使用者層）或 Codex。
# 入口在 Toonflow 的固定 MCP 埠（預設 10588、被佔就往後 31 個）：GET /api/orca/pair 認人、POST /api/orca/pair 換密碼、/api/orca/mcp 是畫布工具。
# 用法：powershell.exe -NoProfile -ExecutionPolicy Bypass -File pair-canvas.ps1 <配對碼> [claude|codex]
# 輸出一行一欄：STATUS=paired|bad-format|bad-code|paused|off|no-canvas|not-mine|refused|full|retry|failed|error、MSG=（not-mine）、LEFT=／LEFT_S=／STOPPED=1、REGISTERED=claude|codex|failed、PROFILE_LINE=（Codex）、（DRY=1）。結束碼一律 0。
# 連線密碼只寫進 ~/.applebox-canvas/orca-token（icacls 只給本人）：不印到畫面、不放命令列、不寫專案設定（Claude Code 走 headersHelper，Codex 走環境變數）。
param([string]$Code = '', [string]$Target = 'claude')
$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$Code = ($Code -replace '\D', '')
if ($Target -ne 'codex') { $Target = 'claude' }
$Dry = $env:APPLEBOX_CANVAS_DRY -eq '1'
# Toonflow 的固定 MCP 埠：預設 10588，被佔就往後試 31 個（10588～10619）
$ProbePorts = 10588..10619
$HomeDir = $HOME
$ClaudeBin = 'claude'
$CodexBin = 'codex'
$IcaclsBin = Join-Path $env:SystemRoot 'System32\icacls.exe'
# 0101 資安中-1：埠上的程序要是「目前使用者自己開的」而且程式名在 Toonflow 白名單（Apple Box 的 MCP 埠由 bun 聽）
$OwnerNames = @('bun')
$NotMine = @()
# >>> DRY 測試覆寫（只有 APPLEBOX_CANVAS_DRY=1 才讀；正式跑一律用上面的固定值）
if ($Dry) {
  if ($env:APPLEBOX_CANVAS_PORT) { $ProbePorts = @([int]$env:APPLEBOX_CANVAS_PORT) }
  if ($env:APPLEBOX_CANVAS_HOME) { $HomeDir = $env:APPLEBOX_CANVAS_HOME }
  if ($env:APPLEBOX_CANVAS_CLAUDE) { $ClaudeBin = $env:APPLEBOX_CANVAS_CLAUDE }
  if ($env:APPLEBOX_CANVAS_CODEX) { $CodexBin = $env:APPLEBOX_CANVAS_CODEX }
  if ($env:APPLEBOX_CANVAS_ICACLS) { $IcaclsBin = $env:APPLEBOX_CANVAS_ICACLS }
  if ($env:APPLEBOX_CANVAS_PORTS) { $ProbePorts = @($env:APPLEBOX_CANVAS_PORTS -split ',' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ }) }
  if ($env:APPLEBOX_CANVAS_OWNER_NAMES) { $OwnerNames += @($env:APPLEBOX_CANVAS_OWNER_NAMES -split ',' | Where-Object { $_ -match '^[A-Za-z0-9._-]+$' }) }
  # 模擬「同機別的使用者的程序」：列的埠一律當成不是自己的（這台只有一個帳號，測不到真的別人）
  if ($env:APPLEBOX_CANVAS_NOT_MINE) { $NotMine = @($env:APPLEBOX_CANVAS_NOT_MINE -split ',' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ }) }
}
# <<< DRY 測試覆寫
$Dir = Join-Path $HomeDir '.applebox-canvas'
$Utf8 = New-Object System.Text.UTF8Encoding $false
$Utf8Bom = New-Object System.Text.UTF8Encoding $true

function Out-Field([string]$k, [string]$v) { [Console]::Out.WriteLine("$k=$v") }
function Finish { if ($Dry) { Out-Field 'DRY' '1' }; exit 0 }

# 0) Claude Code 的使用者設定（$CLAUDE_CONFIG_DIR\.claude.json，沒設就 ~\.claude.json）所在的資料夾在 git 工作樹裡 → 不寫（設定會被 git 帶走）
if ($Target -eq 'claude') {
  $Cfg = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { $HomeDir }
  if (Get-Command git -ErrorAction SilentlyContinue) {
    $inside = (& git -C $Cfg rev-parse --is-inside-work-tree 2>$null)
    if ("$inside".Trim() -eq 'true') { Out-Field 'STATUS' 'refused'; Finish }
  }
}

# 0b) 配對碼要 6 位數字（畫面顯示成「123 456」，空白、連字號都拿掉）；不是就不送，免得白白算錯一次
if ($Code -notmatch '^[0-9]{6}$') { Out-Field 'STATUS' 'bad-format'; Finish }

# 0c) 這個埠是不是「我自己的 Toonflow」（0101 資安中-1）：聽這個埠的每一個程序都要是目前使用者開的（GetOwnerSid＝我的 SID）、程式名在白名單。
#     別人的程序查不到擁有者（拒絕存取）也當不是。auth-header 每次給密碼前也跑同一段（下面寫檔時整段複製進去）。
function Test-MyPort([int]$p) {
  $conns = @()
  try { $conns = @(Get-NetTCPConnection -State Listen -LocalPort $p -ErrorAction Stop) } catch { return $false }
  if ($conns.Count -eq 0) { return $false }
  $me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
  foreach ($c in $conns) {
    $proc = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId=$([int]$c.OwningProcess)" -ErrorAction SilentlyContinue
    if (-not $proc) { return $false }
    $o = Invoke-CimMethod -InputObject $proc -MethodName GetOwnerSid -ErrorAction SilentlyContinue
    if (-not $o -or $o.ReturnValue -ne 0 -or "$($o.Sid)" -ne $me) { return $false }
    $n = [System.IO.Path]::GetFileNameWithoutExtension("$($proc.Name)")
    if (-not ($OwnerNames | Where-Object { $_ -ieq $n })) { return $false }
  }
  return $true
}

# 1) 找 Apple Box：固定 MCP 埠的 GET /api/orca/pair 回 app=applebox-toonflow（允許 Orca 連線開）或 status=disabled（關）
#    0101 資安中-1：回應對了還要是自己的 Toonflow 才算（同機別的使用者可以先佔 10588 假裝 Apple Box 收配對碼）；不是就跳過繼續掃
$Port = 0
$seen = $false
$curl = Join-Path $env:SystemRoot 'System32\curl.exe'
foreach ($p in $ProbePorts) {
  $body = (& $curl -s -m 2 --noproxy '*' "http://127.0.0.1:$p/api/orca/pair" 2>$null | Out-String)
  $on = $body -match '"app"\s*:\s*"applebox-toonflow"'
  $off = ($body -match '"status"\s*:\s*"disabled"') -and ($body -match 'Orca')
  if (-not ($on -or $off)) { continue }
  $seen = $true
  if ($NotMine -contains $p) { continue }
  if (-not (Test-MyPort $p)) { continue }
  if ($on) { $Port = $p; break }
  Out-Field 'STATUS' 'off'; Finish
}
if (-not $Port) {
  if ($seen) { Out-Field 'STATUS' 'not-mine'; Out-Field 'MSG' '找不到你自己的 Toonflow：有程式在 Apple Box 的埠上回應，但不是你這個帳號開的 Apple Box，配對碼沒送出'; Finish }
  Out-Field 'STATUS' 'no-canvas'; Finish
}
$Base = "http://127.0.0.1:$Port"

# 2) 配對碼換連線密碼（不帶 Origin；密碼只留在變數裡）
function Send-Json([string]$url, [string]$json) {
  try {
    $r = Invoke-WebRequest -Uri $url -Method Post -Body ([System.Text.Encoding]::UTF8.GetBytes($json)) -ContentType 'application/json; charset=utf-8' -TimeoutSec 5 -UseBasicParsing
    return @{ code = [int]$r.StatusCode; body = [string]$r.Content }
  } catch {
    $resp = $_.Exception.Response
    if (-not $resp) { return @{ code = 0; body = '' } }
    $body = ''
    if ($_.ErrorDetails -and $_.ErrorDetails.Message) { $body = $_.ErrorDetails.Message }
    else { try { $sr = New-Object System.IO.StreamReader($resp.GetResponseStream()); $body = $sr.ReadToEnd() } catch { } }
    return @{ code = [int]$resp.StatusCode; body = $body }
  }
}
$name = if ($Target -eq 'codex') { 'Orca（Codex）' } else { 'Orca（Claude Code）' }
$r = Send-Json "$Base/api/orca/pair" (@{ code = $Code; name = $name } | ConvertTo-Json -Compress)
# PS 7 的錯誤內容會排版成 "left": 4（冒號後有空白），兩種都要認
$num = { param($k) if ($r.body -match ('"' + $k + '"\s*:\s*(\d+)')) { $Matches[1] } else { '' } }
switch ($r.code) {
  200 { }
  404 { Out-Field 'STATUS' 'off'; Finish }
  401 { Out-Field 'STATUS' 'bad-code'; Out-Field 'LEFT' (& $num 'left'); Finish }
  423 {
    Out-Field 'STATUS' 'paused'
    if ($r.body -match '"stopped"') { Out-Field 'STOPPED' '1' } else { Out-Field 'LEFT_S' (& $num 'leftS') }
    Finish
  }
  409 { Out-Field 'STATUS' 'full'; Finish }
  429 { Out-Field 'STATUS' 'retry'; Finish }
  default { Out-Field 'STATUS' 'error'; Out-Field 'HTTP' "$($r.code)"; Finish }
}
$token = ''
if ($r.body -match '"token"\s*:\s*"(tfo_[0-9a-f]{64})"') { $token = $Matches[1] }
$r = $null
if (-not $token) { Out-Field 'STATUS' 'error'; Finish }

# 3) 寫 ~/.applebox-canvas（orca-token、port、auth-header、canvas.json）
# 任何一步失敗（建資料夾、icacls、寫檔、搬檔、讀回對不上）＝STATUS=failed，不登記、不回 paired；暫存檔清掉
$tok = Join-Path $Dir 'orca-token'
$tmp = "$tok.tmp"
$saved = $false
try {
  [void][System.IO.Directory]::CreateDirectory($Dir)
  # 先建空檔、鎖成只有本人能讀，再寫內容
  [System.IO.File]::WriteAllText($tmp, '', $Utf8)
  $user = if ($env:USERDOMAIN -and $env:USERNAME) { "$($env:USERDOMAIN)\$($env:USERNAME)" } else { $env:USERNAME }
  $global:LASTEXITCODE = -1
  & $IcaclsBin $tmp /inheritance:r /grant:r "${user}:F" | Out-Null
  if ($global:LASTEXITCODE -ne 0) { throw 'icacls' }
  [System.IO.File]::WriteAllText($tmp, "$token`n", $Utf8)
  # .NET 搬檔（PS 5.1 的 Move-Item 在 8.3 短檔名＋中文路徑會失敗）；舊檔先刪，新檔帶著剛鎖好的權限
  if ([System.IO.File]::Exists($tok)) { [System.IO.File]::Delete($tok) }
  [System.IO.File]::Move($tmp, $tok)
  $saved = ([System.IO.File]::ReadAllText($tok, $Utf8)).Trim() -eq $token
} catch { $saved = $false }
if (-not $saved) {
  try { if ([System.IO.File]::Exists($tmp)) { [System.IO.File]::Delete($tmp) } } catch {}
  $token = ''
  Out-Field 'STATUS' 'failed'
  Finish
}
$token = ''
[System.IO.File]::WriteAllText((Join-Path $Dir 'port'), "$Port`n", $Utf8)
$authHeader = @'
param([string]$Port)
# Apple Box：讀 orca-token，比對埠，輸出 Claude Code headersHelper 要的 JSON。埠對不上不輸出（不把密碼送到別的程式）。
# 0101 資安中-1：給密碼前先驗埠上是不是自己的 Toonflow（目前使用者開的、程式名在白名單），不是就不給。
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OwnerNames = @(__OWNER_NAMES__)
__TEST_MY_PORT__
$d = $PSScriptRoot
$cur = ''
try { $cur = ([string](Get-Content -LiteralPath (Join-Path $d 'port') -Raw -ErrorAction Stop)).Trim() } catch {}
if (-not $cur) { [Console]::Error.WriteLine('還沒配對 Apple Box：請打 /applebox:pair 重新配對'); exit 1 }
if ($Port -and $cur -ne $Port) { [Console]::Error.WriteLine("Apple Box 換到埠 $cur，請打 /applebox:pair 重新配對"); exit 1 }
if ($cur -notmatch '^\d+$' -or -not (Test-MyPort ([int]$cur))) { [Console]::Error.WriteLine("找不到你自己的 Toonflow：埠 $cur 上不是你這個帳號開的 Apple Box，不送連線密碼"); exit 1 }
$t = ''
try { $t = ([string](Get-Content -LiteralPath (Join-Path $d 'orca-token') -Raw -ErrorAction Stop)).Trim() } catch {}
if ($t -notmatch '^tfo_[0-9a-f]{64}$') { [Console]::Error.WriteLine('找不到 Apple Box 的連線密碼：請打 /applebox:pair 重新配對'); exit 1 }
[Console]::Out.Write('{"Authorization":"Bearer ' + $t + '"}')
exit 0
'@
$helperPath = Join-Path $Dir 'auth-header.ps1'
# 白名單（DRY 加的測試名也一起）與 Test-MyPort 整段寫進 auth-header；名字只收英數 ._-，用單引號包
$authHeader = $authHeader.Replace('__OWNER_NAMES__', (($OwnerNames | ForEach-Object { "'$_'" }) -join ','))
$authHeader = $authHeader.Replace('__TEST_MY_PORT__', "function Test-MyPort {$((Get-Item function:Test-MyPort).Definition)}")
[System.IO.File]::WriteAllText($helperPath, ($authHeader -replace "`r?`n", "`r`n") + "`r`n", $Utf8Bom)
$helper = "powershell -NoProfile -ExecutionPolicy Bypass -File `"$helperPath`" $Port"
$json = ([ordered]@{ type = 'http'; url = "$Base/api/orca/mcp"; headersHelper = $helper } | ConvertTo-Json -Compress)
# 純 ASCII：中文家目錄寫成 \uXXXX（PowerShell 5.1 管線用 ASCII 餵給 claude）
$json = [regex]::Replace($json, '[^\x00-\x7F]', { param($m) '\u{0:x4}' -f [int][char]$m.Value })
[System.IO.File]::WriteAllText((Join-Path $Dir 'canvas.json'), "$json`n", $Utf8)

# 4) 登記（命令列裡沒有密碼）
# claude 用 ProcessStartInfo 起，命令列自己組（MSVC 規則）：不靠 PowerShell 傳參（5.1 會吃掉 JSON 的引號，實測），也不用 stdin（在 Claude 分頁裡 claude 拒收）
function ConvertTo-CmdArg([string]$s) {
  if ($s -and $s -notmatch '[\s"]') { return $s }
  return '"' + (($s -replace '(\\*)"', '$1$1\"') -replace '(\\+)$', '$1$1') + '"'
}
function Invoke-Claude([string[]]$Argv) {
  $exe = (Get-Command $ClaudeBin -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
  if (-not $exe) { return 1 }
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $exe
  $psi.Arguments = (($Argv | ForEach-Object { ConvertTo-CmdArg $_ }) -join ' ')
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  try { $p = [System.Diagnostics.Process]::Start($psi) } catch { return 1 }
  $err = $p.StandardError.ReadToEndAsync()
  [void]$p.StandardOutput.ReadToEnd()
  [void]$err.Result
  $p.WaitForExit()
  return $p.ExitCode
}
# Toonflow 版只有一個入口（/api/orca/mcp）；舊畫布留下的 applebox-canvas-ab 一起拿掉，免得留一條連不上的
$reg = 'failed'
if ($Target -eq 'codex') {
  & $CodexBin mcp remove applebox-canvas *> $null
  & $CodexBin mcp remove applebox-canvas-ab *> $null
  & $CodexBin mcp add applebox-canvas --url "$Base/api/orca/mcp" --bearer-token-env-var APPLEBOX_CANVAS_TOKEN *> $null
  if ($LASTEXITCODE -eq 0) { $reg = 'codex' }
} else {
  & $ClaudeBin mcp remove --scope user applebox-canvas *> $null
  & $ClaudeBin mcp remove --scope user applebox-canvas-ab *> $null
  $rc1 = Invoke-Claude @('mcp', 'add-json', '--scope', 'user', 'applebox-canvas', [System.IO.File]::ReadAllText((Join-Path $Dir 'canvas.json')).Trim())
  if ($rc1 -eq 0) { $reg = 'claude' }
}
Out-Field 'STATUS' 'paired'
Out-Field 'REGISTERED' $reg
Out-Field 'PORT' "$Port"
if ($Target -eq 'codex') { Out-Field 'PROFILE_LINE' '$env:APPLEBOX_CANVAS_TOKEN = (Get-Content ~/.applebox-canvas/orca-token -Raw).Trim()' }
Finish
