import 'dart:convert';
import '../models/database_helper.dart';
import '../models/schedule_model.dart';

/// 排班工時計算與多重班表 CRUD 服務（嚴格隔離寫入，不動到收支資料）
class ShiftScheduleService {
  final DatabaseHelper _dbHelper;

  ShiftScheduleService(this._dbHelper);

  /// 計算單班工時 (輸入 HH:mm, HH:mm ➔ 回傳 double 小時數，支援跨夜班)
  double calculateHours(String start, String end) {
    if (start.isEmpty || end.isEmpty || start == '--:--' || end == '--:--') {
      return 0.0;
    }
    try {
      final startParts = start.split(':');
      final endParts = end.split(':');
      final startMin = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
      var endMin = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);

      if (endMin < startMin) {
        endMin += 24 * 60;
      }
      return (endMin - startMin) / 60.0;
    } catch (_) {
      return 0.0;
    }
  }

  /// 取得單日所有排班的總工時
  double getDailyTotalHours(ScheduleModel? schedule) {
    if (schedule == null) return 0.0;
    final shifts = schedule.getShiftsList();
    double totalHours = 0.0;
    for (final shift in shifts) {
      totalHours += calculateHours(
        shift['start_time'] ?? '',
        shift['end_time'] ?? '',
      );
    }
    return totalHours;
  }

  /// 新增單筆排班 (存入 shifts_note JSON 陣列並清空舊單筆欄位)
  Future<void> addWorkShift({
    required String date,
    required String position,
    required String startTime,
    required String endTime,
  }) async {
    final existing = await _dbHelper.getScheduleByDate(date);
    final schedule =
        existing ?? ScheduleModel(date: date, position: '', startTime: '', endTime: '');

    final shifts = schedule.getShiftsList();
    shifts.add({
      'position': position,
      'start_time': startTime,
      'end_time': endTime,
    });

    await _saveShiftsPreservingTransactions(date, schedule, shifts);
  }

  /// 修改單筆排班
  Future<void> editWorkShift({
    required String date,
    required int index,
    required String newPosition,
    required String newStart,
    required String newEnd,
  }) async {
    final existing = await _dbHelper.getScheduleByDate(date);
    if (existing == null) return;

    final shifts = existing.getShiftsList();
    if (index < 0 || index >= shifts.length) return;

    shifts[index] = {
      'position': newPosition,
      'start_time': newStart,
      'end_time': newEnd,
    };

    await _saveShiftsPreservingTransactions(date, existing, shifts);
  }

  /// 刪除單筆排班
  Future<void> deleteWorkShift({
    required String date,
    required int index,
  }) async {
    final existing = await _dbHelper.getScheduleByDate(date);
    if (existing == null) return;

    final shifts = existing.getShiftsList();
    if (index < 0 || index >= shifts.length) return;

    shifts.removeAt(index);
    await _saveShiftsPreservingTransactions(date, existing, shifts);
  }

  Future<void> _saveShiftsPreservingTransactions(
    String date,
    ScheduleModel existing,
    List<Map<String, dynamic>> shifts,
  ) async {
    await _dbHelper.insertOrUpdateSchedule(
      ScheduleModel(
        date: date,
        position: '',
        startTime: '',
        endTime: '',
        expenseAmount: existing.expenseAmount,
        expenseNote: existing.expenseNote,
        incomeAmount: existing.incomeAmount,
        incomeNote: existing.incomeNote,
        shiftsNote: jsonEncode(shifts),
      ),
    );
  }
}
