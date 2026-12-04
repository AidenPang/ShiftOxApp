import 'dart:convert';
import '../models/database_helper.dart';
import '../models/schedule_model.dart';

/// 每日支出與收入記帳 CRUD 服務（嚴格隔離寫入，保留既有排班資料）
class TransactionService {
  final DatabaseHelper _dbHelper;

  TransactionService(this._dbHelper);

  /// 安全解析該日期的來源資料（嚴禁把其他日期的暫存資料當成 fallback 跨日複製）
  static ScheduleModel? resolveSourceSchedule(
    String targetDate,
    ScheduleModel? dbSchedule,
    ScheduleModel? fallbackSchedule,
  ) {
    if (dbSchedule != null) return dbSchedule;
    if (fallbackSchedule != null && fallbackSchedule.date == targetDate) {
      return fallbackSchedule;
    }
    return null;
  }

  /// 新增收支明細，並回傳需調整的現金差額
  Future<int> addTransaction({
    required String date,
    required String itemTitle,
    required int itemAmount,
    required bool isIncome,
    ScheduleModel? fallbackSchedule,
  }) async {
    final dbSchedule = await _dbHelper.getScheduleByDate(date);
    final source = resolveSourceSchedule(date, dbSchedule, fallbackSchedule);
    final String migratedShifts = jsonEncode(source?.getShiftsList() ?? []);

    final List<Map<String, dynamic>> currentList = isIncome
        ? (source?.getIncomeList() ?? [])
        : (source?.getExpenseList() ?? []);

    currentList.add({
      'title': itemTitle.isEmpty ? '未命名' : itemTitle,
      'amount': itemAmount,
    });

    await _saveTransactionsPreservingShifts(
      date: date,
      dbSchedule: dbSchedule,
      migratedShifts: migratedShifts,
      updatedList: currentList,
      isIncome: isIncome,
    );

    return isIncome ? itemAmount : -itemAmount;
  }

  /// 修改單筆明細，並回傳需補退的現金差額
  Future<int?> editTransaction({
    required String date,
    required int index,
    required String newTitle,
    required int newAmount,
    required bool isIncome,
  }) async {
    final schedule = await _dbHelper.getScheduleByDate(date);
    if (schedule == null) return null;

    final currentList = isIncome ? schedule.getIncomeList() : schedule.getExpenseList();
    if (index < 0 || index >= currentList.length) return null;

    final int oldAmount = currentList[index]['amount'] as int;
    currentList[index] = {'title': newTitle, 'amount': newAmount};

    await _saveTransactionsPreservingShifts(
      date: date,
      dbSchedule: schedule,
      migratedShifts: jsonEncode(schedule.getShiftsList()),
      updatedList: currentList,
      isIncome: isIncome,
    );

    return isIncome ? (newAmount - oldAmount) : (oldAmount - newAmount);
  }

  /// 刪除單筆明細，並回傳需退回/扣除的現金差額
  Future<int?> deleteTransaction({
    required String date,
    required int index,
    required bool isIncome,
  }) async {
    final schedule = await _dbHelper.getScheduleByDate(date);
    if (schedule == null) return null;

    final currentList = isIncome ? schedule.getIncomeList() : schedule.getExpenseList();
    if (index < 0 || index >= currentList.length) return null;

    final int deletedAmount = currentList[index]['amount'] as int;
    currentList.removeAt(index);

    await _saveTransactionsPreservingShifts(
      date: date,
      dbSchedule: schedule,
      migratedShifts: jsonEncode(schedule.getShiftsList()),
      updatedList: currentList,
      isIncome: isIncome,
    );

    return isIncome ? -deletedAmount : deletedAmount;
  }

  Future<void> _saveTransactionsPreservingShifts({
    required String date,
    required ScheduleModel? dbSchedule,
    required String migratedShifts,
    required List<Map<String, dynamic>> updatedList,
    required bool isIncome,
  }) async {
    final int totalAmount = updatedList.fold(0, (sum, item) => sum + (item['amount'] as int));
    final String jsonNoteString = jsonEncode(updatedList);

    final updatedSchedule = ScheduleModel(
      date: date,
      position: '',
      startTime: '',
      endTime: '',
      expenseAmount: isIncome ? (dbSchedule?.expenseAmount ?? 0) : totalAmount,
      expenseNote: isIncome ? (dbSchedule?.expenseNote ?? '[]') : jsonNoteString,
      incomeAmount: isIncome ? totalAmount : (dbSchedule?.incomeAmount ?? 0),
      incomeNote: isIncome ? jsonNoteString : (dbSchedule?.incomeNote ?? '[]'),
      shiftsNote: migratedShifts,
    );

    await _dbHelper.insertOrUpdateSchedule(updatedSchedule);
  }
}
