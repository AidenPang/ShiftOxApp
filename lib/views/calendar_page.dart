import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:image_picker/image_picker.dart';
import '../controllers/schedule_controller.dart';
import '../models/schedule_model.dart';
import 'widgets/ai_assistant_fab.dart';
import 'widgets/calendar_bottom_bar.dart';
import 'widgets/dialogs.dart';
import 'widgets/finance_card.dart';
import 'widgets/monthly_stats_bar.dart';
import 'widgets/expense_list_view.dart';
import 'widgets/shift_list_view.dart';
import 'widgets/income_summary_card.dart';
import 'widgets/shift_calendar_view.dart';

class CalendarPage extends StatefulWidget {
  final ScheduleController controller; // 💡 接收外面傳進來的 Controller
  const CalendarPage({super.key, required this.controller});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late final ScheduleController _controller; // 💡 用 late 宣告，底下都不用改名！
  DateTime _selectedDay = DateTime.now();
  DateTime _focusedDay = DateTime.now();
  late Future<void> _loadDataFuture;
  CalendarFormat _calendarFormat = CalendarFormat.week;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller; // 💡 將外部傳來的接進來
    String todayStr = _formatDate(_selectedDay);
    _loadDataFuture = Future.wait([
      _controller.initSettingsAndStats(todayStr.substring(0, 7)),
      _controller.loadScheduleByDate(todayStr), 
    ]);
  }

  String _formatDate(DateTime date) {
    return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
  }

  Future<void> _loadCurrentDayData() async {
    String dateStr = _formatDate(_selectedDay);
    await _controller.loadScheduleByDate(dateStr);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _loadDataFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        return ListenableBuilder(
          listenable: _controller,
          builder: (context, child) {
            String dateString = _formatDate(_selectedDay);
            ScheduleModel? schedule = _controller.currentSchedule;

            // 1. 抓取新的「多重排班」陣列 (取代原本的 position, startTime, endTime)
            List<Map<String, dynamic>> shiftList = schedule?.getShiftsList() ?? [];

            // 2. 收支部分維持你的原樣
            int expenseAmount = schedule?.expenseAmount ?? 0;
            List<Map<String, dynamic>> expenseList = schedule?.getExpenseList() ?? [];
            int incomeAmount = schedule?.incomeAmount ?? 0;
            List<Map<String, dynamic>> incomeList = schedule?.getIncomeList() ?? [];

            // 3. 改用新方法：加總今天「所有」班表的時數
            double todayHours = _controller.getDailyTotalHours(schedule);
            int todaySalary = (todayHours * _controller.hourlyWage).round();

            return Scaffold(
              appBar: AppBar(
                title: const Text('🌾 牛馬日誌', style: TextStyle(fontWeight: FontWeight.bold)),
                centerTitle: false,
                actions: [
                  IconButton(
                    icon: const Icon(Icons.notifications_none_rounded),
                    tooltip: "智慧提醒設定",
                    onPressed: () => showDialog(
                      context: context,
                      builder: (context) => const ReminderDialog(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.monetization_on_outlined),
                    tooltip: "設定時薪",
                    onPressed: () => showDialog(
                      context: context,
                      builder: (context) => WageSettingDialog(controller: _controller, currentDateStr: dateString),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_photo_alternate_rounded),
                    tooltip: "從相簿導入班表",
                    onPressed: () async {
                      final results = await _controller.scanAndImportSchedule(context, ImageSource.gallery, dateString);
                      if (results.isNotEmpty && context.mounted) {
                        showDialog(
                          context: context,
                          builder: (context) => ImportResultDialog(results: results),
                        );
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.cloud_sync_outlined),
                    tooltip: "資料備份與還原",
                    onPressed: () => showDialog(
                      context: context,
                      builder: (context) => BackupDialog(controller: _controller),
                    ),
                  ),
                ],
              ),
              body: Stack(
                children: [
                  Column(
                    children: [
                      ShiftCalendarView(
                        controller: _controller,
                        selectedDay: _selectedDay,
                        focusedDay: _focusedDay,
                        calendarFormat: _calendarFormat,
                        onFormatChanged: (format) {
                          if (_calendarFormat != format) {
                            setState(() => _calendarFormat = format);
                          }
                        },
                        onPageChanged: (focusedDay) {
                          setState(() => _focusedDay = focusedDay);
                          final yearMonth =
                              '${focusedDay.year}-${focusedDay.month.toString().padLeft(2, '0')}';
                          _controller.calculateMonthlyStats(yearMonth, shouldNotify: true);
                        },
                        onDaySelected: (selectedDay, focusedDay) {
                          setState(() {
                            _selectedDay = selectedDay;
                            _focusedDay = focusedDay;
                          });
                          _loadCurrentDayData();
                        },
                      ),
                      const Divider(height: 1),
                      MonthlyStatsBar(
                        month: _focusedDay.month,
                        totalSalary: _controller.monthlyTotalSalary,
                        totalExpense: _controller.monthlyTotalExpense,
                      ),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(20.0, 16.0, 20.0, 12.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("📅 日期：$dateString", style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurfaceVariant)),
                              const SizedBox(height: 4),
                              ShiftListView(
                                shiftList: shiftList,
                                dateString: dateString,
                                controller: _controller,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: FinanceCard(
                                      title: "💰 今日草料 (預估薪資)",
                                      content: "$todaySalary 元",
                                      color: Theme.of(context).colorScheme.primary,
                                      subText: "時薪 \$ ${_controller.hourlyWage} 元",
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: () {
                                        final expenses = _controller.currentSchedule?.getExpenseList() ?? [];
                                        showModalBottomSheet(
                                          context: context,
                                          isScrollControlled: true,
                                          backgroundColor: Colors.transparent,
                                          builder: (context) => ExpenseListBottomSheet(
                                            date: dateString,
                                            expenses: expenses,
                                            onDelete: (index) async {
                                              await _controller.deleteTransaction(date: dateString, index: index, isIncome: false,);
                                            },
                                            onEdit: (index, newTitle, newAmount) async {
                                              await _controller.editTransaction(
                                                date: dateString,
                                                index: index,
                                                newTitle: newTitle,
                                                newAmount: newAmount,
                                                isIncome: false,
                                              );
                                            },
                                          ),
                                        );
                                      },
                                      child: FinanceCard(
                                        title: "💸 今日銀兩 (消費加總)",
                                        content: "$expenseAmount 元",
                                        color: Theme.of(context).colorScheme.error,
                                        subText: "共 ${expenseList.length} 筆明細 ❯",
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              IncomeSummaryCard(
                                dateString: dateString,
                                incomeAmount: incomeAmount,
                                incomeList: incomeList,
                                controller: _controller,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_controller.isLoading)
                    Container(
                      color: Colors.black.withAlpha(77),
                      child: Center(
                        child: Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                CircularProgressIndicator(),
                                SizedBox(height: 15),
                                Text("AI 總管正在分析班表...", style: TextStyle(fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              floatingActionButton: AiAssistantFab(
                controller: _controller,
                dateString: dateString,
              ),
              bottomNavigationBar: CalendarBottomBar(
                controller: _controller,
                dateString: dateString,
              ),
            );
          },
        );
      },
    );
  }
}