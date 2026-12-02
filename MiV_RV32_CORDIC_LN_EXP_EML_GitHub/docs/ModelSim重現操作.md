# ModelSim 操作指南（EML、ln、exp）

此 Repo 的實測證據來自原本的 ModelSim Microsemi Pro 2022.2／SoftConsole 2022.2 專題工程。**以下 `.do` 腳本依照本 Repo 的相對目錄編寫，已檢查檔案與模組名稱，但沒有在此容器重新執行 ModelSim；如環境不同，可能需調整 library 及編譯順序。**

## 0. 模擬前檢查

- repo 解壓縮到 Windows，例如 `C:/MiV_RV32_CORDIC_LN_EXP_EML_GitHub`。
- ModelSim 已能建立 `vlib`、執行 `vlog`，`presynth` 下已有你先前成功編譯的原廠 `miv_rv32_hart` 及 package；**空白 ModelSim 環境不能直接執行 CPU 完整測試**。
- 從 Repo 根目錄開啟 ModelSim，或在 Transcript 直接使用絕對路徑執行 `.do`。
- 功能測試不需要原廠 Mi-V CPU；只有 `sim/eml_cpu` 等 CPU 系統測試需要。

## 1. EML 十通道核心功能

在 ModelSim Transcript 輸入：

```tcl
cd {C:/MiV_RV32_CORDIC_LN_EXP_EML_GitHub}
do scripts/run_eml_10ch_core.do
```

預期終點：`ALL 10-CHANNEL EML RTL TESTS PASSED`。Testbench 驗證 EML `e^x−ln(y)` 在三批測試資料中的計算與非法輸入，且每批十通道迭代 16 cycles。

## 2. EML 十通道 MMIO 功能

```tcl
do scripts/run_eml_10ch_mmio.do
```

預期：`ALL 10CH EML MMIO TESTS PASSED`。檢查 premature READ、非法地址、signed/unsigned 延伸等。

## 3. EML 單條 lane／十筆依序 MMIO 功能

```tcl
do scripts/run_eml_1lane_mmio.do
```

預期：`ALL SERIAL 1-LANE EML MMIO TESTS PASSED`。這條 lane 包含一個 exp、一個 ln 核心，依序完成十筆 `(x,y)`。

## 4. 真正 Mi-V CPU + 十通道 EML（需要 `presynth` 原廠 CPU RTL）

```tcl
do scripts/run_eml_10ch_cpu.do
```

成功 Transcript 對照值：

```text
CPU LSU WRITE 60001040 <- c0de300a
CPU SYSTEM PERFORMANCE: EML, 10 input values
CPU_TOTAL_CYCLES         = 388
CPU_MMIO_TO_RAM_CYCLES   = 354
START_TO_CORE_DONE       = 18
CORE_BUSY_TO_DONE        = 16
CORE_DONE_TO_RAM_MARKER  = 266
FULL CPU + 10CH EML CORDIC INTEGRATION PASSED
```

`HEX` 已在 CPU Testbench 中嵌入，`firmware/mi-vuse_eml10.hex` 另提供原始 Intel HEX 備份與校驗。

## 5. 真正 Mi-V CPU + 單條 EML lane（同一份 EML 韌體）

```tcl
do scripts/run_eml_1lane_cpu.do
```

成功 Transcript 對照值：

```text
CPU LSU WRITE 60001040 <- c0de300a
CPU SYSTEM PERFORMANCE: EML 1-LANE SERIAL, 10 input values
CPU_TOTAL_CYCLES         = 558
CPU_MMIO_TO_RAM_CYCLES   = 524
START_TO_CORE_DONE       = 192
CORE_BUSY_TO_DONE        = 190
CORE_DONE_TO_RAM_MARKER  = 262
FULL CPU + 1-LANE SERIAL 10-INPUT EML INTEGRATION PASSED
```

**加速比：** `558/388=1.438×`。記錄 `CPU_TOTAL_CYCLES` 而不是直接把 `$finish` 時間當作系統效能。

## 6. ln／exp 基礎重現

分別使用 `rtl/ln`／`rtl/exp` 與 `sim/core`／`sim/mmio` 進行功能測試；CPU 端使用 `sim/cpu` 與 `sim/perf_cpu`，並載入對應 `presynth` 編譯結果。原本成功的核心測試程式是 `tb_cordic_perf_compare.sv`，對應 169 vs 16 cycles；請按模組相依順序編譯 `rtl/single_serial`、`rtl/ln`、`rtl/exp`。

此前上傳的 ln/exp 成功數據及完整分階段操作說明保留於 [`README.md`](../README.md) 及 `results/*.csv`。由於完整原廠 CPU compile script 依個人 Libero 工程設定，本 Repo 不包含可跨所有安裝環境通用的 Mi-V vendor CPU compile flow。

## 常見錯誤

- `vsim-3033`：`miv_rv32_hart` 找不到 → 先在 `presynth` 按依賴順序編譯原廠 CPU RTL 與兩個 package。
- `vlog-13069 unexpected '<'`：`.sv` 第一行可能誤貼 Markdown HTML 標籤；確認是 SystemVerilog 原始碼。
- `vsim-WLF-5000`：波形檔案已被其他 ModelSim Process 使用；若已改用替代 WLF，且無其他錯誤通常不影響功能測試。
- 模擬 `Errors: 0` 代表**編譯成功**，但仍要看到後續 `ALL ... PASSED` 才能確認模擬結果。
