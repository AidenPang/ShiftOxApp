import 'package:google_generative_ai/google_generative_ai.dart';
import '../controllers/schedule_controller.dart';
import '../models/database_helper.dart';
import '../models/schedule_model.dart';

/// 「牛馬總管」AI 助理 Function Calling 工具定義與執行器
class AiTools {
  /// 註冊給 Gemini 的本地工具清單
  static final List<Tool> declarations = [
    Tool(
      functionDeclarations: [
        FunctionDeclaration(
          'upsert_work_shift',
          '新增或修改指定日期的打工排班時間與職位。當使用者說「今天提早到4點下班」、「幫我改班表」時設定 replace_existing 為 true；當說「新增一班」時設定為 false。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
              'position': Schema(SchemaType.string, description: '工作職位，例如：盛飯、夾菜、晚班、打工班'),
              'start_time': Schema(SchemaType.string, description: '上班時間，24小時制 HH:mm，例如 17:00'),
              'end_time': Schema(SchemaType.string, description: '下班時間，24小時制 HH:mm，例如 21:00'),
              'replace_existing': Schema(
                SchemaType.boolean,
                description: '若為 true，會更新該日既有的排班時間；若為 false，則在該日新增一筆排班',
              ),
            },
            requiredProperties: ['date', 'end_time', 'replace_existing'],
          ),
        ),
        FunctionDeclaration(
          'add_transaction',
          '記錄指定日期的消費支出或額外收入，並自動連動更新手頭現有現金水位。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
              'title': Schema(SchemaType.string, description: '消費或收入項目名稱，例如：晚餐、買飲料、小費'),
              'amount': Schema(SchemaType.integer, description: '金額（正整數，單位：元）'),
              'is_income': Schema(SchemaType.boolean, description: 'false 代表支出消費，true 代表額外收入'),
            },
            requiredProperties: ['date', 'title', 'amount', 'is_income'],
          ),
        ),
        FunctionDeclaration(
          'query_monthly_summary',
          '查詢指定月份的總工時、預估薪資、總消費、總額外收入、當月預估結餘，以及理財戰情室的現有現金與今日伙食安全額度。',
          Schema(
            SchemaType.object,
            properties: {
              'year_month': Schema(SchemaType.string, description: '年月，格式必須為 YYYY-MM'),
            },
            requiredProperties: ['year_month'],
          ),
        ),
        FunctionDeclaration(
          'query_position_stats',
          '統計指定月份內各個打工職位（如盛飯、夾菜等）的出勤次數與總工時。',
          Schema(
            SchemaType.object,
            properties: {
              'year_month': Schema(SchemaType.string, description: '年月，格式必須為 YYYY-MM'),
              'keyword': Schema(SchemaType.string, description: '選填，欲查詢的特定職位關鍵字，例如「盛飯」'),
            },
            requiredProperties: ['year_month'],
          ),
        ),
        FunctionDeclaration(
          'query_day_detail',
          '查詢特定某一天的排班班表、消費明細與收入明細。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
            },
            requiredProperties: ['date'],
          ),
        ),
      ],
    ),
  ];

  /// 執行 Gemini 呼叫的本地函式，並回傳 JSON 結果
  static Future<Map<String, Object?>> execute(
    String name,
    Map<String, Object?> args,
    ScheduleController controller,
  ) async {
    switch (name) {
      case 'upsert_work_shift':
        return _handleUpsertWorkShift(args, controller);
      case 'add_transaction':
        return _handleAddTransaction(args, controller);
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
      final firstShift = shifts[0];
      final newPosition = args['position']?.toString().isNotEmpty == true
          ? args['position'].toString()
          : (firstShift['position']?.toString() ?? '打工班');
      final newStart = args['start_time']?.toString().isNotEmpty == true
          ? args['start_time'].toString()
          : (firstShift['start_time']?.toString() ?? '17:00');

      await controller.editWorkShift(
        date: date,
        index: 0,
        newPosition: newPosition,
        newStart: newStart,
        newEnd: endTime,
      );

      final hours = controller.calculateHours(newStart, endTime);
      return {
        'status': 'updated',
        'date': date,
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

    final hours = controller.getDailyTotalHours(schedule);
    return {
      'date': date,
      'shifts': schedule.getShiftsList(),
      'total_hours': double.parse(hours.toStringAsFixed(2)),
      'estimated_daily_salary': (hours * controller.hourlyWage).round(),
      'expense_total': schedule.expenseAmount,
      'expenses': schedule.getExpenseList(),
      'income_total': schedule.incomeAmount,
      'incomes': schedule.getIncomeList(),
    };
  }
}
