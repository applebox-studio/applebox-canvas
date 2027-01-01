#!/bin/sh
# Apple Box（Toonflow 版桌面程式）：外掛一行配對（Mac／Linux）。2027-01-01 F2 從舊畫布改過來，配對走 Toonflow g9 #31。
# 用 Apple Box「設定 › Orca 連線」的 6 位數配對碼（60 秒、一次性）換一把連線密碼（tfo_…），寫進 ~/.applebox-canvas，再登記到 Claude Code（使用者層）或 Codex。
# 入口在 Toonflow 的固定 MCP 埠（預設 10588、被佔就往後 31 個）：GET /api/orca/pair 認人、POST /api/orca/pair 換密碼、/api/orca/mcp 是畫布工具。
# 用法：sh pair-canvas.sh <配對碼> [claude|codex]
# 輸出一行一欄：STATUS=paired|bad-format|bad-code|paused|off|no-canvas|not-mine|refused|full|retry|failed|error、MSG=（not-mine）、LEFT=／LEFT_S=／STOPPED=1、REGISTERED=claude|codex|failed、PROFILE_LINE=（Codex）、（DRY=1）。結束碼一律 0。
# 連線密碼只寫進 ~/.applebox-canvas/orca-token（0600）：不印到畫面、不放命令列、不寫專案設定（Claude Code 走 headersHelper，Codex 走環境變數）。
CODE=$(printf '%s' "$1" | tr -cd '0-9')
TARGET="${2:-claude}"
DRY="${APPLEBOX_CANVAS_DRY:-0}"
# Toonflow 的固定 MCP 埠：預設 10588，被佔就往後試 31 個（10588～10619）
PROBE_FROM=10588
PROBE_TO=10619
HOME_DIR="$HOME"
CLAUDE_BIN=claude
CODEX_BIN=codex
# 0101 資安中-1：用 lsof 驗「聽這個埠的是目前使用者自己的程序」（macOS 在 /usr/sbin、Linux 多在 /usr/bin；找不到就一律當不是自己的）
LSOF=""
for c in /usr/sbin/lsof /usr/bin/lsof; do
  if [ -x "$c" ]; then LSOF="$c"; break; fi
done
PORTS=""
# >>> DRY 測試覆寫（只有 APPLEBOX_CANVAS_DRY=1 才讀；正式跑一律用上面的固定值）
if [ "$DRY" = "1" ]; then
  [ -n "$APPLEBOX_CANVAS_PORT" ] && PROBE_FROM="$APPLEBOX_CANVAS_PORT" && PROBE_TO="$APPLEBOX_CANVAS_PORT"
  [ -n "$APPLEBOX_CANVAS_HOME" ] && HOME_DIR="$APPLEBOX_CANVAS_HOME"
  [ -n "$APPLEBOX_CANVAS_CLAUDE" ] && CLAUDE_BIN="$APPLEBOX_CANVAS_CLAUDE"
  [ -n "$APPLEBOX_CANVAS_CODEX" ] && CODEX_BIN="$APPLEBOX_CANVAS_CODEX"
  [ -n "$APPLEBOX_CANVAS_PORTS" ] && PORTS=$(printf '%s' "$APPLEBOX_CANVAS_PORTS" | tr ',' ' ' | tr -cd '0-9 ')
  [ -n "$APPLEBOX_CANVAS_LSOF" ] && LSOF="$APPLEBOX_CANVAS_LSOF"
fi
# <<< DRY 測試覆寫
DIR="$HOME_DIR/.applebox-canvas"
finish() {
  [ "$DRY" = "1" ] && echo "DRY=1"
  exit 0
}
case "$TARGET" in claude | codex) ;; *) TARGET=claude ;; esac

# 0) Claude Code 的使用者設定（$CLAUDE_CONFIG_DIR/.claude.json，沒設就 ~/.claude.json）所在的資料夾在 git 工作樹裡 → 不寫（設定會被 git 帶走）
if [ "$TARGET" = "claude" ]; then
  CFG="${CLAUDE_CONFIG_DIR:-$HOME_DIR}"
  if command -v git >/dev/null 2>&1 && [ "$(git -C "$CFG" rev-parse --is-inside-work-tree 2>/dev/null)" = "true" ]; then
    echo "STATUS=refused"
    finish
  fi
fi

# 0b) 配對碼要 6 位數字（畫面顯示成「123 456」，空白、連字號都拿掉）；不是就不送，免得白白算錯一次
case "$CODE" in
  [0-9][0-9][0-9][0-9][0-9][0-9]) ;;
  *)
    echo "STATUS=bad-format"
    finish
    ;;
esac

# 0c) 這個埠是不是「我自己的 Toonflow」（0101 資安中-1）：lsof 列得到目前使用者在聽這個埠（-a＝條件同時成立），
#     而且聽這個埠的全部程序都是本人的。auth-header 每次給密碼前也跑同一招。
my_port() {
  [ -n "$LSOF" ] || return 1
  mine=$("$LSOF" -nP -a -iTCP:"$1" -sTCP:LISTEN -u "$(id -u)" -t 2>/dev/null | sort -u | tr '\n' ' ')
  [ -n "$mine" ] || return 1
  all=$("$LSOF" -nP -a -iTCP:"$1" -sTCP:LISTEN -t 2>/dev/null | sort -u | tr '\n' ' ')
  [ "$all" = "$mine" ]
}

# 1) 找 Apple Box：固定 MCP 埠的 GET /api/orca/pair 回 app=applebox-toonflow（允許 Orca 連線開）或 status=disabled（關）
#    0101 資安中-1：回應對了還要是自己的 Toonflow 才算（同機別的使用者可以先佔 10588 假裝 Apple Box 收配對碼）；不是就跳過繼續掃
if [ -z "$PORTS" ]; then
  p=$PROBE_FROM
  while [ "$p" -le "$PROBE_TO" ]; do PORTS="$PORTS $p"; p=$((p + 1)); done
fi
PORT=""
seen=0
for p in $PORTS; do
  st=$(curl -s -m 2 --noproxy '*' "http://127.0.0.1:$p/api/orca/pair" 2>/dev/null)
  case "$st" in
    *'"app":"applebox-toonflow"'*) kind=on ;;
    *'"status":"disabled"'*Orca*) kind=off ;;
    *) continue ;;
  esac
  seen=1
  my_port "$p" || continue
  if [ "$kind" = "on" ]; then PORT=$p; break; fi
  echo "STATUS=off"
  finish
done
if [ -z "$PORT" ]; then
  if [ "$seen" = "1" ]; then
    echo "STATUS=not-mine"
    echo "MSG=找不到你自己的 Toonflow：有程式在 Apple Box 的埠上回應，但不是你這個帳號開的 Apple Box，配對碼沒送出"
    finish
  fi
  echo "STATUS=no-canvas"
  finish
fi
BASE="http://127.0.0.1:$PORT"

# 2) 配對碼換連線密碼（不帶 Origin；密碼只留在變數裡）
if [ "$TARGET" = "codex" ]; then NAME='Orca（Codex）'; else NAME='Orca（Claude Code）'; fi
resp=$(curl -s -m 5 --noproxy '*' -w '\n%{http_code}' -H 'content-type: application/json' -d "{\"code\":\"$CODE\",\"name\":\"$NAME\"}" "$BASE/api/orca/pair" 2>/dev/null)
http=$(printf '%s\n' "$resp" | tail -n 1)
body=$(printf '%s\n' "$resp" | sed '$d')
num() { printf '%s' "$body" | sed -n "s/.*\"$1\":\([0-9][0-9]*\).*/\1/p"; }
case "$http" in
  200) ;;
  404)
    echo "STATUS=off"
    finish
    ;;
  401)
    echo "STATUS=bad-code"
    echo "LEFT=$(num left)"
    finish
    ;;
  423)
    echo "STATUS=paused"
    case "$body" in *'"stopped"'*) echo "STOPPED=1" ;; *) echo "LEFT_S=$(num leftS)" ;; esac
    finish
    ;;
  409)
    echo "STATUS=full"
    finish
    ;;
  429)
    echo "STATUS=retry"
    finish
    ;;
  *)
    echo "STATUS=error"
    echo "HTTP=$http"
    finish
    ;;
esac
token=$(printf '%s' "$body" | sed -n 's/.*"token":"\(tfo_[0-9a-f]\{64\}\)".*/\1/p')
if [ -z "$token" ]; then
  echo "STATUS=error"
  finish
fi

# 3) 寫 ~/.applebox-canvas（orca-token、port、auth-header、canvas.json）
# 0101 資安低-2（對齊 ps1）：任何一步失敗、讀回不等於 token、權限不是 600 ＝ STATUS=failed，不登記、不回 paired；暫存檔清掉
umask 077
saved=0
if mkdir -p "$DIR" 2>/dev/null && chmod 700 "$DIR" 2>/dev/null &&
  printf '%s\n' "$token" > "$DIR/orca-token.tmp" 2>/dev/null && chmod 600 "$DIR/orca-token.tmp" 2>/dev/null &&
  mv -f "$DIR/orca-token.tmp" "$DIR/orca-token" 2>/dev/null; then
  if [ "$(tr -d ' \r\n' < "$DIR/orca-token" 2>/dev/null)" = "$token" ]; then saved=1; fi
  # 權限讀回：Mac／Linux 要是 -rw-------（Windows 的 Git Bash 模擬不了檔案權限，那邊靠 ps1 的 icacls）
  case "$(uname -s 2>/dev/null)" in
    MINGW* | MSYS* | CYGWIN*) ;;
    *) case "$(ls -l "$DIR/orca-token" 2>/dev/null)" in -rw-------*) ;; *) saved=0 ;; esac ;;
  esac
fi
if [ "$saved" != "1" ]; then
  rm -f "$DIR/orca-token.tmp" 2>/dev/null
  token=''
  echo "STATUS=failed"
  finish
fi
token=''
printf '%s\n' "$PORT" > "$DIR/port" && chmod 644 "$DIR/port"
# auth-header 開頭兩行由這裡寫（lsof 的位置照上面找到的那支），其餘照下面原樣
sq_lsof=$(printf '%s' "$LSOF" | sed "s/'/'\\\\''/g")
{
  echo '#!/bin/sh'
  printf "LSOF='%s'\n" "$sq_lsof"
  cat <<'AUTH_HEADER_EOF'
# Apple Box：讀 orca-token，比對埠，輸出 Claude Code headersHelper 要的 JSON。埠對不上不輸出（不把密碼送到別的程式）。
# 0101 資安中-1：給密碼前先用 lsof 驗埠上是不是自己的 Toonflow（目前使用者在聽、沒有別人的程序），不是就不給。
d=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
want="$1"
cur=$(tr -d ' \r\n' < "$d/port" 2>/dev/null)
if [ -z "$cur" ]; then echo "還沒配對 Apple Box：請打 /applebox:pair 重新配對" >&2; exit 1; fi
if [ -n "$want" ] && [ "$cur" != "$want" ]; then echo "Apple Box 換到埠 $cur，請打 /applebox:pair 重新配對" >&2; exit 1; fi
case "$cur" in *[!0-9]*) echo "還沒配對 Apple Box：請打 /applebox:pair 重新配對" >&2; exit 1 ;; esac
mine=""
[ -n "$LSOF" ] && mine=$("$LSOF" -nP -a -iTCP:"$cur" -sTCP:LISTEN -u "$(id -u)" -t 2>/dev/null | sort -u | tr '\n' ' ')
all=""
[ -n "$mine" ] && all=$("$LSOF" -nP -a -iTCP:"$cur" -sTCP:LISTEN -t 2>/dev/null | sort -u | tr '\n' ' ')
if [ -z "$mine" ] || [ "$all" != "$mine" ]; then echo "找不到你自己的 Toonflow：埠 $cur 上不是你這個帳號開的 Apple Box，不送連線密碼" >&2; exit 1; fi
t=$(tr -d ' \r\n' < "$d/orca-token" 2>/dev/null)
case "$t" in tfo_*) ;; *) echo "找不到 Apple Box 的連線密碼：請打 /applebox:pair 重新配對" >&2; exit 1 ;; esac
case "${t#tfo_}" in *[!0-9a-f]*) echo "找不到 Apple Box 的連線密碼：請打 /applebox:pair 重新配對" >&2; exit 1 ;; esac
if [ ${#t} -ne 68 ]; then echo "找不到 Apple Box 的連線密碼：請打 /applebox:pair 重新配對" >&2; exit 1; fi
printf '{"Authorization":"Bearer %s"}' "$t"
AUTH_HEADER_EOF
} > "$DIR/auth-header.sh"
chmod 700 "$DIR/auth-header.sh"
sq=$(printf '%s' "$DIR/auth-header.sh" | sed "s/'/'\\\\''/g")
helper=$(printf "/bin/sh '%s' %s" "$sq" "$PORT" | sed 's/\\/\\\\/g; s/"/\\"/g')
printf '{"type":"http","url":"%s/api/orca/mcp","headersHelper":"%s"}\n' "$BASE" "$helper" > "$DIR/canvas.json"
chmod 644 "$DIR/canvas.json"

# 4) 登記（命令列裡沒有密碼）。Toonflow 版只有一個入口（/api/orca/mcp）；舊畫布留下的 applebox-canvas-ab 一起拿掉，免得留一條連不上的
reg=failed
if [ "$TARGET" = "codex" ]; then
  "$CODEX_BIN" mcp remove applebox-canvas >/dev/null 2>&1
  "$CODEX_BIN" mcp remove applebox-canvas-ab >/dev/null 2>&1
  if "$CODEX_BIN" mcp add applebox-canvas --url "$BASE/api/orca/mcp" --bearer-token-env-var APPLEBOX_CANVAS_TOKEN >/dev/null 2>&1; then
    reg=codex
  fi
else
  "$CLAUDE_BIN" mcp remove --scope user applebox-canvas >/dev/null 2>&1
  "$CLAUDE_BIN" mcp remove --scope user applebox-canvas-ab >/dev/null 2>&1
  if "$CLAUDE_BIN" mcp add-json --scope user applebox-canvas "$(cat "$DIR/canvas.json")" >/dev/null 2>&1; then
    reg=claude
  fi
fi
echo "STATUS=paired"
echo "REGISTERED=$reg"
echo "PORT=$PORT"
[ "$TARGET" = "codex" ] && echo 'PROFILE_LINE=export APPLEBOX_CANVAS_TOKEN="$(cat ~/.applebox-canvas/orca-token 2>/dev/null)"'
finish
