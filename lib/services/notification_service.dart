import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/database_helper.dart';
import '../models/reminder_settings.dart';
import '../models/schedule_model.dart';

/// 本地智慧提醒推播服務（每日記帳防遺忘、上班前提醒、發薪日提醒）
class NotificationService {
  static final NotificationService instance = NotificationService._();
  NotificationService._();

  static const int _expenseReminderId = 1001;
  static const int _shiftReminderBaseId = 2000;
  static const int _paydayReminderId = 3001;
  static const int _testNotificationId = 9999;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isMobileSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// 初始化時區與通知引擎
  Future<void> init() async {
    if (_initialized || !_isMobileSupported) return;

    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      debugPrint('載入本地時區失敗，改用 Asia/Taipei：$e');
      tz.setLocalLocation(tz.getLocation('Asia/Taipei'));
    }

    const androidSettings = AndroidInitializationSettings('@mipmap/launcher_icon');
    const darwinSettings = DarwinInitializationSettings();
    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    await _plugin.initialize(settings: initSettings);
    _initialized = true;
  }

  /// 向系統請求通知權限 (Android 13+ / iOS)
  Future<bool> requestPermissions() async {
    if (!_isMobileSupported) return false;
    await init();

    if (defaultTargetPlatform == TargetPlatform.android) {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? false;
    }

    final iosImpl = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    final granted = await iosImpl?.requestPermissions(
      alert: true,
      badge: true,
      sound: true,
    );
    return granted ?? false;
  }

  NotificationDetails _buildDetails({
    required String channelId,
    required String channelName,
    required String channelDescription,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: '@mipmap/launcher_icon',
      ),
      iOS: const DarwinNotificationDetails(),
    );
  }

  /// 立即發送一則測試通知，確認手機權限與響鈴正常
  Future<void> showTestNotification() async {
    if (!_isMobileSupported) return;
    await init();
    await requestPermissions();

    await _plugin.show(
      id: _testNotificationId,
      title: '🌾 牛馬日誌提醒測試成功！',
      body: '每天晚上與班表時間到了，總管都會準時叫你喔 💪',
      notificationDetails: _buildDetails(
        channelId: 'shiftox_test',
        channelName: '測試通知',
        channelDescription: '用於測試牛馬日誌本地通知權限',
      ),
    );
  }

  /// 依據最新設定與班表／記帳資料，重新排程所有提醒
  Future<void> syncReminders({List<ScheduleModel>? allSchedules}) async {
    if (!_isMobileSupported) return;
    await init();

    final settings = await ReminderSettings.load();
    final schedules = allSchedules ?? await DatabaseHelper.instance.getAllSchedules();

    await _plugin.cancelAll();

    if (settings.dailyExpenseEnabled) {
      await _scheduleDailyExpenseReminder(settings, schedules);
    }
    if (settings.shiftReminderEnabled) {
      await _scheduleUpcomingShiftReminders(settings, schedules);
    }
    if (settings.paydayReminderEnabled) {
      await _schedulePaydayReminder(settings);
    }
  }

  Future<void> _scheduleDailyExpenseReminder(
    ReminderSettings settings,
    List<ScheduleModel> schedules,
  ) async {
    final now = tz.TZDateTime.now(tz.local);
    final todayStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    // 若今天已經記過任何一筆支出，就從明天同一時間再開始提醒，不打擾！
    final todayRecord = schedules.where((s) => s.date == todayStr).firstOrNull;
    final hasLoggedTodayExpense = todayRecord != null &&
        (todayRecord.expenseAmount > 0 || todayRecord.getExpenseList().isNotEmpty);

    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      settings.expenseHour,
      settings.expenseMinute,
    );

    if (scheduled.isBefore(now) || hasLoggedTodayExpense) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      id: _expenseReminderId,
      title: '💸 今天還沒記帳喔！',
      body: '花 5 秒鐘打開牛馬日誌（或直接語音跟總管說），維持今日伙食安全額度精準！',
      scheduledDate: scheduled,
      notificationDetails: _buildDetails(
        channelId: 'shiftox_daily_expense',
        channelName: '每日記帳防遺忘提醒',
        channelDescription: '每天定時提醒記錄今日消費支出',
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> _scheduleUpcomingShiftReminders(
    ReminderSettings settings,
    List<ScheduleModel> schedules,
  ) async {
    final now = tz.TZDateTime.now(tz.local);
    final cutoff = now.add(const Duration(days: 14));
    int count = 0;

    for (final s in schedules) {
      final parts = s.date.split('-');
      if (parts.length != 3) continue;
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final day = int.tryParse(parts[2]);
      if (year == null || month == null || day == null) continue;

      for (final shift in s.getShiftsList()) {
        if (count >= 25) return; // 限制排程數量避免超過系統鬧鐘配額
        final startTime = shift['start_time']?.toString() ?? '';
        final timeParts = startTime.split(':');
        if (timeParts.length != 2) continue;
        final hour = int.tryParse(timeParts[0]);
        final minute = int.tryParse(timeParts[1]);
        if (hour == null || minute == null) continue;

        final shiftStart = tz.TZDateTime(tz.local, year, month, day, hour, minute);
        final triggerTime =
            shiftStart.subtract(Duration(minutes: settings.shiftMinutesBefore));

        if (triggerTime.isAfter(now) && triggerTime.isBefore(cutoff)) {
          final position = shift['position']?.toString() ?? '打工班';
          await _plugin.zonedSchedule(
            id: _shiftReminderBaseId + count,
            title: '⏰ 上班提醒：$position ($startTime)',
            body: '再 ${settings.shiftMinutesBefore} 分鐘就要上工囉，記得提早出發別遲到！',
            scheduledDate: triggerTime,
            notificationDetails: _buildDetails(
              channelId: 'shiftox_shift_alarm',
              channelName: '排班上班前提醒',
              channelDescription: '依據班表時間提前提醒準備上班',
            ),
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          count++;
        }
      }
    }
  }

  Future<void> _schedulePaydayReminder(ReminderSettings settings) async {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      settings.paydayDay.clamp(1, 28),
      10,
      0,
    );
    if (scheduled.isBefore(now)) {
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      final nextYear = now.month == 12 ? now.year + 1 : now.year;
      scheduled = tz.TZDateTime(
        tz.local,
        nextYear,
        nextMonth,
        settings.paydayDay.clamp(1, 28),
        10,
        0,
      );
    }

    await _plugin.zonedSchedule(
      id: _paydayReminderId,
      title: '💰 今天是發薪日！',
      body: '快點開牛馬日誌「理財戰情室」，按領取上個月薪水補充現有現金水位！',
      scheduledDate: scheduled,
      notificationDetails: _buildDetails(
        channelId: 'shiftox_payday',
        channelName: '發薪日領薪提醒',
        channelDescription: '每月發薪日提醒結算領取薪資',
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
    );
  }
}
