# 如何把完整專題放上 GitHub（Windows）

## 方法 A：使用 GitHub 網頁（不用 Git 指令）

1. 先下載完整 GitHub 專案 `.zip`，在電腦按右鍵 **全部解壓縮**。**不要只把 ZIP 丟到 GitHub：GitHub 不會自動解壓並顯示其中的 README。**
2. 登入 [GitHub](https://github.com)，按右上方 `+` → `New repository`。
3. Repository name 可以使用 `MiV-RV32-CORDIC-LN-EXP-EML`，選擇公開或私人（如有團隊與學校授權疑慮，先選 Private）。
4. 進入新 Repository，點 **Add file → Upload files**，把**解壓後資料夾裡的內容**拖入上傳區。確認包含根目錄 `README.md`、`rtl/`、`sim/`、`firmware/`、`assets/`、`docs/`、`results/`、`scripts/`。
5. 確認沒有憑證、個資、原廠 CPU IP、`.elf`、整個 Libero 專案，再按 **Commit changes**。
6. 回到首頁，GitHub 應自動渲染 `README.md`、數據表和圖片。

若瀏覽器拖曳**資料夾**後沒有保持子目錄結構，請改用下方 GitHub Desktop 方法，較可靠。

## 方法 B：GitHub Desktop（推薦保留資料夾結構）

1. 安裝並登入 GitHub Desktop。
2. `File → Add Local Repository`，選擇解壓後資料夾；若提示不是 Git Repo，選 `Create a Repository Here`。
3. `Commit to main`，輸入例如 `Initial ln exp EML RTL project`。
4. 點 `Publish repository`；公開前先選 Private，再視團隊授權與資料檢查決定是否公開。

## 建議的上傳前清單

- `README.md` 在最外層。
- 圖片是 `assets/screenshots/*.png`，相對路徑不變。
- 保留 `firmware/mi-vuse_eml10.hex`、實際 `.sv` 和 `results/*.csv`。
- 確認 `NOTICE.md` 的授權／工具限制已經閱讀。
- 不要把 Microchip 原廠的 `miv_rv32_hart_merged.v` 當成自己的作品上傳。
- 原本成功的完整 SoftConsole `mivuse.c` 如要上傳，先取得該檔案及其引用來源的公開授權；本包現有 `*_reference.c` 僅是流程參考。

## 教授報告展示順序

GitHub README 系統架構 → EML 公式與十通道硬體 → RTL/MMIO PASS 截圖 → 真正 CPU PASS 截圖 → 系統週期圖表 → 1.438× EML 加速比 → 技術限制與未來工作。
