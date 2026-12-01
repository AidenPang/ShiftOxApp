import 'package:google_generative_ai/google_generative_ai.dart';

/// 「牛馬總管」Gemini Function Calling 工具結構聲明
class AiToolDeclarations {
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
}
