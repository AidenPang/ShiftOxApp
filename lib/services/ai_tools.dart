import 'package:google_generative_ai/google_generative_ai.dart';
import '../controllers/schedule_controller.dart';
import '../models/database_helper.dart';
import '../models/schedule_model.dart';
import 'ai_tool_declarations.dart';

/// 「牛馬總管」AI 助理 Function Calling 工具執行器
class AiTools {
  static List<Tool> get declarations => AiToolDeclarations.declarations;

  /// 判斷該工具是否會異動本地資料庫（寫入／修改／刪除皆需使用者確認）
  static bool isWriteTool(String name) =>
      name == 'upsert_work_shift' ||
      name == 'delete_work_shift' ||
      name == 'add_transaction' ||
      name == 'edit_transaction' ||
      name == 'delete_transaction';

  /// 執行 Gemini 呼叫的本地函式，並回傳 JSON 結果
  static Future<Map<String, Object?>> execute(
    String name,
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    switch (name) {
      case 'upsert_work_shift':
        return _handleUpsertWorkShift(args, controller);
      case 'delete_work_shift':
        return _handleDeleteWorkShift(args, controller);
      case 'add_transaction':
        return _handleAddTransaction(args, controller);
      case 'edit_transaction':
        return _handleEditTransaction(args, controller);
      case 'delete_transaction':
        return _handleDeleteTransaction(args, controller);
      case 'query_monthly_summary':
        return _handleQueryMonthlySummary(args, controller);
      case 'query_position_stats':
        return _handleQueryPositionStats(args);
      case 'query_day_detail':
        return _handleQueryDayDetail(args, controller);
      default:
        return {'error': '未知的工具指令: $name'};
    }
  }

  static Future<Map<String, Object?>> _handleUpsertWorkShift(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final date = args['date']?.toString() ?? '';
    if (date.length != 10) return {'error': '日期格式不正確，需為 YYYY-MM-DD'};

    final endTime = args['end_time']?.toString() ?? '22:00';
    final replaceExisting = args['replace_existing'] == true;
    final existing = await DatabaseHelper.instance.getScheduleByDate(date);
    final shifts = existing?.getShiftsList() ?? [];

    if (replaceExisting && shifts.isNotEmpty) {
      final idx = (int.tryParse(args['index']?.toString() ?? '0') ?? 0)
          .clamp(0, shifts.length - 1);
      final targetShift = shifts[idx];
      final newPosition = args['position']?.toString().isNotEmpty == true
          ? args['position'].toString()
          : (targetShift['position']?.toString() ?? '打工班');
      final newStart = args['start_time']?.toString().isNotEmpty == true
          ? args['start_time'].toString()
          : (targetShift['start_time']?.toString() ?? '17:00');

      await controller.editWorkShift(
        date: date,
        index: idx,
        newPosition: newPosition,
        newStart: newStart,
        newEnd: endTime,
      );

      final hours = controller.calculateHours(newStart, endTime);
      return {
        'status': 'updated',
        'date': date,
        'index': idx,
        'position': newPosition,
        'start_time': newStart,
        'end_time': endTime,
        'hours': double.parse(hours.toStringAsFixed(2)),
      };
    } else {
      final position = args['position']?.toString().isNotEmpty == true
          ? args['position'].toString()
          : '打工班';
      final startTime = args['start_time']?.toString().isNotEmpty == true
          ? args['start_time'].toString()
          : '17:00';

      await controller.addWorkShift(
        date: date,
        position: position,
        startTime: startTime,
        endTime: endTime,
      );

      final hours = controller.calculateHours(startTime, endTime);
      return {
        'status': 'added',
        'date': date,
        'position': position,
        'start_time': startTime,
        'end_time': endTime,
        'hours': double.parse(hours.toStringAsFixed(2)),
      };
    }
  }

  static Future<Map<String, Object?>> _handleDeleteWorkShift(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final date = args['date']?.toString() ?? '';
    final index = int.tryParse(args['index']?.toString() ?? '');
    if (date.length != 10 || index == null) {
      return {'error': '日期或索引無效'};
    }
    await controller.deleteWorkShift(date: date, index: index);
    return {'status': 'deleted', 'date': date, 'index': index};
  }

  static Future<Map<String, Object?>> _handleAddTransaction(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final date = args['date']?.toString() ?? '';
    final title = args['title']?.toString() ?? '未命名';
    final amount = int.tryParse(args['amount']?.toString() ?? '0') ?? 0;
    final isIncome = args['is_income'] == true;

    if (date.length != 10 || amount <= 0) {
      return {'error': '日期或金額無效'};
    }

    await controller.addTransaction(
      date: date,
      itemTitle: title,
      itemAmount: amount,
      isIncome: isIncome,
    );

    return {
      'status': 'success',
      'type': isIncome ? '收入' : '支出',
      'date': date,
      'title': title,
      'amount': amount,
      'updated_current_cash': controller.currentCash,
    };
  }

  static Future<Map<String, Object?>> _handleEditTransaction(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final date = args['date']?.toString() ?? '';
    final index = int.tryParse(args['index']?.toString() ?? '');
    final newTitle = args['new_title']?.toString() ?? '未命名';
    final newAmount = int.tryParse(args['new_amount']?.toString() ?? '0') ?? 0;
    final isIncome = args['is_income'] == true;

    if (date.length != 10 || index == null || newAmount <= 0) {
      return {'error': '日期、索引或金額無效'};
    }

    await controller.editTransaction(
      date: date,
      index: index,
      newTitle: newTitle,
      newAmount: newAmount,
      isIncome: isIncome,
    );

    return {
      'status': 'updated',
      'type': isIncome ? '收入' : '支出',
      'date': date,
      'index': index,
      'new_title': newTitle,
      'new_amount': newAmount,
      'updated_current_cash': controller.currentCash,
    };
  }

  static Future<Map<String, Object?>> _handleDeleteTransaction(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final date = args['date']?.toString() ?? '';
    final index = int.tryParse(args['index']?.toString() ?? '');
    final isIncome = args['is_income'] == true;

    if (date.length != 10 || index == null) {
      return {'error': '日期或索引無效'};
    }

    await controller.deleteTransaction(
      date: date,
      index: index,
      isIncome: isIncome,
    );

    return {
      'status': 'deleted',
      'type': isIncome ? '收入' : '支出',
      'date': date,
      'index': index,
      'updated_current_cash': controller.currentCash,
    };
  }

  static Future<Map<String, Object?>> _handleQueryMonthlySummary(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final yearMonth = args['year_month']?.toString() ?? '';
    if (yearMonth.length != 7) return {'error': '年月格式不正確，需為 YYYY-MM'};

    final schedules = await DatabaseHelper.instance.getSchedulesByMonth(yearMonth);
    final wage = await DatabaseHelper.instance.getHourlyWage();

    double totalHours = 0.0;
    int shiftDays = 0;
    int totalShifts = 0;
    int totalExpense = 0;
    int totalIncome = 0;

    for (final s in schedules) {
      final shifts = s.getShiftsList();
      if (shifts.isNotEmpty) shiftDays++;
      totalShifts += shifts.length;
      totalHours += controller.getDailyTotalHours(s);
      totalExpense += s.expenseAmount;
      totalIncome += s.incomeAmount;
    }

    final estimatedSalary = (totalHours * wage).round();
    final netBalance = estimatedSalary + totalIncome - totalExpense;

    return {
      'year_month': yearMonth,
      'hourly_wage': wage,
      'shift_days': shiftDays,
      'total_shifts': totalShifts,
      'total_hours': double.parse(totalHours.toStringAsFixed(2)),
      'estimated_salary': estimatedSalary,
      'total_expense': totalExpense,
      'total_extra_income': totalIncome,
      'net_estimated_balance': netBalance,
      'current_cash_on_hand': controller.currentCash,
      'monthly_savings_target': controller.monthlyTargetSavings,
      'daily_safe_food_budget': controller.dailySafeBudget,
    };
  }

  static Future<Map<String, Object?>> _handleQueryPositionStats(
    Map<String, Object?> args,
  ) async {
    final yearMonth = args['year_month']?.toString() ?? '';
    if (yearMonth.length != 7) return {'error': '年月格式不正確，需為 YYYY-MM'};

    final keyword = args['keyword']?.toString().trim() ?? '';
    final schedules = await DatabaseHelper.instance.getSchedulesByMonth(yearMonth);
    final Map<String, int> counts = {};

    for (final ScheduleModel s in schedules) {
      for (final shift in s.getShiftsList()) {
        final pos = (shift['position']?.toString() ?? '打工班').trim();
        if (keyword.isEmpty || pos.contains(keyword)) {
          counts[pos] = (counts[pos] ?? 0) + 1;
        }
      }
    }

    final int matchedTotal = counts.values.fold(0, (a, b) => a + b);
    return {
      'year_month': yearMonth,
      'keyword': keyword.isEmpty ? null : keyword,
      'matched_total_count': matchedTotal,
      'position_breakdown': counts,
    };
  }

  static Future<Map<String, Object?>> _handleQueryDayDetail(
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    final date = args['date']?.toString() ?? '';
    if (date.length != 10) return {'error': '日期格式不正確，需為 YYYY-MM-DD'};

    final schedule = await DatabaseHelper.instance.getScheduleByDate(date);
    if (schedule == null) {
      return {'date': date, 'shifts': [], 'expenses': [], 'incomes': [], 'note': '該日無任何紀錄'};
    }

    List<Map<String, dynamic>> withIndex(List<Map<String, dynamic>> items) =>
        List.generate(items.length, (i) => {'index': i, ...items[i]});

    final hours = controller.getDailyTotalHours(schedule);
    return {
      'date': date,
      'shifts': withIndex(schedule.getShiftsList()),
      'total_hours': double.parse(hours.toStringAsFixed(2)),
      'estimated_daily_salary': (hours * controller.hourlyWage).round(),
      'expense_total': schedule.expenseAmount,
      'expenses': withIndex(schedule.getExpenseList()),
      'income_total': schedule.incomeAmount,
      'incomes': withIndex(schedule.getIncomeList()),
    };
  }
}
