# SoftConsole 韌體內容說明

| 檔案 | 內容 |
|---|---|
| `mi-vuse_ln10.hex` | 10CH ln 實際 ModelSim CPU 成功使用的 Intel HEX |
| `mi-vuse_exp10.hex` | 10CH exp 實際 ModelSim CPU 成功使用的 Intel HEX |
| `mi-vuse_eml10.hex` | 10CH EML 實際 ModelSim CPU 成功使用的 Intel HEX：460 bytes、115 words，位址 0x60000000 |
| `*_words.mem` | 依 Intel HEX 解析的 little-endian 32-bit 指令字視圖；不表示已在硬體 FPGA 中燒錄 |
| `*_reference.c` | 供閱讀 MMIO 流程的參考 C，**不保證與 HEX byte-for-byte 一致** |

本套件沒有 SoftConsole 原始完整 `.cproject/.project`、Makefile、linker 配置或 CPU 原廠 startup。請保留原本的 `mi-vuse` 專案才能精確重建已成功的 HEX。

EML C 程式寫入 X（十筆 signed Q12）和 Y（十筆 unsigned Q12），執行一次 START，輪詢 `STATUS` 的 DONE，再檢查 INVALID，讀回十筆 signed Q12，依 ±6 誤差檢查後將結果寫 RAM，最後寫入 `C0DE300A`。1 lane 與 10 lanes 使用相同的 EML HEX。

註：`mivuse_eml_reference.c` 僅有 `main`，沒有定義 `_start`，目的是避免在一般 SoftConsole BSP 專案與現有 startup 定義衝突；不同專案中仍可能需要原本自訂的 `_start`。
