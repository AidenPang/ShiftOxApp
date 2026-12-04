import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/database_helper.dart';
import '../models/schedule_model.dart';
import '../services/ai_service.dart';
import '../services/notification_service.dart';
import 'finance_budget_manager.dart';
import 'shift_schedule_service.dart';
import 'transaction_service.dart';

/// 日曆圓點標記類型
enum CalendarMarkerType { shift, expense, income }

/// 主狀態協調器：整合排班工時、每日收支、AI 圖片匯入與理財生存預算
class ScheduleController extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;
  final ImagePicker _picker = ImagePicker();
  final AIService _aiService = AIService();

  late final ShiftScheduleService _shiftService = ShiftScheduleService(_dbHelper);
  late final TransactionService _txService = TransactionService(_dbHelper);
  final FinanceBudgetManager _budgetManager = FinanceBudgetManager();

  ScheduleModel? currentSchedule;
  bool isLoading = false;

  /// 日曆全月份事件快取（鍵為 YYYY-MM-DD，用於渲染跨月週視圖與月視圖圓點）
  final Map<String, ScheduleModel> _calendarCache = {};

  int hourlyWage = 196;
  int monthlyTotalSalary = 0;
  int monthlyTotalExpense = 0;

  // ── 初始化與資料載入 ──

  /// 查詢指定日期的日曆圓點標記
  List<CalendarMarkerType> getMarkersForDate(String date) {
    final model = _calendarCache[date];
    if (model == null) return const [];
    final markers = <CalendarMarkerType>[];
    if (model.getShiftsList().isNotEmpty) markers.add(CalendarMarkerType.shift);
    if (model.expenseAmount > 0 || model.getExpenseList().isNotEmpty) {
      markers.add(CalendarMarkerType.expense);
    }
    if (model.incomeAmount > 0 || model.getIncomeList().isNotEmpty) {
      markers.add(CalendarMarkerType.income);
    }
    return markers;
  }

  Future<void> _refreshCalendarCache() async {
    final all = await _dbHelper.getAllSchedules();
    _calendarCache
      ..clear()
      ..addEntries(all.map((s) => MapEntry(s.date, s)));
  }

  Future<void> _syncRemindersSafely() async {
    try {
      await NotificationService.instance.syncReminders(
        allSchedules: _calendarCache.values.toList(),
      );
    } catch (e) {
      debugPrint('提醒排程同步略過：$e');
    }
  }

  Future<void> initSettingsAndStats(String yearMonth) async {
    hourlyWage = await _dbHelper.getHourlyWage();
    await Future.wait([
      calculateMonthlyStats(yearMonth),
      _refreshCalendarCache(),
    ]);
    await NotificationService.instance.requestPermissions();
    await _syncRemindersSafely();
  }

  Future<void> loadScheduleByDate(String date) async {
    hourlyWage = await _dbHelper.getHourlyWage();
    currentSchedule = await _dbHelper.getScheduleByDate(date);
    final String yearMonth = date.substring(0, 7);
    await Future.wait([
      calculateMonthlyStats(yearMonth),
      _refreshCalendarCache(),
    ]);
    isLoading = false;
    notifyListeners();
  }

  Future<void> updateHourlyWage(int newWage, String currentDate) async {
    await _dbHelper.setHourlyWage(newWage);
    hourlyWage = newWage;
    await loadScheduleByDate(currentDate);
  }

  Future<void> calculateMonthlyStats(String yearMonth, {bool shouldNotify = false}) async {
    final monthlySchedules = await _dbHelper.getSchedulesByMonth(yearMonth);
    double totalHours = 0.0;
    int totalExpense = 0;

    for (final schedule in monthlySchedules) {
      totalHours += getDailyTotalHours(schedule);
      totalExpense += schedule.expenseAmount;
    }
    monthlyTotalSalary = (totalHours * hourlyWage).round();
    monthlyTotalExpense = totalExpense;
    if (shouldNotify) {
      notifyListeners();
    }
  }

  // ── 排班工時委派 ──

  double calculateHours(String start, String end) =>
      _shiftService.calculateHours(start, end);

  double getDailyTotalHours(ScheduleModel? schedule) =>
      _shiftService.getDailyTotalHours(schedule);

  Future<void> addWorkShift({
    required String date,
    required String position,
    required String startTime,
    required String endTime,
  }) async {
    await _shiftService.addWorkShift(
      date: date,
      position: position,
      startTime: startTime,
      endTime: endTime,
    );
    await loadScheduleByDate(date);
    await _syncRemindersSafely();
  }

  Future<void> editWorkShift({
    required String date,
    required int index,
    required String newPosition,
    required String newStart,
    required String newEnd,
  }) async {
    await _shiftService.editWorkShift(
      date: date,
      index: index,
      newPosition: newPosition,
      newStart: newStart,
      newEnd: newEnd,
    );
    await loadScheduleByDate(date);
    await _syncRemindersSafely();
  }

  Future<void> deleteWorkShift({required String date, required int index}) async {
    await _shiftService.deleteWorkShift(date: date, index: index);
    await loadScheduleByDate(date);
    await _syncRemindersSafely();
  }

  // ── 每日收支委派 ──

  Future<void> addTransaction({
    required String date,
    required String itemTitle,
    required int itemAmount,
    required bool isIncome,
  }) async {
    final cashDelta = await _txService.addTransaction(
      date: date,
      itemTitle: itemTitle,
      itemAmount: itemAmount,
      isIncome: isIncome,
      fallbackSchedule: currentSchedule?.date == date ? currentSchedule : null,
    );
    await loadScheduleByDate(date);
    await adjustCurrentCash(cashDelta);
    await _syncRemindersSafely();
  }

  Future<void> editTransaction({
    required String date,
    required int index,
    required String newTitle,
    required int newAmount,
    required bool isIncome,
  }) async {
    final cashDelta = await _txService.editTransaction(
      date: date,
      index: index,
      newTitle: newTitle,
      newAmount: newAmount,
      isIncome: isIncome,
    );
    if (cashDelta == null) return;
    await loadScheduleByDate(date);
    await adjustCurrentCash(cashDelta);
    await _syncRemindersSafely();
  }

  Future<void> deleteTransaction({
    required String date,
    required int index,
    required bool isIncome,
  }) async {
    final cashDelta = await _txService.deleteTransaction(
      date: date,
      index: index,
      isIncome: isIncome,
    );
    if (cashDelta == null) return;
    await loadScheduleByDate(date);
    await adjustCurrentCash(cashDelta);
    await _syncRemindersSafely();
  }

  // ── AI 拍照 / 相簿班表導入 ──

  Future<List<Map<String, dynamic>>> scanAndImportSchedule(
    BuildContext context,
    ImageSource source,
    String currentDate,
  ) async {
    final List<Map<String, dynamic>> importedSchedules = [];
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (image == null) return importedSchedules;

      isLoading = true;
      notifyListeners();

      final imageBytes = await image.readAsBytes();
      final String targetYear = currentDate.substring(0, 4);
      final parsedList = await _aiService.scanScheduleImage(imageBytes, targetYear);

      for (final item in parsedList) {
        final String date = item['date'] ?? '';
        if (date.isEmpty) continue;

        await _shiftService.addWorkShift(
          date: date,
          position: item['position'] ?? '打工班',
          startTime: item['start_time'] ?? '17:00',
          endTime: item['end_time'] ?? '22:00',
        );
        importedSchedules.add(item);
      }

      await loadScheduleByDate(currentDate);
      await _syncRemindersSafely();
      return importedSchedules;
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ 班表導入失敗: $e')),
        );
      }
    } finally {
      isLoading = false;
      notifyListeners();
    }
    return importedSchedules;
  }

  // ── 理財戰情室委派 ──

  int get monthlyTargetSavings => _budgetManager.monthlyTargetSavings;
  int get currentCash => _budgetManager.currentCash;
  int get dailySafeBudget => _budgetManager.dailySafeBudget;

  Future<void> loadTargetSavings() async {
    await _budgetManager.load();
    notifyListeners();
  }

  Future<void> updateTargetSavings(int target) async {
    await _budgetManager.updateTargetSavings(target);
    notifyListeners();
  }

  Future<void> updateCurrentCash(int cash) async {
    await _budgetManager.updateCurrentCash(cash);
    notifyListeners();
  }

  Future<void> adjustCurrentCash(int amountDifference) async {
    await _budgetManager.adjustCurrentCash(amountDifference);
    notifyListeners();
  }

  Future<String> claimPreviousMonthSalary() async {
    final now = DateTime.now();
    final currentMonthStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final message = await _budgetManager.claimPreviousMonthSalary(
      getSalaryForMonth: (yearMonth) async {
        await calculateMonthlyStats(yearMonth);
        return monthlyTotalSalary;
      },
    );

    await calculateMonthlyStats(currentMonthStr);
    notifyListeners();
    return message;
  }
}
