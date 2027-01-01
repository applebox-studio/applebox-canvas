---
name: install
description: 幫使用者下載並安裝 Apple Box 桌面程式（畫布）。Claude Code 只有使用者親自打 /applebox:install 才會跑；Codex 只在使用者明講「幫我裝畫布」「安裝 Apple Box 畫布」時用。打開畫布用 canvas 技能。
disable-model-invocation: true
---

# 安裝 Apple Box 桌面程式（畫布）

這個技能會**從網路下載一個程式並在使用者電腦上安裝、執行**。所以一定要先講清楚、等他說好，跑的時候讓他看得到整串指令、自己按允許。

## 跑之前：先講清楚，等他說好

先用白話把下面四步講給使用者聽，問他「要我現在開始嗎？」。**他明講好、可以、裝吧，才跑。** 他沒回或說不要，就不跑，改給教學頁 https://applebox.cc/lightcraft#/canvas-guide。

1. **下載**：從 Apple Box 的 GitHub 發布頁（`applebox-studio/applebox-desktop-beta` 的 `applebox-beta`，現在是測試版）下載 Apple Box 的安裝檔（Mac 的 Apple 晶片是 `AppleBox-mac-arm64.dmg`、Intel Mac 是 `AppleBox-mac-x64.dmg`，腳本自己判斷；Windows 是 `AppleBox-win-x64-Setup.exe`）。下載前先讀同一個發布頁上的兩份檔案清單（`SHA256SUMS.txt` 和 `appleBoxRelease.json`），拿到現在的版本和這個檔該有的 sha256、大小。
2. **核對 sha256**：兩份清單寫的 sha256 要一致，下載的檔案 sha256 和大小也要跟清單一樣；清單取不到、格式不對、沒有這台電腦的版本、兩份對不上，都會在下載前停下、不裝；檔案對不上就刪掉、停止，不會重試。
3. **安裝**：Mac 複製到「應用程式」資料夾（不是管理員帳號就裝到自己的「應用程式」資料夾，不會要密碼）；Windows 執行安裝檔（安裝畫面要他自己按下一步），只裝給目前這個帳號，不會跳系統管理員確認。
4. **打開**：裝好後打開 Apple Box。到「設定 › Apple Box 帳號」按「登入 Apple Box 帳號」，瀏覽器會打開 Apple Box，核對確認碼一樣再按「確認連接」，回到程式就連上了，不用貼金鑰。
   - Apple Box 帳號登入為主；進階貼金鑰只當備用：登入按鈕壞了、按了沒反應或登不進去，才請他到「Toonflow：設定 › 媒體模型 › Apple Box › 編輯模型」的 API Key 欄貼上 Apple Box 金鑰（可以用外掛那把；網站設定頁建的 `ab_live_` 開頭），不要貼在對話裡。還是不行就給教學頁 https://applebox.cc/lightcraft#/canvas-guide。

裝完、畫布打開之後還有**最後一步**（客人自己點，不是腳本做）：跟他說「外掛不會自動更新，請打 `/plugin` → **Marketplaces** 分頁選 applebox → 打開自動更新；以後出新版會自己更新」。

也要講兩件實話：
- 跑的時候 Claude Code 只會跳**一次**權限確認（四步是同一支腳本），請他看過整串指令再按允許。
- 這樣下載的檔案不會帶「從網路下載」的標記，所以 Mac／Windows **不會再跳安全警告**；檔案有沒有被換過，只靠跟同一個發布頁上兩份清單的 sha256 核對（清單和安裝檔在同一個地方，如果整個發布頁被人換掉，這個核對擋不住）。不放心就請他到教學頁自己下載。

**Codex 也照講**：Codex 每一步可能會問「允許這一次」，請他看過再按。**就算使用者在 Codex 開了完全放行（full access）模式，也一樣要先講四步、等他說好才跑**，不能因為不會跳確認就直接跑。

## 做法

1. 使用者說好之後，照他的系統跑**一次**，原樣照抄下面的指令，不要改、不要加參數：
   - Windows：`powershell.exe -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_SKILL_DIR}/scripts/install-canvas.ps1"`
   - Mac：`sh "${CLAUDE_SKILL_DIR}/scripts/install-canvas.sh"`
   - 在 Codex 裡沒有 `${CLAUDE_SKILL_DIR}` 這個代換：它就是這份 SKILL.md 所在的資料夾，自己換成完整路徑再跑。
2. 看輸出最後的 `RESULT=` 和 `MESSAGE=`，用一兩句白話回：
   - `installed`：裝好了，Apple Box 正在打開。提醒他到「設定 › Apple Box 帳號」按「登入 Apple Box 帳號」，在瀏覽器按「確認連接」就連上了，不用貼金鑰（`MESSAGE_KEY=` 那行）。
   - `canvas-running`：Apple Box 現在開著，請他先關掉，再叫你裝一次。
   - `unsupported-arch`：這台電腦的處理器既不是 Apple 晶片也不是 Intel（很少見），沒有對應的版本。照念 `MESSAGE=`、給教學頁，不要改裝別的版本或另外找下載。
   - `manifest-failed`：讀不到這一版的檔案清單（`SHA256SUMS.txt`／`appleBoxRelease.json` 取不到或格式不對），沒有下載安裝檔。照念 `MESSAGE=`，可以請他晚點再打一次 `/applebox:install`，或給教學頁；不要自己換網址去抓。
   - `platform-missing`：這一版的清單裡沒有這台電腦用的安裝檔，沒有下載。照念 `MESSAGE=`、給教學頁。
   - `manifest-mismatch`：**這是安全警示**：兩份檔案清單對不上（或寫的倉庫、tag 不對），已經在下載前停下。不要重試、不要換別的方法下載，請他到教學頁回報。
   - `sha-mismatch`：照念 `MESSAGE=`。**這是安全警示**：下載的檔案跟公布的不一樣，已經刪掉、停止了。不要重試、不要換別的網址或別的方法下載，請他到教學頁回報。
   - `download-failed`、`no-curl`、`install-failed`、`installed-not-found`、`not-released`、`error`：照念 `MESSAGE=`，給教學頁，讓他自己下載安裝。
3. 有 `NOTE=` 行就一起轉告。
4. `installed` 之後最後再說一句：「外掛不會自動更新，請打 `/plugin` → **Marketplaces** 分頁選 applebox → 打開自動更新；以後出新版會自己更新。」講清楚是**他自己**在 `/plugin` 點；你不替他開。

## 不做的事

- **失敗不重試、不換網址、不自己另寫指令**去下載、安裝、改權限。腳本停了就停了，給教學頁。
- 不准用 sudo、不准改系統的安全設定（Mac 的 Gatekeeper、Windows 的 SmartScreen、下載標記、執行原則），也不教使用者這樣做。
- 不碰金鑰：不讀、不印、不叫使用者把金鑰貼在對話裡。Apple Box 以帳號登入為主；真的要用備用的金鑰，請他自己貼在「Toonflow：設定 › 媒體模型 › Apple Box › 編輯模型」，不要貼在對話裡。
- 不碰錢、不打 Apple Box 的 API。
- 不替使用者開外掛自動更新：不寫任何 `~/.claude` 底下的檔、不改 settings（`settings.json`、`known_marketplaces.json` 都不碰），只請他自己在 `/plugin` 點。
