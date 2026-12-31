# Libero 實作數據摘錄

以下是依專案畫面及文字報告轉錄的摘要。完整 Libero 工程與原始時序資料庫由本機專案保存。

| 版本／資料來源 | 可核對的內容 | 使用限制 |
| --- | --- | --- |
| 早期 [STOP_AT B](libero-stop-b.txt) | 四埠工程調整時曾發生 configure_core 錯誤 | 歷史紀錄，已由後續接線結果取代 |
| EML10_DEMO_V2，02F 執行結果 | S4 位址 0x60010000～0x60010FFF，M1 可讀寫，17 條 AXI 訊號，EML_LED 至 LED3 | 生成 HDL 層級 |
| V2 Synplify 主報告摘錄 | EXP 第 22533 行 6,175 LUT、1,305 FF，LN 第 21028 行 6,621 LUT、1,781 FF | 兩個模組的映射摘要，不能代替 V3 全晶片資源統計 |
| EML10_CLK_V3，[03D 紀錄](v3-hdl.txt) | 參考時脈經 CLKINT，倍除比 7/5，S4、重設與 LED 追蹤 | 這份文字紀錄只到合成開始。合成完成及 Place and Route 狀態取自後續 V3 截圖 |
| V3 Timing Report Explorer，Max Analysis，第 1 筆 | slow_lv_ht，EXP 路徑，14.494 ns − 14.332 ns = +0.162 ns | 擷取畫面顯示值 |
| V3 Timing Report Explorer，Min Analysis，第 1 筆 | slow_lv_ht，Gray 計數器路徑，6.408 ns − 6.385 ns = +0.023 ns | 擷取畫面顯示值 |

## V3 Coverage Summary

SmartTime 2022.3.0.8，2026-12-28 13:13:32，目標 MPFS250T_ES / FCVG484，STD，0～100 °C，1.0185～1.0815 V。表內單位均為檢查項數。

| 類型 | 已約束 | 未約束 | 總數 |
| --- | ---: | ---: | ---: |
| Setup | 58,437 | 3 | 58,440 |
| Recovery | 20,029 | 50 | 20,079 |
| Output Setup | 0 | 24 | 24 |
| Total Setup | 78,466 | 77 | 78,543 |
| Hold | 58,437 | 3 | 58,440 |
| Removal | 20,029 | 50 | 20,079 |
| Output Hold | 0 | 24 | 24 |
| Total Hold | 78,466 | 77 | 78,543 |

每方向的 3 項含 UART 接收 1 項、NGMUX 選擇端在兩個時脈域各 1 項。50 項位於 CoreReset。24 項輸出含 LED3 的 1 項、FIC3 的 11 項及兩組各 6 項 QSPI 檢查。QSPI 列表有重複的端口，並有缺少時脈約束提示。另需依實際使用方式檢查外部輸入延遲建議。
