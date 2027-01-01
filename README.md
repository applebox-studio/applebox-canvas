# Apple Box 桌面版（畫布）

Apple Box 桌面版是裝在你自己電腦上的 App，用來排分鏡、生圖、生影片，成品會同步到 Apple Box 主控台的同一個專案。它改自開源的 Toonflow（MIT 授權）。

- **下載（測試版）**：<https://github.com/applebox-studio/applebox-desktop-beta/releases/tag/applebox-beta>
- **系統需求**：
  - Mac：macOS 14（Sonoma）以上，Apple 晶片或 Intel 都可以，兩種各有一個安裝檔。
  - Windows：Windows 10（1809 版）以上，64 位元（x64）。
  - AI 助手外掛需要桌面版 2.1.4 以上。
  - 列出、打開雲端畫布需要桌面版 2.1.5 以上。
- **這個倉庫放的**：Claude Code／Codex 的 Apple Box 外掛（在 `plugin/`），和這份安裝說明。桌面版的安裝檔不放在這裡，放在上面的下載頁。

## 給客人

最簡單的裝法：把這一頁的網址丟給你電腦上的 Claude Code 或 Codex，跟它說：

> 照這份說明帶我裝 Apple Box

它會一步一步帶你裝。系統設定、安全提示的按鈕都由你自己按；Apple Box 帳號也由你自己在瀏覽器登入，它不會碰。

想自己裝，就照下面第 0～7 步做。

## 給 AI 助手：先讀這段規矩

你是客人電腦上的 AI 助手，要一步一步帶客人裝好「Apple Box 桌面版」。

1. **用客人的語言**，一次只講一步。等客人說「好了」或貼出畫面上的字，再講下一步。
2. **只帶路，不代按**：
   - 系統設定、安全性提示、確認窗的每一顆按鈕，都由客人自己按。
   - 你可以跑的指令，只有本說明列出的「唯讀檢查」：看晶片和系統版本、算 sha256、看檔案在不在。
3. **不讀、不印、不存任何密碼和金鑰**：
   - Apple Box 金鑰、Touch ID、登入密碼、鑰匙圈、`~/.claude*`、`~/.codex*`、瀏覽器登入檔都不碰。
   - 需要貼金鑰的地方，請客人自己貼進 App 或外掛跳出的欄位。**不要叫客人把金鑰貼進對話。**
   - 客人不小心把金鑰貼進對話，就請他到 Apple Box「設定」把那把金鑰撤銷，再重建一把。
4. **不猜**：
   - 畫面上的字跟本說明對不上，就請客人照抄原字或截圖給你看，照他看到的畫面帶。
   - 本說明沒寫到的情況，就說「這步說明沒寫，建議問 Apple Box 客服」，不要自己發明繞路。
5. **不關系統的安全檢查**：不要叫客人跑任何拿掉下載標記、關掉 Gatekeeper 或 SmartScreen 的指令。
6. **花錢照客人的設定走，你不替他做決定**：
   - 安裝和連線都不花錢。
   - 第 7 步生圖會花錢，照第 7 步告訴客人什麼時候會先跳報價卡。
   - 跳報價卡時，由客人自己看、自己決定按不按。

---

## 第 0 步：確認是哪種電腦

請客人說是 Mac 還是 Windows。不確定的話，可以跑下面這行唯讀指令：

- **Mac**（終端機）：`sw_vers -productVersion; sysctl -n hw.optional.arm64`
  - 第一行是 macOS 版本，要 **14 以上**；低於 14 就停下來，跟客人說這台跑不了，不要繞路。
  - 第二行是 `1`：Apple 晶片，用 `AppleBox-mac-arm64.dmg`。
  - 第二行是 `0` 或沒有值：Intel，用 `AppleBox-mac-x64.dmg`。
- **Windows**（PowerShell）：`[Environment]::OSVersion.Version; [Environment]::Is64BitOperatingSystem`
  - 要 Windows 10 組建 17763（1809 版）以上，而且第二行要是 `True`（64 位元）。不符合就停下來，跟客人說這台跑不了。

## 第 1 步：下載安裝檔

請客人用瀏覽器打開下載頁：<https://github.com/applebox-studio/applebox-desktop-beta/releases/tag/applebox-beta>

| 電腦 | 檔名 |
|---|---|
| Windows（x64） | `AppleBox-win-x64-Setup.exe` |
| Mac（Apple 晶片） | `AppleBox-mac-arm64.dmg` |
| Mac（Intel） | `AppleBox-mac-x64.dmg` |

**只從這個網址下載。** 別人轉傳的檔案、其他網站的同名檔都不要用。

## 第 2 步：核對檔案沒被改過（sha256）

下載好之後，你（AI 助手）可以代跑這行唯讀指令：

- **Mac**：`shasum -a 256 ~/Downloads/AppleBox-mac-arm64.dmg`（Intel 把檔名換成 `AppleBox-mac-x64.dmg`）
- **Windows**：`Get-FileHash "$env:USERPROFILE\Downloads\AppleBox-win-x64-Setup.exe" -Algorithm SHA256`

算出來的值，要跟同一個下載頁附檔 `SHA256SUMS.txt` 裡同檔名那一行**完全一樣**。下載頁本文的「檔案校對碼」表格也有同一組值。

**不一樣就停下來。** 請客人刪掉檔案，重新下載一次；還是不一樣，就不要安裝，回報 Apple Box 客服。

## 第 3 步：安裝

**Windows：**
1. 雙擊 `AppleBox-win-x64-Setup.exe`。
2. 如果跳出藍色的「Windows 已保護您的電腦」，請客人先按「其他資訊」，再按「仍要執行」。
   - 這是因為安裝檔還沒做程式碼簽章，系統才會提醒。
3. 照安裝畫面按下一步，按鈕由客人自己按。
   - 只裝給目前登入的這個使用者，**不需要管理員權限**。
   - 如果跳出「是否允許這個 App 變更你的裝置」，請客人先按「否」，把畫面上的字照抄給你，不要改用管理員身分硬裝。
4. 測試版會裝成「**Apple Box 測試版**」，有自己的資料夾和桌面捷徑，可以跟正式版的「Apple Box」同時存在。
   - 安裝資料夾請用預設值，不要選到正式版的資料夾；選到的話，安裝程式會停下來，不覆蓋。

**Mac：**
1. 雙擊下載好的 .dmg，會打開一個視窗。
2. 把「Apple Box」拖到旁邊的「應用程式」資料夾。
   - 測試版跟正式版是同一個 App。電腦上已經有 Apple Box 的話，這一步會取代原本那個。
3. 拖完可以推出那個 dmg。

## 第 4 步：第一次打開

**Windows**：從桌面捷徑「Apple Box 測試版」打開，然後跳到第 5 步。

**Mac**：安裝檔還沒做 Apple 公證，第一次打開會被系統擋一次，這是正常的。先請客人雙擊「應用程式」裡的「Apple Box」一次；跳出提醒窗時，**不要按「丟到垃圾桶」**。接著照客人的 macOS 版本放行（版本看第 0 步）：

**macOS 15（Sequoia）以上：**
1. 選擇「蘋果」選單 >「系統設定」，然後按一下側邊欄中的「隱私權與安全性」（可能要往下捲）。
2. 前往「安全性」，找到 Apple Box 被阻擋的那一行，按一下「**強制打開**」。
   - 這顆按鈕在嘗試打開 App 之後大約一小時內可以按。沒看到的話，請客人再雙擊一次 Apple Box，再回來看。
3. 再跳出確認窗時，按一下「**打開**」。
4. 輸入登入密碼（或 Touch ID），然後按一下「好」。**由客人自己輸入**，你不要問密碼。

**macOS 14（Sonoma）：**
1. 在 Finder 打開「應用程式」，找到「Apple Box」。不要用「啟動台」做這一步。
2. 按住 Control 鍵並按一下 App 圖像，從快速鍵選單中選擇「**打開**」。
3. 跳出確認窗時，按一下「**打開**」。
   - 也可以改到「系統設定 › 隱私權與安全性」，按一下「**強制打開**」（嘗試打開後大約一小時內可以按）。

放行一次就好，之後雙擊就會直接打開。畫面上的字跟這裡不一樣的話，請客人照抄給你，不要叫他重複放行。

（出處：Apple 支援「打開來自未知開發者的 Mac App」macOS Sequoia 15 版、「打開來自未識別開發者的 Mac App」macOS Sonoma 14 版，以及「在 Mac 上安全地開啟 App」。）

## 第 5 步：用 Apple Box 帳號登入

1. 在 App 裡打開「**設定 › Apple Box 帳號**」，按「**登入 Apple Box 帳號**」。
2. 瀏覽器會打開 Apple Box。請客人**自己**登入（帳號密碼你不要問），核對瀏覽器上的確認碼跟 App 上的一樣，再按「**確認連接**」。
3. 回到 App，看到已連上就好，不用貼金鑰。

**備用：貼金鑰（只在登入按鈕壞了、按了沒反應或登不進去時用）**
1. 請客人登入 Apple Box 主控台，到「設定」建立一把金鑰（`ab_live_` 開頭，選讀寫等級）。金鑰只顯示一次，請客人自己按複製。**不要貼給你，也不要貼進這個對話。**
2. 在 App 打開「設定 › 媒體模型 › Apple Box › 編輯模型」，請客人把金鑰貼進 API Key 欄並儲存。
3. 還是不行，就看教學頁：<https://applebox.cc/lightcraft#/canvas-guide>

## 第 6 步（可選）：在 Claude Code 或 Codex 裡用 Apple Box

**Claude Code 外掛**：請客人自己在 Claude Code 依序貼這兩行，你不要代貼。
```
/plugin marketplace add applebox-studio/applebox-canvas
/plugin install applebox@applebox
```
- 第二行會跳出「Apple Box 金鑰」欄位，請客人自己貼金鑰（照第 5 步「備用」第 1 點建一把）。金鑰不會寫進任何設定檔或專案。
- 裝好後可以用：
  - `/applebox:canvas`：打開 Apple Box。開著就叫到前面，有裝就啟動，沒裝就給下載頁。
  - `/applebox:install`：一鍵安裝，要客人**親自打**才會跑。會先講四步，客人說好才開始：
    1. 從上面的下載頁下載這台電腦用的安裝檔（Windows x64、Mac Apple 晶片或 Intel 都支援）。
    2. 讀同一個下載頁的 `SHA256SUMS.txt`，核對安裝檔的 sha256；對不上就刪檔、停止，不重試、不換網址。
    3. 安裝（只裝給目前這個帳號，不用管理員權限）。
    4. 打開 Apple Box。
  - `/applebox:pair <配對碼>`：把這個 Claude 分頁接上開著的 Apple Box，可以直接讀畫布、加節點、排版。這條連線**不開放會花錢的工具**。
    - 配對碼在 App「設定 › Orca 連線」打開「允許 Orca 連線」後，按「產生配對碼」取得：6 位數，60 秒內有效，只能用一次。
    - 外掛只會連這台電腦 127.0.0.1 上、客人自己帳號開的 Apple Box（`/api/orca/pair`）。
- 外掛不會自動更新。請客人自己打 `/plugin`，到 **Marketplaces** 分頁選 applebox，打開自動更新。

**Codex**：
```
codex plugin marketplace add applebox-studio/applebox-canvas
codex plugin add applebox@applebox
codex mcp login applebox
```
- 瀏覽器會跳出 Apple Box。請客人自己登入、按「允許」；只想讓它看、不讓它送出生成，按允許前把「寫入」取消勾選。
- 看到「Authentication complete」和「Successfully logged in」就連好了。要撤銷：到 Apple Box「設定 › MCP 設定 › 已授權的連接器」。

外掛的完整說明見 [`plugin/README.md`](plugin/README.md)。

## 第 7 步：生第一張圖

1. 在 App 裡選一個專案，用一句白話描述想要的圖，例如「一隻戴紅圍巾的柴犬，坐在雪地，水彩風」。
2. **在 App 裡會不會先問**，看「自動送」開關：
   - **關著（預設）**：每一筆送出前都會跳報價卡，客人按「繼續」才送。
   - **開著**：估價 US$30 以下、而且在這次設的上限內，才直接送；超過 US$30、超過上限或估不出價，照樣跳卡。影片送出當下的正式報價如果比較高，不送、不扣錢，改用正式報價跳卡。
   - 請客人自己看金額、自己決定按不按。
3. **在 Claude Code 外掛或 Codex 對話裡直接叫它生**，就照 Apple Box 平台的自動送設定走，實際規則以客人 Apple Box「設定」頁顯示的為準。
4. 生好的圖會出現在 App 裡，打開主控台同一個專案也看得到。

---

## 遇到問題

| 情況 | 怎麼帶 |
|---|---|
| sha256 對不上 | 刪檔重下；還是不對就不要裝，回報客服 |
| macOS 低於 14，或 Windows 低於 10 的 1809 版、不是 64 位元 | 這台跑不了，不要繞路 |
| Windows 安裝程式說「所選目錄已有正式版 Apple Box」 | 測試版請用預設的安裝資料夾，不要選正式版的資料夾 |
| Mac 找不到「強制打開」 | 請客人先再雙擊一次 Apple Box（被擋過才會出現，而且大約一小時內有效），再截圖給你看 |
| 不小心按了「丟到垃圾桶」 | 到垃圾桶把 App 拖回「應用程式」，或從第 1 步重新下載 |
| 登入按了沒反應、登不進去 | 走第 5 步「備用：貼金鑰」；還是不行就看教學頁 |
| `/applebox:pair` 說配對碼不對或過期 | 到 App「設定 › Orca 連線」再按一次「產生配對碼」，拿到就馬上貼（60 秒內） |
| 「檢查更新」顯示已是最新 | 正常：下載頁上的版本沒有比你現在用的新 |
| 第一次用到影音功能時 FFmpeg 下載失敗 | 到 App 的 FFmpeg 設定換一個下載來源（例如改 GitHub 官方）再試 |
| 畫面字樣跟說明不同 | 照客人看到的畫面帶；說明沒寫的，就建議問客服，不要猜 |

## 授權

- 本倉庫內容採 MIT（見 `LICENSE`）。
- Apple Box 桌面版改自 Toonflow（https://github.com/HBAI-Ltd/Toonflow-app，MIT）。原版權聲明和授權全文附在每一版下載頁的 `LICENSE-Toonflow.txt`。
- **FFmpeg 不隨安裝包附帶。** 第一次用到影音功能時，App 會自動下載 FFmpeg（ffmpeg-static b6.1.1 的預編譯程式）。下載完先用 App 內建、固定的 sha256 核對，對得上才解壓使用，對不上就不裝、不執行。
  - 下載來源可以在設定裡選，預設是 npmmirror，可以改成 GitHub 官方（eugeneware/ffmpeg-static）。
  - FFmpeg 依它自己的授權條款（GPL）。
