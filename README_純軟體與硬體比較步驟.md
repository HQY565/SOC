# Mi-V RV32：純軟體 CORDIC 基準（第一階段）

## 研究目的
在 **同一顆 Mi-V RV32 CPU** 上比較固定十筆 Q12 EML 計算：
- A：純軟體（CPU 執行 CORDIC 的 16 次 exp + 16 次 ln 迭代），不使用 `0x60010000` MMIO CORDIC 外設。
- B：CPU + 單條 EML lane 的 MMIO 硬體，先前 RTL 模擬 `CPU_TOTAL_CYCLES = 558`。
- C：CPU + 十條 EML lane 的 MMIO 硬體，先前 RTL 模擬 `CPU_TOTAL_CYCLES = 388`。

目前**只有 A 的演算法原始碼及主機端數值測試完成**，尚未在 Mi-V RV32 執行，也尚未取得 A 的 CPU 週期數。B/C 仍然是你先前的 ModelSim RTL 模擬結果，不是 FPGA 實機結果。

## 檔案
- `cordic_sw.h`：Q12 API／結果及 INVALID 定義
- `cordic_sw.c`：真正純 C 16 輪 Hyperbolic CORDIC，與先前 exp/ln RTL 相同的位移表、角度表、增益補償和 Q12 轉換
- `mivuse_eml_pure_sw.c`：Mi-V 裸機韌體，呼叫純軟體 CORDIC，將十筆結果寫到 RAM `0x60001000...0x60001024`，完成旗標 `0xC0DE500A` 寫到 `0x60001040`
- `host_test.c`：在電腦上測試相同十組數值，不會產生 CPU 效能數據

## 電腦先測試正確性（需要 gcc）
```bash
gcc -std=c11 -O2 -Wall -Wextra cordic_sw.c host_test.c -lm -o host_test
./host_test
```
正常最後應顯示 `PASS: host pure-C CORDIC smoke test (not CPU benchmark)`。

## 在 SoftConsole 編譯、由 Mi-V 模擬執行
1. 複製先前已經能成功輸出 Mi-V CPU HEX 的 SoftConsole 專案，**保留原本的 startup、linker script、CPU 指令集選項與記憶體位址配置**。
2. 在複製專案中，將原本 EML MMIO `mivuse.c` 的內容更換為 `mivuse_eml_pure_sw.c`；新增 `cordic_sw.c` 與 `cordic_sw.h`。
3. 保持 CPU 為原先的 RV32I 配置（如既有工程使用 `-march=rv32i -mabi=ilp32`），勿在未確認硬體有 F/M 擴充前啟用這些指令。可使用原先相同的最佳化設定（例如 `-O2`），並記下完整 GCC 編譯參數。
4. 編譯成功後，確認產生的可執行檔沒有呼叫任何 `exp()`／`log()` 浮點函式，也沒有 CPU MMIO `0x60010000` 的讀寫。
5. 將新韌體轉成與原先 ModelSim CPU Testbench ROM 相同的 HEX/32-bit word 格式，載入至 `0x60000000` 起始位置；若韌體容量超過原 Testbench 的 8 KiB RAM 模型，先擴充模擬記憶體並確認 linker 區段佈局。
6. 建立純軟體 CPU Testbench：保留原本相同的 `miv_rv32_hart`、時脈、IFETCH/LSU RAM 延遲；取消硬體 MMIO 存取次數的檢查，改檢查十筆 RAM 結果在 ±6 Q12 LSB 內、最後的 `0xC0DE500A` 旗標，以及**有沒有意外使用 CORDIC MMIO**。
7. 量測從**CPU 第一條 IFETCH** 到**CPU 寫入 RAM 完成旗標**的總時脈週期，作為 `SW_CPU_TOTAL_CYCLES`。使用與 B/C 相同的起訖事件，才可比較。

### 最後要填入的數據
| 組別 | 10 筆 EML CPU 總週期 | 備註 |
| --- | ---: | --- |
| A：純軟體 | 待 Mi-V CPU 模擬 | 16×2 迭代／每筆，由 CPU 指令執行 |
| B：CPU+1 EML lane | 558 | 先前 ModelSim RTL/MMIO 實測 |
| C：CPU+10 EML lanes | 388 | 先前 ModelSim RTL/MMIO 實測 |

`HW10_SPEEDUP_OVER_SW = SW_CPU_TOTAL_CYCLES / 388`，尚不能代入未知值。

### 公平比較注意事項
- 三組固定十筆相同的 X/Y Q12 輸入、預期值與 ±6 LSB 門檻。
- CPU、時脈、IFETCH/LSU RAM 模型與編譯最佳化參數盡量相同；一樣包含完整程式前處理、結果核對及 RAM 完成旗標。
- **數值接近不等於運算指令數相同**。純 C 的位移、加減、查表、迴圈需要多條 CPU 指令；RTL 核心同時在硬體進行。
- 軟體版的輸入來自編譯後程式的 `volatile` 常數陣列，不是 CPU 寫入 MMIO。若要做更嚴謹的公平比較，可進一步定義獨立的純計算區間與系統端到端區間，並考慮不同的輸入載入成本。
- 要確認 Software-only 真正執行 CORDIC，不只是編譯器將常數結果預先算好。來源程式使用 `const volatile` 輸入陣列以避免常數折疊；可用反組譯和 CPU 指令執行 Trace 再檢查。

## 與硬體 RTL 的暫存器安排
並非 16 級 Pipeline，也沒有新增 16 組不同 stage 的寄存器：
- MMIO 的 `x_q12[k]`/`y_q12[k]` 寄存器：每一筆 bus WRITE 被接收的上升緣存入。
- exp、ln 各自的 `x[k]`,`y[k]`,`z[k]` 寄存器：START 上升緣存入初值，以後 **每一個運算時脈** 存入一輪 `xn`,`yn`,`zn` 結果。
- 共用 `stage` 控制 0..15：每個運算上升緣前進一階段。
- exp/ln 的 32-bit 結果寄存器：最後一輪 `stage == 15` 的上升緣寫入，同時 `done` 變成 1。
- **平行 EML 的 exp - ln 是組合減法 `assign`，EML 模組內沒有額外一級結果寄存器；MMIO READ 才把當前結果鎖入 `bus_rdata` 寄存器**。
- 單 lane 順序版本不一樣：外部 FSM 在 `S_WAIT` 發現兩個核心都 DONE 後，把該筆 `exp-ln` 存入 `eml_q12_flat` 的結果寄存器。

## 模擬環境與限制
Host numeric smoke test passed using GCC (10 valid EML cases exactly equal to earlier expected Q12 values, two invalid tests flagged). 本套件沒有宣稱已取得 Mi-V CPU 純軟體效能數字、完成 FPGA 綜合或 Place & Route 時序驗證。
