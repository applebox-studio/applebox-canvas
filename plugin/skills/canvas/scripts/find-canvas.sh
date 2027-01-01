#!/bin/sh
# Apple Box（Toonflow 版桌面程式）：找到它、打開它（Mac；Linux 沒有 app，只會回「開著」或給下載網址）。2027-01-01 F2 從舊畫布改過來。
# 順序：開著（127.0.0.1 固定 MCP 埠回 Apple Box 的配對入口）→ 用 open 叫到前面（Mac 系統本來就只開一份）；有裝 → 開程式；
#       都沒有 → 印下載網址（平台 /config 有就用，沒有給教學頁）。
# 輸出一行一欄：STATUS=running|installed|missing、PORT=／ORCA=on|off（開著時）、APP=／DOWNLOAD=／GUIDE=、ACTION=focus-app|launch-app|none、SKIP=（不認的安裝與原因，可多行）、（DRY=1）。結束碼一律 0。
# 「有裝」：/Applications 或 ~/Applications 的「Apple Box.app」，而且 Info.plist 的 CFBundleIdentifier 是 cc.applebox.desktop。
# 0101 資安低-1：只認這兩個位置（共用或其他目錄一律不認）；「Apple Box.app」本身是連結（可能指到共用目錄）不認；
#   啟動前核一致：Contents/Resources/version.json 的 identifier 要等於 Info.plist 的 cc.applebox.desktop。不認的印 SKIP 原因。
#   不驗程式簽章（codesign），記已知限制；正式版公證後再加。
# 只讀：不寫檔、不送金鑰；不讀 Toonflow 資料夾裡的檔（MCP 執行狀態檔裡有內部金鑰）。
PRODUCT='Apple Box'
BUNDLE_ID='cc.applebox.desktop'
DRY="${APPLEBOX_CANVAS_DRY:-0}"
# Toonflow 的固定 MCP 埠：預設 10588，被佔就往後試 31 個（10588～10619）
PROBE_FROM=10588
PROBE_TO=10619
BASE='https://applebox.cc'
DIRS="/Applications:$HOME/Applications"
# >>> DRY 測試覆寫（只有 APPLEBOX_CANVAS_DRY=1 才讀；正式跑一律用上面的固定值）
if [ "$DRY" = "1" ]; then
  [ -n "$APPLEBOX_CANVAS_PORT" ] && PROBE_FROM="$APPLEBOX_CANVAS_PORT" && PROBE_TO="$APPLEBOX_CANVAS_PORT"
  [ -n "$APPLEBOX_BASE_URL" ] && BASE="${APPLEBOX_BASE_URL%/}"
  [ -n "$APPLEBOX_CANVAS_SEARCH_DIRS" ] && DIRS="$APPLEBOX_CANVAS_SEARCH_DIRS"
fi
# <<< DRY 測試覆寫
GUIDE="$BASE/lightcraft#/canvas-guide"

# 有裝嗎：固定名字的 .app，bundle id 要對；0101 資安低-1：不是連結、version.json 對得上
app=""
skip() { echo "SKIP=$1"; }
old_ifs=$IFS
IFS=':'
for d in $DIRS; do
  [ -n "$d" ] || continue
  cand="$d/$PRODUCT.app"
  plist="$cand/Contents/Info.plist"
  if [ -d "$cand" ] && [ -f "$plist" ] && tr -d '\n\r\t ' < "$plist" | grep -q "<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>"; then
    if [ -L "$cand" ]; then
      skip "「$PRODUCT.app」是一個連結（可能指到共用或其他目錄，別的帳號換得掉），不幫你開：$cand"
      continue
    fi
    vj="$cand/Contents/Resources/version.json"
    if [ ! -f "$vj" ]; then
      skip "安裝不完整：找不到 Contents/Resources/version.json，不幫你開：$cand"
      continue
    fi
    if ! tr -d '\n\r\t ' < "$vj" | grep -q "\"identifier\":\"$BUNDLE_ID\""; then
      skip "安裝檔案對不上：version.json 的識別名不是 $BUNDLE_ID，不幫你開：$cand"
      continue
    fi
    app="$cand"; break
  fi
done
IFS=$old_ifs

# 1) 開著嗎：固定 MCP 埠的 GET /api/orca/pair 回 app=applebox-toonflow（允許 Orca 連線開）或 status=disabled（關）；別的程式佔了埠不算
#    使用者定維持 app（12/02）：不用瀏覽器開。open -a 已開的 app 會把它叫到前面
run_port=""
orca=""
p=$PROBE_FROM
while [ "$p" -le "$PROBE_TO" ]; do
  st=$(curl -s -m 2 --noproxy '*' "http://127.0.0.1:$p/api/orca/pair" 2>/dev/null)
  case "$st" in
    *'"app":"applebox-toonflow"'*) run_port=$p; orca=on; break ;;
    *'"status":"disabled"'*Orca*) run_port=$p; orca=off; break ;;
  esac
  p=$((p + 1))
done
if [ -n "$run_port" ]; then
  echo "STATUS=running"
  echo "PORT=$run_port"
  echo "ORCA=$orca"
  if [ -n "$app" ]; then
    echo "APP=$app"
    echo "ACTION=focus-app"
    if [ "$DRY" = "1" ]; then echo "DRY=1"; else open -a "$app" >/dev/null 2>&1; fi
  else
    # 找不到安裝的 app（開發、示範或 Linux）：不動，給教學頁
    echo "GUIDE=$GUIDE"
    echo "ACTION=none"
    [ "$DRY" = "1" ] && echo "DRY=1"
  fi
  exit 0
fi

# 2) 有裝沒開：開程式
if [ -n "$app" ]; then
  echo "STATUS=installed"
  echo "APP=$app"
  echo "ACTION=launch-app"
  if [ "$DRY" = "1" ]; then echo "DRY=1"; else open -a "$app" >/dev/null 2>&1; fi
  exit 0
fi

# 3) 下載網址：平台 /lightcraft/api/config 的 canvas.download_url_mac。
#    只收 https，主機只准 github.com（路徑 /<owner>/<repo>/releases/…）或跟平台同一台；其他一律給教學頁
base_host=$(printf '%s' "$BASE" | sed -n 's#^[a-zA-Z]*://\([^/:]*\).*#\1#p')
ok_url() {
  u="$1"
  h=$(printf '%s' "$u" | sed -n 's#^https://\([^/:?#]*\)[/:].*#\1#p')
  [ -n "$h" ] || return 1
  if [ "$h" = "github.com" ]; then
    printf '%s' "$u" | grep -Eq '^https://github\.com/[^/]+/[^/]+/releases/' && return 0
    return 1
  fi
  [ "$h" = "$base_host" ]
}
dl=$(curl -s -m 3 "$BASE/lightcraft/api/config" 2>/dev/null | tr -d '\n' | sed -n 's/.*"download_url_mac"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
if [ -z "$dl" ] || ! ok_url "$dl"; then dl="$GUIDE"; fi
echo "STATUS=missing"
echo "DOWNLOAD=$dl"
echo "GUIDE=$GUIDE"
echo "ACTION=none"
[ "$DRY" = "1" ] && echo "DRY=1"
exit 0
