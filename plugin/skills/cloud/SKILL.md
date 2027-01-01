---
name: cloud
description: 列出或打開 Apple Box 的雲端畫布（在已配對的 Apple Box 桌面程式裡開）。使用者說「列雲端畫布」「我有哪些雲端畫布」「開雲端畫布 海底」「打開那張雲端畫布」時用；要先用 /applebox:pair 接上畫布。不生成、不花錢。
---

# 列雲端畫布／開雲端畫布

雲端畫布存在使用者的 Apple Box 專案裡，要在他電腦上的 Apple Box 桌面程式（畫布）打開。這個技能用畫布連線 `applebox-canvas`（/applebox:pair 配對時登記的那條）上的兩個工具：

- `listCloudCanvases`：列出目前 Apple Box 專案的雲端畫布，每張有 `docId`、`pid`（專案編號）、`name`（名字）、`editing`（誰正在編輯，沒人就是空的）。
- `openCloudCanvas`：帶 `args.docId` 在 Apple Box 打開那張，回 `name`、`readonly`、`reason`、`notices`。

Claude Code 裡工具叫 `mcp__applebox-canvas__listCloudCanvases`、`mcp__applebox-canvas__openCloudCanvas`；Codex 裡是 applebox-canvas 伺服器的同名工具。

## 做法

1. **列**：叫一次 `listCloudCanvases`（`args` 給 `{}`）。照清單用一兩句白話回：幾張、每張的名字；`editing` 有名字的標「某某正在編輯」。清單是空的就說「這個專案還沒有雲端畫布」。
2. **開**：使用者指定哪一張（名字或第幾張），從清單找到那張的 `docId`，叫 `openCloudCanvas`（`args` 給 `{"docId": <數字>}`）。
   - 名字對不上、同名好幾張、或他沒講清楚是哪張：先把候選列給他問，不要猜。
   - 還沒列過就先列一次再開，不要自己編 `docId`。
3. 看 `openCloudCanvas` 回來的結果：
   - `readonly` 是 false：說「打開了，Apple Box 上現在是這張」。
   - `readonly` 是 true：照 `notices` 講原因（別人正在編輯、已封存、他在這個專案只能看、新版程式存的），說這張**只能看**。接下來不要去改這張（加節點、移動、連線、排版都會被擋），要改請他等對方關掉、解封或換有編輯權限的帳號。
   - `notices` 裡有「素材抓不到」「還沒存上雲端的改動」：照原話轉給他。
4. 開好之後可以照平常的畫布工具操作（讀畫布、加節點、排版）；改動 Apple Box 會自動存上雲端。

## 錯誤怎麼回

- 連不上、`applebox-canvas` 工具不在：還沒配對或連線被移除了，請他先打 /applebox:pair（配對碼在 Apple Box「設定 › Orca 連線」）。
- 「請先在 Apple Box 登入並選好專案」「還沒登入 Apple Box」：請他在 Apple Box 桌面程式登入、選好專案再說一次。
- 「请先打开 Toonflow 桌面或网页」：Apple Box 沒開，請他先打開（可以用 /applebox:canvas）。
- 其他錯誤照原話轉，不要換別的方法硬開，也不要重試很多次。

## 不做的事

- **不生成、不花錢**：這兩個工具只列和開，不報價、不送單。要生圖、生影片走外掛自己的 `applebox`（照平台規矩先報價），或請他在 Apple Box 裡按。
- **不刪、不封存、不分享、不改名**雲端畫布：這條連線沒開這些，請他在 Apple Box 的雲端畫布清單自己按。
- 只走上面這兩個 MCP 工具，不直接打 Apple Box 或本機的 API，不去翻 `AppleBox雲端_…` 資料夾。
- 不印、不讀連線密碼（`~/.applebox-canvas/orca-token`）。
