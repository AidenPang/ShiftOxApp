### 🌾 ShiftOx 牛馬日誌 v1.5.2 更新日誌

#### 🐛 緊急修復：解決 Gemini 新版模型 `Role 'function' is not supported` 報錯
* **🔧 修正 Function Calling 回傳格式**：舊版 `google_generative_ai` SDK 預設使用 `role: 'function'` 回傳工具結果，會被 Gemini 4 / 3.x 新版 API 拒絕。已修正為符合最新 API 規範的 `role: 'user'` 格式，現在「牛馬總管」可以完整執行改班表、記帳與查詢並正常回覆！

#### 🛡️ 延續 v1.5.1 優化
* **🚀 Gemini 4 多層 503/429 自動切換備援**（`gemini-4-hydrogen` → `3.8` → `3.6` → `3.5-flash-lite`）。
* **💬 關閉對話框不中斷、對話紀錄永久保留**。
