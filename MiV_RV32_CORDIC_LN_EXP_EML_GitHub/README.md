# Mi-V RV32 × 10 通道 Hyperbolic CORDIC：ln、exp、EML 軟硬體整合與效能比較

> **專題階段成果｜ModelSim RTL 驗證完成（2026-12-02）**  
> SoftConsole 2022.2 × ModelSim Microsemi Pro 2022.2 × Libero SoC 2024.09  
> **重要界線：** 已證明 CPU RTL 執行韌體並經 MMIO 控制硬體；尚未完成 FPGA 實機、綜合資源（LUT/FF）及 Fmax 量測。

![ln、exp、EML 系統總週期](assets/charts/cpu_cycles_ln_exp_eml.png)

## 摘要｜三種運算、兩種平行度

本研究在 Mi-V RV32 CPU 的 RTL 模擬環境中，使用 **Hyperbolic CORDIC** 實作自然對數 `ln`、指數 `exp`，再整合兩者形成教授指定的 **Exp-Minus-Log（EML）** 雙輸入運算子：

$$
\operatorname{EML}(x,y)=e^x-\ln(y),\quad y>0.
$$

每種運算均建立「**單通道（或單條 EML lane）依序處理十筆**」和「**十通道平行處理十筆**」兩種架構。SoftConsole 編譯 RISC-V C 韌體、ModelSim 載入 HEX，由**真正的 Mi-V RV32 CPU RTL** 取指令並透過 **Memory-Mapped I/O（MMIO）** 寫入輸入、啟動運算、輪詢 DONE、讀回十筆結果、寫回 RAM 成功旗標，最後由 Testbench 比對結果及記錄時脈週期。

| 函數 | 1CH／1 lane（10 筆） | 10CH／10 lanes（10 筆） | CPU 系統加速比 | 節省週期 |
|:---|---:|---:|---:|---:|
| **ln** | 522 cycles | 352 cycles | **1.483×** | 170 |
| **exp** | 524 cycles | 354 cycles | **1.480×** | 170 |
| **EML** | 558 cycles | 388 cycles | **1.438×** | 170 |

**量測定義：** 從 CPU 第一筆已接受的 IFETCH 到 CPU 寫入 RAM 成功旗標。表中是**處理固定十筆資料的模擬週期數**，不是 Fmax，也不是十筆以外工作負載的保證效能。

![系統加速比](assets/charts/system_speedups.png)

## 一、研究目的與成果範圍

1. 以移位、加減、查表實現雙曲 CORDIC 的 ln（vectoring）與 exp（rotation）。
2. 利用 `EML(x,y)=exp(x)-ln(y)` 重用已驗證的 ln、exp 核心，建立十條平行 EML lane。
3. 建立 MMIO 暫存器介面，驗證合法／非法存取、signed Q12、`START/BUSY/DONE/INVALID`。
4. 讓 Mi-V CPU **執行 SoftConsole 韌體**而不是由 Testbench 代替 CPU 發出所有運算。
5. 在相同 CPU 與韌體條件下，比較真正的一通道依序處理、十通道平行處理的計算效益。

**目前通過：** ln、exp、EML 的 RTL 功能與 CPU 整合測試；**尚未做：** Libero 綜合資源、實機下載、板上量測、正式 AXI/APB 外設整合。

## 二、系統架構

```mermaid
flowchart TD
    A[SoftConsole C 程式] --> B[RISC-V GCC + HEX]
    B --> C[模擬指令 ROM\n0x60000000]
    C --> D[Mi-V RV32 CPU RTL]
    D -->|LSU lw / sw| E[CPU-like MMIO 讀寫介面]
    E -->|10 筆 x，10 筆 y，START| F[10 條 EML lanes]
    F --> G[每條：exp CORDIC + ln CORDIC]
    G --> H[Q12 減法：exp - ln]
    H -->|10 組結果；DONE/INVALID| E
    E -->|MMIO 讀回| D
    D --> I[模擬 RAM：10 筆結果 + C0DE300A]
    I --> J[ModelSim scoreboard + 週期計數]
```

- **EML 10 lane：** 十組 `exp` CORDIC + 十組 `ln` CORDIC（共 20 個函數運算核心），十筆 `(x,y)` 同時處理。
- **EML 1 lane：** 一組 `exp` + 一組 `ln` 同時計算一筆 `(x,y)`；依序處理十筆。它**不是**「只剩一顆同時支援 exp/ln 的共享算術核心」。
- **系統公平比較：** EML 的 1-lane 與 10-lane 使用**相同 EML HEX、十筆輸入、MMIO 位址、同一 Mi-V CPU RTL 模型及相同模擬時脈**，只有硬體通道配置不同。

> **自訂指令 vs. MMIO：** 專題早期曾測試 Mi-V EXU 的自訂 `CORDIC_END` 單步指令。**本 Repo 的完整十通道 ln／exp／EML 整合使用的是 CPU 的一般 load/store 透過 MMIO 控制外設**，請勿稱為「三種函數均由單一自訂 RISC-V 指令直接完成」。

## 三、演算法與數值格式

### ln：Hyperbolic vectoring

\[\ln(a)=2\operatorname{atanh}\left(\frac{a-1}{a+1}\right)\]

### exp：Hyperbolic rotation

\[e^x=\cosh(x)+\sinh(x)\]

### EML：重用兩類運算器與減法

\[\operatorname{EML}(x,y)=\operatorname{exp}(x)-\operatorname{ln}(y)\]

十通道 EML 檔案 [`rtl/eml/cordic_eml_parallel_10ch.sv`](rtl/eml/cordic_eml_parallel_10ch.sv) 同時啟動 exp 與 ln，對每條 lane 做 signed Q12 減法並合併非法輸入旗標。該版本在目前測試中，核心 BUSY-to-DONE 為 **16 cycles**。

- **Q12 固定點：** 儲存整數 `q` 表示實數 `q/4096`；例如 `4096 = 1.0`、`−2839 ≈ −0.6931`。
- **ln 輸入：** 無符號 16-bit Q12，實測範圍 `2048…8192`（0.5…2.0）。
- **exp 輸入：** 有號 16-bit Q12，實測範圍 `−2839…2839`（約 −ln2…ln2）。
- **EML：** `x` 採上述 signed Q12，`y` 採上述 unsigned Q12，結果採 signed 32-bit Q12。
- **雙曲 CORDIC 16 步：** `1, 2, 3, 4, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 13, 14`。shift 4／13 各重複一次。
- **誤差門檻：** ln/exp CPU 測試允許 `±3 Q12 LSB`；EML CPU 測試允許 `±6 Q12 LSB`。這是測試判準，不等於對所有實數輸入的精度保證。

例：`EML(0,2) = exp(0) − ln(2)`。其整數 Q12 參考值為 `4096 − 2839 = 1257`，約表示 `0.306885`。

## 四、MMIO 寄存器配置

所有資料均是**模擬 MMIO 交易模型**，尚未封裝成正式 AXI/APB Slave。

| 位址 | ln / exp | EML |
|---|---|---|
| `0x60010000…0x60010024` | CH0…CH9 單組輸入 | CH0…CH9 的 `x`（signed Q12） |
| `0x60010040…0x60010064` | — | CH0…CH9 的 `y`（unsigned Q12） |
| `0x60010080` | 寫入 `1`，START | 寫入 `1`，START |
| `0x60010084` | STATUS：bit0 DONE；bit1 BUSY | 同左 |
| `0x60010088` | INVALID bit0…9 | 同左 |
| `0x60010100…0x60010124` | 10 組 signed Q12 結果 | 10 組 signed Q12 EML 結果 |
| `0x60001000…0x60001024` | CPU 寫回模擬 RAM | 同左 |
| `0x60001040` | 完成旗標 | 完成旗標 |

成功旗標：`ln = 0xC0DE100A`、`exp = 0xC0DE200A`、`EML = 0xC0DE300A`。每個函數的 CPU 模擬使用**各自的外設實例與韌體**，不是宣稱三個裝置同時重疊在相同 MMIO 位址上運作。

## 五、ModelSim 功能驗證

| 測試 | 覆蓋內容 | Transcript 結果 |
|---|---|---|
| ln / exp 單獨 RTL、MMIO | 10CH、DONE、非法輸入及資料比對 | PASS |
| EML 10-lane RTL | 3 批 × 10 個通道位置，含非法輸入；16 clocks/批 | PASS |
| EML 10-lane MMIO | START、狀態、結果、位址、signed 延伸、非法輸入 | PASS |
| EML 1-lane 串行 MMIO | 相同三批測試資料，逐筆處理 | PASS |
| CPU + 10-lane EML | 真正 CPU IFETCH、20 筆輸入、1 次 START、10 結果、成功旗標 | PASS |
| CPU + 1-lane EML | 相同 CPU 韌體／MMIO，十筆依序完成 | PASS |

**10-lane EML RTL**

![EML RTL PASS](assets/screenshots/eml_rtl_10ch_pass.png)

**10-lane EML MMIO**

![EML MMIO PASS](assets/screenshots/eml_mmio_10ch_pass.png)

**真正 Mi-V CPU + 10-lane EML** — `CPU LSU WRITE 60001040 <- c0de300a`，十個 EML_Q12 輸出逐項 PASS：

![EML CPU 10-lane PASS](assets/screenshots/eml_cpu_10ch_pass_cycles.png)

**真正 Mi-V CPU + 1-lane EML** — 十個 EML_Q12 輸出逐項 PASS：

![EML CPU 1-lane PASS](assets/screenshots/eml_cpu_1ch_pass_cycles.png)

其餘原始截圖（ln、exp 和 MMIO）位於 [`assets/screenshots/`](assets/screenshots/)；實測數據原表位於 [`results/`](results/)。

## 六、效能結果與計算

### CPU 完整系統（主要結論）

| 函數 | 1 lane／serial | 10 lanes／parallel | 加速比 `serial/parallel` | 週期降低比例 |
|---|---:|---:|---:|---:|
| ln | 522 | 352 | **1.483×** | **32.57%** |
| exp | 524 | 354 | **1.480×** | **32.44%** |
| **EML** | **558** | **388** | **1.438×** | **30.47%** |

\[S_{\mathrm{EML}}=\frac{558}{388}\approx1.438\times\]

若 10 ns 是模擬時脈週期，EML `558 cycles = 5.58 μs`、`388 cycles = 3.88 μs`，節省 `170 cycles = 1.70 μs`；**不能將此當成實機 Fmax 或實板耗時**。

### 系統階段詳表（ModelSim Transcript）

| CPU 階段 / cycles | ln 1CH | ln 10CH | exp 1CH | exp 10CH | EML 1 lane | EML 10 lanes |
|---|---:|---:|---:|---:|---:|---:|
| `CPU_TOTAL_CYCLES` | 522 | 352 | 524 | 354 | **558** | **388** |
| `CPU_MMIO_TO_RAM_CYCLES` | 484 | 314 | 486 | 316 | 524 | 354 |
| `START_TO_CORE_DONE` | 192 | 18 | 192 | 18 | 192 | 18 |
| `CORE_BUSY_TO_DONE` | 190 | 16 | 190 | 16 | 190 | 16 |
| `CORE_DONE_TO_RAM_MARKER` | 254 | 258 | 254 | 258 | 262 | 266 |

### 純核心獨立測試（**只針對 ln/exp**）

| 函數 | 1CH 處理 10 筆 | 10CH 處理 10 筆 | 核心加速比 |
|---|---:|---:|---:|
| ln | 169 cycles | 16 cycles | **10.563×** |
| exp | 169 cycles | 16 cycles | **10.563×** |

**EML 未另外執行與此完全相同條件的獨立核心 benchmark。** 可以引用 EML CPU 系統模擬裡 `CORE_BUSY_TO_DONE` 的 190 vs 16 cycles，但不得把該欄等同前面 ln/exp 的 169 vs 16「純核心獨立測試」。

**重要發現：** 核心平行化明顯減少運算時間，但 CPU 仍需設定資料（EML 是 20 個輸入）、輪詢完成、讀回十筆結果、在軟體比對，故 CPU 端到端的加速比僅約 1.44～1.48 倍。**這不是 EML 精度較差，而是量測範圍不同、CPU 固定成本占比高**。

## 七、專案檔案架構

```text
MiV_RV32_CORDIC_LN_EXP_EML_GitHub/
├── README.md                  # GitHub 首頁／成果
├── NOTICE.md                  # 授權、證據及限制
├── rtl/
│   ├── ln/                   # 10CH ln 核心、MMIO
│   ├── exp/                  # 10CH exp 核心、MMIO
│   ├── eml/                  # 10-lane EML、MMIO
│   ├── single_serial/        # ln/exp 1CH 排程與 MMIO
│   └── eml_serial/           # 1-lane EML、MMIO
├── sim/
│   ├── core/                 # ln/exp 核心與效能測試
│   ├── mmio/                 # ln/exp MMIO 測試
│   ├── cpu/                  # ln/exp CPU 測試
│   ├── perf_cpu/             # ln/exp CPU 效能對照
│   ├── eml/                  # EML 10/1-lane RTL、MMIO 測試
│   └── eml_cpu/              # EML CPU 10/1-lane 測試
├── firmware/                 # ln/exp/EML Intel HEX + EML C 參考檔
├── scripts/                  # ModelSim .do 指令
├── assets/screenshots/       # 真實 ModelSim PASS 證據
├── assets/charts/            # 實測數據圖
├── results/                  # CSV 原始結果
└── docs/
    ├── 教授報告講稿_約8分鐘.md
    ├── 教授可能問的問題.md
    ├── 重要程式碼導覽.md
    ├── ModelSim重現操作.md
    └── GitHub上傳教學.md
```

## 八、如何重現？

詳見 [`docs/ModelSim重現操作.md`](docs/ModelSim重現操作.md)；其中提供 EML 10/1-lane RTL、MMIO 和 CPU 的具體 `vlog / vsim / run` 順序及 `.do` 腳本。

CPU 模擬依賴你本機原本已成功編譯進 `presynth` 的 **Microchip Mi-V RV32 CPU 與套件**；本專案沒有重新散布 Microchip 原廠 CPU IP。放入一個全新空白 ModelSim 專案時，必須先設定原廠模組與相依 library，不能只靠本 ZIP 就在任何機器直接啟動完整 CPU。

## 九、已知限制與下一步研究

- 已完成的是**RTL 功能模擬及 CPU 執行週期統計**；尚無 FPGA 板上結果、綜合後 LUT/FF、功耗和 Fmax。
- 驗證範圍是此版 Q12 輸入域與固定測試案例，還不是覆蓋所有浮點數、range reduction／overflow、廣泛誤差分布。
- 目前 CPU-like MMIO adapter **不是正式 APB/AXI peripheral**；若要實機部署，還需 SmartDesign 匯流排整合及完整時序驗證。
- EML 的十通道版使用 20 個函數核心，與單條 EML lane 只有 2 個核心，**平行化會增加硬體成本**；尚未量化資源占用。
- 提供的 C 檔為**依當時測試流程整理的參考範例**；與成功 HEX 的 byte-for-byte 重現需要原始 SoftConsole 工程／linker 設定。
- 舊階段的自訂指令驗證與目前 MMIO-based ln/exp/EML 功能須分開敘述。

## 十、可直接使用的報告資料

- [教授報告講稿（約 8 分鐘）](docs/教授報告講稿_約8分鐘.md)
- [教授可能問的問題](docs/教授可能問的問題.md)
- [重要程式碼導覽與解說](docs/重要程式碼導覽.md)
- [ModelSim 重現步驟](docs/ModelSim重現操作.md)
- [GitHub 上傳操作](docs/GitHub上傳教學.md)
- [統一效能 CSV](results/performance_all.csv) / [CPU 階段 CSV](results/system_stages_all.csv)

**授權與資料處理：** 見 [`NOTICE.md`](NOTICE.md)，公開前請確認團隊授權及是否包含不應公開的個人／學校工程資料。
