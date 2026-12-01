import 'package:shared_preferences/shared_preferences.dart';

/// 理財戰情室：「手頭現金鐵則」與生存配速預算管理模組
class FinanceBudgetManager {
  int _monthlyTargetSavings = 10000;
  int get monthlyTargetSavings => _monthlyTargetSavings;

  int _currentCash = 0;
  int get currentCash => _currentCash;

  List<String> _claimedMonths = [];

  /// 讀取存錢目標、現有現金與已領薪水月份
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _monthlyTargetSavings = prefs.getInt('monthlyTarget') ?? 10000;
    _currentCash = prefs.getInt('currentCash') ?? 0;
    _claimedMonths = prefs.getStringList('claimedMonths') ?? [];
  }

  /// 更新存錢預留目標
  Future<void> updateTargetSavings(int target) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('monthlyTarget', target);
    _monthlyTargetSavings = target;
  }

  /// 手動校正現有現金水位
  Future<void> updateCurrentCash(int cash) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('currentCash', cash);
    _currentCash = cash;
  }

  /// 錢包自動連動：扣款與退款機制
  Future<void> adjustCurrentCash(int amountDifference) async {
    final prefs = await SharedPreferences.getInstance();
    _currentCash += amountDifference;
    await prefs.setInt('currentCash', _currentCash);
  }

  /// 領取上個月薪水 (必須由使用者主動觸發，嚴禁預支)
  Future<String> claimPreviousMonthSalary({
    required Future<int> Function(String yearMonth) getSalaryForMonth,
  }) async {
    final now = DateTime.now();
    final lastMonthDate = DateTime(now.year, now.month - 1, 1);
    final lastMonthStr =
        '${lastMonthDate.year}-${lastMonthDate.month.toString().padLeft(2, '0')}';

    if (_claimedMonths.contains(lastMonthStr)) {
      return '⚠️ 您已經領取過 $lastMonthStr 的薪水囉！';
    }

    final lastMonthSalary = await getSalaryForMonth(lastMonthStr);
    if (lastMonthSalary == 0) {
      return '上個月 ($lastMonthStr) 沒有打工紀錄，無薪水可領！';
    }

    final prefs = await SharedPreferences.getInstance();
    _currentCash += lastMonthSalary;
    _claimedMonths.add(lastMonthStr);

    await prefs.setInt('currentCash', _currentCash);
    await prefs.setStringList('claimedMonths', _claimedMonths);

    return '🎉 成功領取 $lastMonthStr 薪水：\$ $lastMonthSalary 元！';
  }

  /// 計算「今日伙食安全額度」
  int get dailySafeBudget {
    final int remainingBudget = _currentCash - _monthlyTargetSavings;
    if (remainingBudget <= 0) return 0;

    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final int remainingDays = lastDay - now.day + 1;

    return (remainingBudget / remainingDays).floor();
  }
}
