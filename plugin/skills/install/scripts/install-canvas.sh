#!/bin/sh
# Apple Box 桌面程式一鍵安裝（Mac）。1202 施工4 起；2027-01-01 F2 改裝 Toonflow 版 Apple Box（只有 Apple 晶片 arm64 包，Intel Mac 直接停）。
# 四步：1 下載＋核 sha256 → 2 安裝到 /Applications（寫不進就 ~/Applications）→ 3 連線（用帳號登入，這步只印提醒）→ 4 打開（叫既有 find-canvas）。
# 規矩：下載網址與 sha256 寫死在這一版（不從網站、不從平台讀）；sha 不對就刪檔、停，不重試、不換網址。
#       不提權、不動系統的安全設定；失敗會卸載安裝檔、清掉半套。
# 輸出一行一欄：STEP=…、RESULT=…、MESSAGE=…（白話）。成功結束碼 0。
# 用法：sh install-canvas.sh            正式裝
#       sh install-canvas.sh --print-plan 只印要連的網址和 sha256，不下載
set -u
PRODUCT='Apple Box'
BUNDLE_ID='cc.applebox.desktop'
# >>> 發行設定（只有這一段；跟 install-canvas.ps1 同一組）
# 頻道：beta＝測試倉庫的固定 tag（每次覆蓋）；stable＝正式倉庫（G3 才切：把 CHANNEL 改 stable、填 STABLE_TAG 與正式版的 SHA256）
CHANNEL='beta'
BETA_REPO='applebox-studio/applebox-desktop-beta'
BETA_TAG='applebox-beta'
STABLE_REPO='applebox-studio/applebox-desktop'
STABLE_TAG=''
FILE='AppleBox-mac-arm64.dmg'
SHA256='d1403521f14d8f7dbc12f9bb491fb9fb46dfaed24d84f5d2df306d599e479994'
# <<< 發行設定
if [ "$CHANNEL" = "stable" ]; then REPO="$STABLE_REPO"; TAG="$STABLE_TAG"; else REPO="$BETA_REPO"; TAG="$BETA_TAG"; fi
URL="https://github.com/${REPO}/releases/download/${TAG}/${FILE}"
GUIDE='https://applebox.cc/lightcraft#/canvas-guide'
PROTO='=https'
# Toonflow 的固定 MCP 埠：預設 10588，被佔就往後試 31 個（Toonflow apps/server/src/utils/mcp/runtime.ts、control.ts）
PROBE_FROM=10588
PROBE_TO=10619
ARCH=""
TMP_PARENT="${TMPDIR:-/tmp}"
TMP_PARENT="${TMP_PARENT%/}"
DRY="${APPLEBOX_CANVAS_DRY:-0}"
HERE=$(cd "$(dirname "$0")" && pwd)
FIND="$HERE/../../canvas/scripts/find-canvas.sh"
# >>> 乾跑覆寫（只有 APPLEBOX_CANVAS_DRY=1 才讀；乾跑核完 sha 就停，一律不安裝、不打開）
if [ "$DRY" = "1" ]; then
  if [ -n "${APPLEBOX_INSTALL_URL:-}" ]; then
    # 只准 http://127.0.0.1:<數字埠>/<路徑>。不准 @（userinfo 會讓真主機變成 @ 後面那台，資安 P9 低-2）、
    # 反斜線、空白、換行；埠後面一定要接 /。這樣 curl 連的主機一定是 127.0.0.1
    u="$APPLEBOX_INSTALL_URL"
    rest="${u#http://127.0.0.1:}"
    port="${rest%%/*}"
    ok=1
    [ "$rest" = "$u" ] && ok=0
    [ "$port" = "$rest" ] && ok=0
    case "$port" in ''|*[!0-9]*) ok=0 ;; esac
    case "$u" in *@*|*\\*|*' '*|*'	'*) ok=0 ;; esac
    [ "$(printf '%s' "$u" | wc -l | tr -d ' ')" = "0" ] || ok=0
    if [ "$ok" = "1" ]; then
      URL="$u"; PROTO='=http'
    else
      echo "RESULT=bad-dry-url"; echo "MESSAGE=乾跑網址只准本機 127.0.0.1，不認，停止"; exit 3
    fi
  fi
  [ -n "${APPLEBOX_INSTALL_SHA256:-}" ] && SHA256="$APPLEBOX_INSTALL_SHA256"
  [ -n "${APPLEBOX_INSTALL_TMP:-}" ] && TMP_PARENT="${APPLEBOX_INSTALL_TMP%/}"
  [ -n "${APPLEBOX_CANVAS_PORT:-}" ] && PROBE_FROM="$APPLEBOX_CANVAS_PORT" && PROBE_TO="$APPLEBOX_CANVAS_PORT"
  [ -n "${APPLEBOX_INSTALL_ARCH:-}" ] && ARCH="$APPLEBOX_INSTALL_ARCH"
fi
# <<< 乾跑覆寫

if [ "${1:-}" = "--print-plan" ]; then
  echo "CHANNEL=$CHANNEL"
  echo "URL=$URL"
  echo "SHA256=$SHA256"
  exit 0
fi

WORK=""
DMG=""
MNT=""
STAGE=""
STAGED=""
OLD=""
cleanup() {
  if [ -n "$MNT" ]; then
    if hdiutil detach "$MNT" -quiet >/dev/null 2>&1 || hdiutil detach "$MNT" -force -quiet >/dev/null 2>&1; then MNT=""; fi
  fi
  [ -n "$STAGE" ] && rm -rf "$STAGE"
  # 暫名已交給 mv 但還沒搬成功就被中斷：搬成功的話這個路徑已經不在，不會誤刪
  [ -n "$STAGED" ] && [ -e "$STAGED" ] && rm -rf "$STAGED"
  # 搬開的舊版還沒放回去（裝到一半失敗）→ 放回原位
  if [ -n "$OLD" ] && [ -e "$OLD" ] && [ ! -e "$FINAL" ]; then mv "$OLD" "$FINAL" 2>/dev/null; fi
  # 新版已經換上去才被中斷（資安 P9 觀-2）：搬開的舊版不留
  if [ -n "$OLD" ] && [ -e "$OLD" ] && [ -e "$FINAL" ] && [ -z "$STAGE" ]; then rm -rf "$OLD"; fi
  if [ -n "$WORK" ]; then
    if [ -z "$MNT" ]; then
      rm -rf "$WORK"
    else
      rm -f "$DMG"
      echo "NOTE=安裝檔還掛著，請在 Finder 側欄退出「$PRODUCT」"
    fi
  fi
}
FINAL=""
trap cleanup EXIT
trap 'exit 130' INT TERM HUP
fail() {
  echo "RESULT=$1"
  echo "MESSAGE=$2"
  exit "${3:-1}"
}

[ "$CHANNEL" = "stable" ] && [ -z "$STABLE_TAG" ] && fail not-released "正式版還沒發，請到教學頁下載：$GUIDE"

# 只有 Apple 晶片（arm64）的包：Intel Mac 直接停，不試著裝（Rosetta 底下的殼 uname 會說 x86_64，所以另外看 hw.optional.arm64）
if [ -z "$ARCH" ]; then
  ARCH=$(uname -m 2>/dev/null)
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = "1" ] && ARCH=arm64
fi
if [ "$ARCH" != "arm64" ]; then
  fail unsupported-arch "這台是 Intel Mac，Apple Box 目前只有 Apple 晶片（M 系列）的版本，沒辦法裝。請看教學頁：$GUIDE"
fi

# 0) 開著就先停：開著的程式換不了檔案
#    Apple Box（Toonflow 版）開著＝固定 MCP 埠的 GET /api/orca/pair 回 app=applebox-toonflow（開關開）或 status=disabled（開關關）；只連 127.0.0.1、不帶秘密
p=$PROBE_FROM
while [ "$p" -le "$PROBE_TO" ]; do
  st=$(curl -s -m 2 --noproxy '*' "http://127.0.0.1:$p/api/orca/pair" 2>/dev/null)
  case "$st" in
    *'"app":"applebox-toonflow"'*|*'"status":"disabled"'*Orca*)
      fail canvas-running "Apple Box 現在開著，請先關掉（在 Apple Box 按 Cmd+Q），再叫我裝一次" 2 ;;
  esac
  p=$((p + 1))
done

# 1) 下載＋核 sha256
echo "STEP=download CHANNEL=$CHANNEL URL=$URL"
WORK=$(mktemp -d "$TMP_PARENT/applebox-install.XXXXXX") || { WORK=""; fail tmp-failed "暫存資料夾建不起來，停止安裝"; }
DMG="$WORK/$FILE"
if ! curl -fsSL --proto "$PROTO" --max-redirs 5 -m 900 -o "$DMG" "$URL"; then
  rm -f "$DMG"
  fail download-failed "下載失敗（網路或 GitHub 連不上），停止安裝；不會自動重試"
fi
# 從標準輸入讀：路徑有反斜線時 shasum 會在結果前面多加一個反斜線
if command -v shasum >/dev/null 2>&1; then
  got=$(shasum -a 256 < "$DMG" | awk '{print $1}')
else
  got=$(sha256sum < "$DMG" | awk '{print $1}')
fi
if [ "$got" != "$SHA256" ]; then
  rm -f "$DMG"
  echo "STEP=verify MISMATCH"
  fail sha-mismatch "檔案跟公布的不一樣，停止安裝。下載的檔案已經刪掉，不會重試、不會換網址。請到教學頁回報：$GUIDE"
fi
echo "STEP=verify SHA256=$got OK"
if [ "$DRY" = "1" ]; then
  echo "RESULT=dry-ok"
  echo "MESSAGE=乾跑：核對過了，不安裝、不打開"
  exit 0
fi

# 2) 安裝：掛載 → 複製到旁邊暫名 → 換掉舊版 → 卸載
echo "STEP=install"
mkdir -p "$WORK/mnt"
hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$WORK/mnt" "$DMG" -quiet >/dev/null 2>&1 || fail install-failed "安裝檔打不開（掛載失敗），停止安裝"
MNT="$WORK/mnt"
SRC="$MNT/$PRODUCT.app"
if [ ! -d "$SRC" ] || ! tr -d '\n\r\t ' < "$SRC/Contents/Info.plist" | grep -q "<key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>"; then
  fail install-failed "安裝檔裡找不到 $PRODUCT，停止安裝"
fi
DEST_DIR=/Applications
if [ ! -w "$DEST_DIR" ]; then
  # 不是管理員帳號：不提權，改裝到自己的「應用程式」資料夾
  DEST_DIR="$HOME/Applications"
  mkdir -p "$DEST_DIR" || fail install-failed "$DEST_DIR 建不起來，停止安裝"
fi
FINAL="$DEST_DIR/$PRODUCT.app"
STAGE="$DEST_DIR/.$PRODUCT.installing.$$.app"
ditto "$SRC" "$STAGE" || fail install-failed "複製到 $DEST_DIR 失敗，停止安裝（複製一半的已清掉）"
if [ -e "$FINAL" ]; then
  OLD="$DEST_DIR/.$PRODUCT.old.$$.app"
  mv "$FINAL" "$OLD" || { OLD=""; fail install-failed "舊版搬不動（可能是別的帳號裝的），停止安裝；舊版沒動"; }
fi
STAGED="$STAGE"
STAGE=""
mv "$STAGED" "$FINAL" || { STAGE="$STAGED"; fail install-failed "換新版失敗，停止安裝；舊版已放回"; }
[ -n "$OLD" ] && rm -rf "$OLD"
OLD=""
echo "STEP=install APP=$FINAL OK"
if [ "$DEST_DIR" != /Applications ] && [ -d "/Applications/$PRODUCT.app" ]; then
  echo "NOTE=/Applications 還有一份 Apple Box（別的帳號裝的），打開時可能先開到那一份"
fi

# 3) 連線：Apple Box 用帳號登入，不用帶金鑰；這步只印提醒
echo "STEP=key SKIP"
echo "MESSAGE_KEY=打開 Apple Box 後，到「設定 › Apple Box 帳號」按「登入 Apple Box 帳號」，在瀏覽器核對確認碼一樣再按「確認連接」，回到程式就連上了（不用貼金鑰）"
# （Codex 連線：使用者還在想要不要包，先不做；之後接在這裡）

# 4) 打開：叫既有 find-canvas（有裝就啟動）
echo "STEP=open"
res=$(sh "$FIND" 2>&1)
printf '%s\n' "$res" | sed 's/^/FIND_/'
case "$res" in
  *STATUS=installed*|*STATUS=running*)
    echo "RESULT=installed"
    echo "MESSAGE=裝好了（$CHANNEL 頻道），Apple Box 正在打開" ;;
  *)
    fail installed-not-found "裝完了，但找不到剛裝的程式；請到「應用程式」資料夾手動打開 $PRODUCT" ;;
esac
exit 0
