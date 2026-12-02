# 專案範圍與授權聲明

- 此套件包含此前在本專題對話中建立或提供的 CORDIC/EML SystemVerilog RTL、ModelSim Testbench、HEX、測試截圖和文件。
- **沒有包含 Microchip 的 Mi-V CPU 原廠 RTL、Libero、SoftConsole、ModelSim、板級參考工程或其他第三方閉源 IP**；完整 CPU ModelSim 驗證需自行依法取得相關原廠元件和編譯環境。
- 早期檔案中某些 ln/exp 來源已在先前的專案套件整理過，並非本次環境重新執行編譯；相關 PASS 來自用戶提供的 ModelSim 截圖。EML 也以用戶提供的成功 Transcript 為證據，本套件未重新在此執行 ModelSim。
- C 語言參考檔用於說明 MMIO 流程，若不具有原始 SoftConsole 專案的完整版本、Makefile、linker script、編譯選項，不保證重新編譯產生逐位元完全相同的 HEX。
- 不能由模擬週期推論 FPGA 資源使用、Fmax、功耗、板上性能。
- 本套件並不代表授予使用者對未經團隊授權或第三方檔案的公開散布權；上傳 GitHub 前請檢查資料來源及權利。若確定所有自寫程式碼的權屬和授權意願，才另行加入合適的開源 LICENSE。
- 當前選入 README 的 ModelSim 截圖以裁切局部方式避開部分不必要的個人主機資訊；正式公開前仍請自行再次檢查所有圖片與檔案中的 Windows 路徑、帳號、姓名、敏感資訊。
