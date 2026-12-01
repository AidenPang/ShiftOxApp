/// AI 助理待使用者確認的寫入操作預覽模型
class PendingAiAction {
  final String toolName;
  final Map<String, Object?> args;
  final String title;
  final String detail;
  final bool isDelete;

  const PendingAiAction({
    required this.toolName,
    required this.args,
    required this.title,
    required this.detail,
    this.isDelete = false,
  });

  /// 從 Gemini FunctionCall 生成人類可讀的操作預覽
  factory PendingAiAction.fromToolCall(String name, Map<String, Object?> args) {
    final date = args['date']?.toString() ?? '';

    switch (name) {
      case 'upsert_work_shift':
        final isEdit = args['replace_existing'] == true;
        final pos = args['position']?.toString() ?? '打工班';
        final start = args['start_time']?.toString() ?? '預設';
        final end = args['end_time']?.toString() ?? '';
        return PendingAiAction(
          toolName: name,
          args: args,
          title: isEdit ? '🕒 修改排班' : '🕒 新增排班',
          detail: '$date | $pos ($start ~ $end)',
        );
      case 'delete_work_shift':
        final idx = args['index']?.toString() ?? '0';
        return PendingAiAction(
          toolName: name,
          args: args,
          title: '🗑️ 刪除排班',
          detail: '$date | 第 ${int.tryParse(idx) != null ? int.parse(idx) + 1 : 1} 筆班表',
          isDelete: true,
        );
      case 'add_transaction':
        final isIncome = args['is_income'] == true;
        final itemTitle = args['title']?.toString() ?? '未命名';
        final amount = args['amount']?.toString() ?? '0';
        return PendingAiAction(
          toolName: name,
          args: args,
          title: isIncome ? '💰 新增收入' : '💸 新增支出',
          detail: '$date | $itemTitle \$$amount 元',
        );
      case 'edit_transaction':
        final isIncome = args['is_income'] == true;
        final newTitle = args['new_title']?.toString() ?? '未命名';
        final newAmount = args['new_amount']?.toString() ?? '0';
        return PendingAiAction(
          toolName: name,
          args: args,
          title: isIncome ? '✏️ 修改收入' : '✏️ 修改支出',
          detail: '$date | 更正為 $newTitle \$$newAmount 元',
        );
      case 'delete_transaction':
        final isIncome = args['is_income'] == true;
        final idx = args['index']?.toString() ?? '0';
        return PendingAiAction(
          toolName: name,
          args: args,
          title: isIncome ? '🗑️ 刪除收入' : '🗑️ 刪除支出',
          detail: '$date | 第 ${int.tryParse(idx) != null ? int.parse(idx) + 1 : 1} 筆明細',
          isDelete: true,
        );
      default:
        return PendingAiAction(
          toolName: name,
          args: args,
          title: '⚙️ 執行操作',
          detail: '$name ($date)',
        );
    }
  }
}
