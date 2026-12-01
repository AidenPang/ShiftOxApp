### 🌾 ShiftOx 牛馬日誌 v1.5.4 更新日誌

#### ⚡ 極速體驗與防呆全面升級
* **🚀 全面極速 AI 引擎 (`gemini-3.5-flash-lite` 優先)**：預設採用高配額（15 RPM / 每日 500 次）且反應秒回的極速模型，並搭配 `3.1-flash-lite` → `3.8-flash` → `4-hydrogen` → `3.6-flash` → `2.5-flash` 多層 503/429 備援。
* **✅ AI 操作「確認卡片」防呆機制**：排班、記帳、修改或刪除前先顯示預覽卡片（含「取消」與「確認寫入」按鈕），確認後才寫入日誌；且寫入操作單趟即完成，速度再快一倍！
* **✏️ 支援直接修正與刪除既有紀錄**：新增 `edit_transaction`、`delete_transaction` 與 `delete_work_shift` 工具。
* **🧠 完整保留 `thoughtSignature` & 斷線重試**：改用原生 Gemini REST API（Keep-Alive 複用連線），徹底消除 `missing a thought_signature` 報錯，並針對 `SocketException (errno = 103)` 自動重試與回滾歷史。

#### 🎤 延續 v1.5.3 核心能力
* **「牛馬總管」繁中語音輸入操控**、**關閉視窗不中斷** 與 **Google Drive 雲端備份**。
