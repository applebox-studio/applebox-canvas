---
name: pair
description: 把這個 Claude 分頁接上開著的 Apple Box 桌面程式（畫布），讓你在這裡直接操作畫布（讀畫布、加節點、排版；花錢的工具不開放）。使用者打 /applebox:pair <配對碼>，或說「配對畫布 <配對碼>」「接上 Apple Box 畫布」時用。配對碼在 Apple Box「設定 › Orca 連線」按「產生配對碼」。
---

# 接上 Apple Box 畫布（一行配對）

在 Apple Box「設定 › Orca 連線」打開「允許 Orca 連線」，再按「產生配對碼」，會顯示一組 6 位數配對碼（例如 `123 456`，60 秒內有效、只能用一次）。這個技能拿配對碼向這台電腦上開著的 Apple Box 換一把連線密碼，存在這台電腦的 `~/.applebox-canvas/`，再把連線 `applebox-canvas`（畫布工具）登記到 Claude Code 的使用者層設定。

## 做法

1. 使用者要給配對碼。沒給就請他到 Apple Box「設定 › Orca 連線」按「產生配對碼」再複製，不要自己猜。60 秒就過期，請他拿到馬上貼。
2. 照使用者的系統跑**一次**下面的指令，把 `<配對碼>` 換成他給的碼，其他原樣照抄：
   - Windows：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/pair-canvas.ps1" <配對碼>`
   - Mac：`sh "${CLAUDE_SKILL_DIR}/scripts/pair-canvas.sh" <配對碼>`
   - 在 Codex 裡沒有 `${CLAUDE_SKILL_DIR}` 這個代換：它就是這份 SKILL.md 所在的資料夾，自己換成完整路徑再跑，並在配對碼後面加一個參數 `codex`。
3. 看輸出的 `STATUS=` 那行，用一兩句白話回：
   - `paired`：接好了。
     - `REGISTERED=claude`：請使用者打 `/reload-plugins` 或開一個新的分頁，就能用畫布工具。
     - `REGISTERED=codex`：把 `PROFILE_LINE=` 後面那一行給他，請他自己貼進啟動檔（PowerShell 是 `$PROFILE`，Mac 是 `~/.zshrc`），再開一個新的終端機。
     - `REGISTERED=failed`：密碼已存好，但這台找不到 claude／codex 指令；請他裝好 Claude Code（或 Codex）後，在 Apple Box 設定移除這筆、拿新的配對碼再配一次。
   - `bad-format`：給的不是 6 位數字（沒有送出，不算錯一次）。請他再看一次 Apple Box 上顯示的 6 位數。
   - `bad-code`：配對碼不對或過期了，`LEFT=` 是還能錯幾次。請他到 Apple Box 設定按「產生配對碼」拿新的一組再試。
   - `paused`：試錯太多次，配對暫停中（`LEFT_S=` 秒後可以再試）。有 `STOPPED=1` 時要在 Apple Box 設定把「允許 Orca 連線」關掉再打開。
   - `off`：Apple Box 設定裡「允許 Orca 連線」沒開。請他打開後按「產生配對碼」再給你。
   - `no-canvas`：這台電腦沒有開著的 Apple Box。請他先打開（可以用 /applebox:canvas）。
  - `not-mine`（帶 `MSG=找不到你自己的 Toonflow…`）：有程式在 Apple Box 的埠上回應，但不是他這個帳號開的 Apple Box（可能是同一台電腦別的帳號的程式），配對碼沒送出去。照 MSG 跟他說，請他確認自己這個帳號有打開 Apple Box；同一台電腦有別人在用時，請他留意是不是有別人的程式。不要自己改埠或重試別的方法。
   - `refused`：Claude 的設定資料夾在 git 專案裡，為了不讓密碼被 git 帶走沒有寫。請他換到一般分頁再配。
   - `full`：已連線的程式滿 5 個，請他在 Apple Box「設定 › Orca 連線」的「已接的程式」移除一個。
   - `retry`：請求太頻繁，等一秒再跑一次。
   - `failed`：配對碼換到了，但密碼存不進這台電腦（資料夾權限或路徑有問題），所以沒有登記。請他在 Apple Box「設定 › Orca 連線」把清單裡新多的那筆「Orca（Claude Code）」移除，修好資料夾權限再配一次。
4. **不要印連線密碼**，也不要去讀 `~/.applebox-canvas/orca-token`。腳本本來就不會把密碼印出來。

## 要知道的

- **每個 Claude 帳號配一次**：Orca 每個 Claude 帳號有自己的設定資料夾，換到別的帳號的分頁要再配一次（算第二個連線）。
- 這條連線只開畫布與文件的讀寫（讀畫布、加節點、移動、連線、排版等），**會花錢的工具不開放**；要生成請他在 Apple Box 裡按，或用外掛自己的 `applebox` 照平台規矩先報價。
- 也能列出、打開 Apple Box 專案裡的**雲端畫布**（`listCloudCanvases`、`openCloudCanvas`，做法見 /applebox:cloud）。唯讀的雲端畫布（別人正在編輯、已封存、他在專案裡只能看）打開後只能看，加節點、移動、連線這些寫入會被 Apple Box 擋下來。
- 主人可以隨時在 Apple Box「設定 › Orca 連線」移除這筆（10 分鐘內可以復原），或把「允許 Orca 連線」關掉（全部作廢）；30 天沒用也會自動作廢。之後這邊的畫布工具會連不上，要再用新的配對碼配一次。
- Apple Box 換了埠（10588 被別的程式佔走時會往後換），畫布工具也會連不上：再打 /applebox:pair 配一次。
- 這條連線跟外掛自己的 `applebox`（客人自己的 Apple Box 金鑰）是分開的；在這裡送單不經過畫布，照平台自己的規矩。
