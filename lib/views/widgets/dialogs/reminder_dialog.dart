import 'package:flutter/material.dart';
import '../../../models/reminder_settings.dart';
import '../../../services/notification_service.dart';

/// 彈窗：智慧定時提醒設定（每日防遺忘記帳、上班前提醒、發薪日提醒）
class ReminderDialog extends StatefulWidget {
  const ReminderDialog({super.key});

  @override
  State<ReminderDialog> createState() => _ReminderDialogState();
}

class _ReminderDialogState extends State<ReminderDialog> {
  ReminderSettings _settings = const ReminderSettings();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final loaded = await ReminderSettings.load();
    if (mounted) {
      setState(() {
        _settings = loaded;
        _loading = false;
      });
    }
  }

  Future<void> _pickExpenseTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: _settings.expenseHour,
        minute: _settings.expenseMinute,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _settings = _settings.copyWith(
          expenseHour: picked.hour,
          expenseMinute: picked.minute,
        );
      });
    }
  }

  Future<void> _saveAndSchedule() async {
    setState(() => _saving = true);
    try {
      await NotificationService.instance.requestPermissions();
      await _settings.save();
      await NotificationService.instance.syncReminders();
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('🔔 提醒排程已更新並套用！')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('設定提醒失敗：$e'), backgroundColor: Colors.redAccent),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _formatTime(int hour, int minute) =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      backgroundColor: const Color(0xFF222222),
      title: const Row(
        children: [
          Icon(Icons.notifications_active, color: Colors.orangeAccent),
          SizedBox(width: 8),
          Text('智慧提醒設定', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        ],
      ),
      content: _loading
          ? const SizedBox(
              height: 100,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildExpenseReminderTile(),
                const Divider(color: Colors.white12, height: 20),
                _buildShiftReminderTile(),
                const Divider(color: Colors.white12, height: 20),
                _buildPaydayReminderTile(),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.lightBlueAccent,
                      side: const BorderSide(color: Colors.lightBlueAccent),
                    ),
                    onPressed: _saving ? null : NotificationService.instance.showTestNotification,
                    icon: const Icon(Icons.notifications_none, size: 18),
                    label: const Text('立即發送測試通知'),
                  ),
                ),
              ],
            ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('取消', style: TextStyle(color: Colors.grey)),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.orangeAccent,
            foregroundColor: Colors.black,
          ),
          onPressed: _saving ? null : _saveAndSchedule,
          child: const Text('儲存排程', style: TextStyle(fontWeight: FontWeight.bold)),
        ),
      ],
    );
  }

  Widget _buildExpenseReminderTile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: Colors.orangeAccent,
          title: const Text('💸 每日記帳防遺忘提醒', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          subtitle: const Text('若當天已記過帳會自動略過，不打擾你', style: TextStyle(color: Colors.grey, fontSize: 11)),
          value: _settings.dailyExpenseEnabled,
          onChanged: (v) => setState(() => _settings = _settings.copyWith(dailyExpenseEnabled: v)),
        ),
        if (_settings.dailyExpenseEnabled)
          InkWell(
            onTap: _pickExpenseTime,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF2C2C2C),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('每日提醒時間', style: TextStyle(color: Colors.white70, fontSize: 13)),
                  Text(
                    _formatTime(_settings.expenseHour, _settings.expenseMinute),
                    style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildShiftReminderTile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: Colors.orangeAccent,
          title: const Text('⏰ 上班前自動提醒', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          subtitle: const Text('依據未來 14 天班表自動安排鬧鐘通知', style: TextStyle(color: Colors.grey, fontSize: 11)),
          value: _settings.shiftReminderEnabled,
          onChanged: (v) => setState(() => _settings = _settings.copyWith(shiftReminderEnabled: v)),
        ),
        if (_settings.shiftReminderEnabled)
          DropdownButtonFormField<int>(
            initialValue: _settings.shiftMinutesBefore,
            dropdownColor: const Color(0xFF2C2C2C),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF2C2C2C),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            items: const [
              DropdownMenuItem(value: 30, child: Text('上班前 30 分鐘提醒')),
              DropdownMenuItem(value: 60, child: Text('上班前 1 小時提醒')),
              DropdownMenuItem(value: 120, child: Text('上班前 2 小時提醒')),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() => _settings = _settings.copyWith(shiftMinutesBefore: val));
              }
            },
          ),
      ],
    );
  }

  Widget _buildPaydayReminderTile() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeThumbColor: Colors.orangeAccent,
          title: const Text('💰 每月發薪日提醒', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
          subtitle: const Text('提醒領取上月薪水，刷新今日伙食安全額度', style: TextStyle(color: Colors.grey, fontSize: 11)),
          value: _settings.paydayReminderEnabled,
          onChanged: (v) => setState(() => _settings = _settings.copyWith(paydayReminderEnabled: v)),
        ),
        if (_settings.paydayReminderEnabled)
          DropdownButtonFormField<int>(
            initialValue: _settings.paydayDay.clamp(1, 28),
            dropdownColor: const Color(0xFF2C2C2C),
            style: const TextStyle(color: Colors.white, fontSize: 13),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF2C2C2C),
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide.none,
              ),
            ),
            items: List.generate(
              28,
              (i) => DropdownMenuItem(value: i + 1, child: Text('每月 ${i + 1} 號 10:00 提醒')),
            ),
            onChanged: (val) {
              if (val != null) {
                setState(() => _settings = _settings.copyWith(paydayDay: val));
              }
            },
          ),
      ],
    );
  }
}
