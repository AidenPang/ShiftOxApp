import 'package:shared_preferences/shared_preferences.dart';

/// 本地智慧提醒設定模型
class ReminderSettings {
  final bool dailyExpenseEnabled;
  final int expenseHour;
  final int expenseMinute;

  final bool shiftReminderEnabled;
  final int shiftMinutesBefore;

  final bool paydayReminderEnabled;
  final int paydayDay;

  const ReminderSettings({
    this.dailyExpenseEnabled = true,
    this.expenseHour = 21,
    this.expenseMinute = 30,
    this.shiftReminderEnabled = true,
    this.shiftMinutesBefore = 60,
    this.paydayReminderEnabled = false,
    this.paydayDay = 5,
  });

  ReminderSettings copyWith({
    bool? dailyExpenseEnabled,
    int? expenseHour,
    int? expenseMinute,
    bool? shiftReminderEnabled,
    int? shiftMinutesBefore,
    bool? paydayReminderEnabled,
    int? paydayDay,
  }) {
    return ReminderSettings(
      dailyExpenseEnabled: dailyExpenseEnabled ?? this.dailyExpenseEnabled,
      expenseHour: expenseHour ?? this.expenseHour,
      expenseMinute: expenseMinute ?? this.expenseMinute,
      shiftReminderEnabled: shiftReminderEnabled ?? this.shiftReminderEnabled,
      shiftMinutesBefore: shiftMinutesBefore ?? this.shiftMinutesBefore,
      paydayReminderEnabled: paydayReminderEnabled ?? this.paydayReminderEnabled,
      paydayDay: paydayDay ?? this.paydayDay,
    );
  }

  static Future<ReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReminderSettings(
      dailyExpenseEnabled: prefs.getBool('rem_expense_enabled') ?? true,
      expenseHour: prefs.getInt('rem_expense_hour') ?? 21,
      expenseMinute: prefs.getInt('rem_expense_minute') ?? 30,
      shiftReminderEnabled: prefs.getBool('rem_shift_enabled') ?? true,
      shiftMinutesBefore: prefs.getInt('rem_shift_mins_before') ?? 60,
      paydayReminderEnabled: prefs.getBool('rem_payday_enabled') ?? false,
      paydayDay: prefs.getInt('rem_payday_day') ?? 5,
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('rem_expense_enabled', dailyExpenseEnabled);
    await prefs.setInt('rem_expense_hour', expenseHour);
    await prefs.setInt('rem_expense_minute', expenseMinute);
    await prefs.setBool('rem_shift_enabled', shiftReminderEnabled);
    await prefs.setInt('rem_shift_mins_before', shiftMinutesBefore);
    await prefs.setBool('rem_payday_enabled', paydayReminderEnabled);
    await prefs.setInt('rem_payday_day', paydayDay);
  }
}
