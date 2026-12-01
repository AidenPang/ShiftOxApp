import 'package:google_generative_ai/google_generative_ai.dart';

/// 「牛馬總管」Gemini Function Calling 工具結構聲明
class AiToolDeclarations {
  static final List<Tool> declarations = [
    Tool(
      functionDeclarations: [
        FunctionDeclaration(
          'upsert_work_shift',
          '新增或修改指定日期的打工排班時間與職位。若使用者只說「代班 / 晚班」未提具體時間，預設 start_time 為 17:00、end_time 為 22:00；當同時有記帳需求時請與 add_transaction 一起呼叫。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
              'index': Schema(SchemaType.integer, description: '選填，欲修改的班表索引 (從 0 開始)，預設 0'),
              'position': Schema(SchemaType.string, description: '工作職位，例如：代班、盛飯、夾菜、晚班、打工班'),
              'start_time': Schema(SchemaType.string, description: '上班時間，24小時制 HH:mm，未指定預設 17:00'),
              'end_time': Schema(SchemaType.string, description: '下班時間，24小時制 HH:mm，未指定預設 22:00'),
              'replace_existing': Schema(
                SchemaType.boolean,
                description: '若為 true，會更新該日既有的排班；若為 false，則新增一筆排班（代班通常為 false）',
              ),
            },
            requiredProperties: ['date', 'replace_existing'],
          ),
        ),
        FunctionDeclaration(
          'delete_work_shift',
          '刪除指定日期的某一筆排班紀錄。呼叫前請先透過 query_day_detail 確認該筆班表的 index。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
              'index': Schema(SchemaType.integer, description: '欲刪除的班表索引 (從 0 開始)'),
            },
            requiredProperties: ['date', 'index'],
          ),
        ),
        FunctionDeclaration(
          'add_transaction',
          '新增一筆全新的消費支出或額外收入。注意：若使用者是要「修改/更正」剛剛記錯的內容，請勿呼叫此工具，應改用 edit_transaction！',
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
          'edit_transaction',
          '修改既有的某一筆支出或收入明細（例如改金額或項目名稱）。呼叫前請先用 query_day_detail 確認 index。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
              'index': Schema(SchemaType.integer, description: '欲修改的明細索引 (從 0 開始)'),
              'new_title': Schema(SchemaType.string, description: '修正後的項目名稱'),
              'new_amount': Schema(SchemaType.integer, description: '修正後的金額（正整數）'),
              'is_income': Schema(SchemaType.boolean, description: 'false 代表支出，true 代表收入'),
            },
            requiredProperties: ['date', 'index', 'new_title', 'new_amount', 'is_income'],
          ),
        ),
        FunctionDeclaration(
          'delete_transaction',
          '刪除既有的某一筆支出或收入明細（並自動退回/扣除現金水位）。呼叫前請先用 query_day_detail 確認 index。',
          Schema(
            SchemaType.object,
            properties: {
              'date': Schema(SchemaType.string, description: '日期，格式必須為 YYYY-MM-DD'),
              'index': Schema(SchemaType.integer, description: '欲刪除的明細索引 (從 0 開始)'),
              'is_income': Schema(SchemaType.boolean, description: 'false 代表支出，true 代表收入'),
            },
            requiredProperties: ['date', 'index', 'is_income'],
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
          '查詢特定某一天的排班班表、消費明細與收入明細（回傳資料皆附帶 index 索引，供後續修改或刪除使用）。',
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
}
