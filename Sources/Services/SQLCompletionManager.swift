import Foundation

class SQLCompletionManager {
    static let shared = SQLCompletionManager()

    // SQL 关键字
    let keywords: [CompletionItem] = [
        // DQL
        CompletionItem(word: "SELECT", detail: "查询数据", type: .keyword),
        CompletionItem(word: "FROM", detail: "指定表", type: .keyword),
        CompletionItem(word: "WHERE", detail: "条件筛选", type: .keyword),
        CompletionItem(word: "AND", detail: "逻辑与", type: .keyword),
        CompletionItem(word: "OR", detail: "逻辑或", type: .keyword),
        CompletionItem(word: "NOT", detail: "逻辑非", type: .keyword),
        CompletionItem(word: "IN", detail: "在列表中", type: .keyword),
        CompletionItem(word: "LIKE", detail: "模糊匹配", type: .keyword),
        CompletionItem(word: "BETWEEN", detail: "范围查询", type: .keyword),
        CompletionItem(word: "IS NULL", detail: "空值判断", type: .keyword),
        CompletionItem(word: "IS NOT NULL", detail: "非空判断", type: .keyword),

        // 聚合
        CompletionItem(word: "GROUP BY", detail: "分组", type: .keyword),
        CompletionItem(word: "HAVING", detail: "分组条件", type: .keyword),
        CompletionItem(word: "ORDER BY", detail: "排序", type: .keyword),
        CompletionItem(word: "ASC", detail: "升序", type: .keyword),
        CompletionItem(word: "DESC", detail: "降序", type: .keyword),
        CompletionItem(word: "LIMIT", detail: "限制行数", type: .keyword),
        CompletionItem(word: "OFFSET", detail: "偏移量", type: .keyword),
        CompletionItem(word: "DISTINCT", detail: "去重", type: .keyword),
        CompletionItem(word: "TOP", detail: "SQL Server 限制", type: .keyword),
        CompletionItem(word: "WITH (NOLOCK)", detail: "无锁读取", type: .keyword),

        // JOIN
        CompletionItem(word: "JOIN", detail: "内连接", type: .keyword),
        CompletionItem(word: "INNER JOIN", detail: "内连接", type: .keyword),
        CompletionItem(word: "LEFT JOIN", detail: "左连接", type: .keyword),
        CompletionItem(word: "RIGHT JOIN", detail: "右连接", type: .keyword),
        CompletionItem(word: "FULL OUTER JOIN", detail: "全连接", type: .keyword),
        CompletionItem(word: "CROSS JOIN", detail: "交叉连接", type: .keyword),
        CompletionItem(word: "ON", detail: "连接条件", type: .keyword),
        CompletionItem(word: "AS", detail: "别名", type: .keyword),

        // 子查询
        CompletionItem(word: "EXISTS", detail: "存在判断", type: .keyword),
        CompletionItem(word: "IN", detail: "在列表中", type: .keyword),
        CompletionItem(word: "CASE", detail: "条件表达式", type: .keyword),
        CompletionItem(word: "WHEN", detail: "CASE 条件", type: .keyword),
        CompletionItem(word: "THEN", detail: "CASE 结果", type: .keyword),
        CompletionItem(word: "ELSE", detail: "CASE 否则", type: .keyword),
        CompletionItem(word: "END", detail: "结束", type: .keyword),
        CompletionItem(word: "UNION", detail: "合并查询", type: .keyword),
        CompletionItem(word: "UNION ALL", detail: "合并查询(含重复)", type: .keyword),
        CompletionItem(word: "INTERSECT", detail: "交集", type: .keyword),
        CompletionItem(word: "EXCEPT", detail: "差集", type: .keyword),

        // 函数
        CompletionItem(word: "COUNT", detail: "计数", type: .function),
        CompletionItem(word: "SUM", detail: "求和", type: .function),
        CompletionItem(word: "AVG", detail: "平均值", type: .function),
        CompletionItem(word: "MIN", detail: "最小值", type: .function),
        CompletionItem(word: "MAX", detail: "最大值", type: .function),

        // 字符串函数
        CompletionItem(word: "CONCAT", detail: "拼接字符串", type: .function),
        CompletionItem(word: "SUBSTRING", detail: "截取字符串", type: .function),
        CompletionItem(word: "LEN", detail: "长度", type: .function),
        CompletionItem(word: "LTRIM", detail: "去左空格", type: .function),
        CompletionItem(word: "RTRIM", detail: "去右空格", type: .function),
        CompletionItem(word: "UPPER", detail: "转大写", type: .function),
        CompletionItem(word: "LOWER", detail: "转小写", type: .function),
        CompletionItem(word: "REPLACE", detail: "替换", type: .function),
        CompletionItem(word: "CHARINDEX", detail: "查找位置", type: .function),
        CompletionItem(word: "STRING_AGG", detail: "字符串聚合", type: .function),

        // 日期函数
        CompletionItem(word: "GETDATE", detail: "当前日期", type: .function),
        CompletionItem(word: "GETUTCDATE", detail: "UTC 日期", type: .function),
        CompletionItem(word: "DATEADD", detail: "日期加减", type: .function),
        CompletionItem(word: "DATEDIFF", detail: "日期间隔", type: .function),
        CompletionItem(word: "YEAR", detail: "年", type: .function),
        CompletionItem(word: "MONTH", detail: "月", type: .function),
        CompletionItem(word: "DAY", detail: "日", type: .function),
        CompletionItem(word: "FORMAT", detail: "日期格式化", type: .function),

        // 转换函数
        CompletionItem(word: "CAST", detail: "类型转换", type: .function),
        CompletionItem(word: "CONVERT", detail: "类型转换", type: .function),
        CompletionItem(word: "TRY_CAST", detail: "安全转换", type: .function),
        CompletionItem(word: "IIF", detail: "条件表达式", type: .function),

        // 其他
        CompletionItem(word: "NULLIF", detail: "空值判断", type: .function),
        CompletionItem(word: "COALESCE", detail: "返回第一个非空", type: .function),
        CompletionItem(word: "NEWID", detail: "生成 GUID", type: .function),
        CompletionItem(word: "ROW_NUMBER", detail: "行号", type: .function),
        CompletionItem(word: "RANK", detail: "排名", type: .function),
        CompletionItem(word: "DENSE_RANK", detail: "密集排名", type: .function),

        // 系统函数
        CompletionItem(word: "SCOPE_IDENTITY", detail: "最新自增ID", type: .function),
        CompletionItem(word: "IDENT_CURRENT", detail: "自增ID", type: .function),
        CompletionItem(word: "DB_NAME", detail: "数据库名", type: .function),
        CompletionItem(word: "OBJECT_ID", detail: "对象ID", type: .function),
    ]

    // 常用 snippets
    let snippets: [CompletionItem] = [
        CompletionItem(word: "SELECT * FROM ", detail: "查询所有列", type: .snippet),
        CompletionItem(word: "SELECT TOP 100 * FROM ", detail: "TOP 100 查询", type: .snippet),
        CompletionItem(word: "SELECT COUNT(*) FROM ", detail: "计数查询", type: .snippet),
        CompletionItem(word: "SELECT FROM WHERE ", detail: "条件查询", type: .snippet),
        CompletionItem(word: "SELECT \n  *\nFROM \nWHERE \nORDER BY ", detail: "完整查询模板", type: .snippet),
        CompletionItem(word: "WITH (NOLOCK)\n", detail: "无锁提示", type: .snippet),
        CompletionItem(word: "JOIN  ON \n", detail: "JOIN 模板", type: .snippet),
        CompletionItem(word: "LEFT JOIN  ON \n", detail: "LEFT JOIN 模板", type: .snippet),
        CompletionItem(word: "GROUP BY \nHAVING ", detail: "分组聚合", type: .snippet),
        CompletionItem(word: "CASE WHEN  THEN  END", detail: "CASE 表达式", type: .snippet),
        CompletionItem(word: "IF EXISTS (\n  \n)\nBEGIN\n  \nEND", detail: "IF EXISTS 模板", type: .snippet),
        CompletionItem(word: "-- 注释\n", detail: "行注释", type: .snippet),
        CompletionItem(word: "/* \n */", detail: "块注释", type: .snippet),
    ]

    private var tables: [CompletionItem] = []
    private var columns: [String: [CompletionItem]] = [:] // tableName -> columns

    func setTables(_ tables: [TableInfo]) {
        self.tables = tables.map {
            CompletionItem(word: $0.table_name, detail: $0.type, type: .table)
        }
    }

    func setColumns(for tableName: String, columns: [ColumnInfo]) {
        self.columns[tableName.lowercased()] = columns.map {
            let type = $0.isPrimaryKey ? CompletionItem.CompletionType.columnPK : CompletionItem.CompletionType.column
            return CompletionItem(word: $0.COLUMN_NAME, detail: $0.formattedType, type: type)
        }
    }

    func getCompletions(for partial: String, context: SQLContext) -> [CompletionItem] {
        var results: [CompletionItem] = []

        let lowerPartial = partial.lowercased()

        // 根据上下文决定候选项
        switch context.currentClause {
        case .start, .selectClause, .afterSelect:
            // 关键词 + Snippets
            results.append(contentsOf: keywords.filter { $0.word.lowercased().hasPrefix(lowerPartial) })
            results.append(contentsOf: snippets.filter { $0.word.lowercased().hasPrefix(lowerPartial) })

            // 如果没有输入，添加常用 snippets
            if partial.isEmpty {
                results.insert(CompletionItem(word: "SELECT TOP 100 * FROM ", detail: "TOP 100 查询", type: .snippet), at: 0)
                results.insert(CompletionItem(word: "SELECT * FROM ", detail: "查询所有", type: .snippet), at: 0)
            }

        case .from, .afterFrom:
            // 表名补全
            results.append(contentsOf: tables.filter { $0.word.lowercased().hasPrefix(lowerPartial) })

            // 关键词
            results.append(contentsOf: keywords.filter {
                $0.word.lowercased().hasPrefix(lowerPartial) &&
                (context.currentClause == .from || context.currentClause == .afterFrom)
            })

        case .join:
            // 表名补全
            results.append(contentsOf: tables.filter { $0.word.lowercased().hasPrefix(lowerPartial) })

        case .whereClause, .afterWhere:
            // 条件关键词
            let conditionKeywords: [CompletionItem] = [
                CompletionItem(word: "AND", detail: "逻辑与", type: .keyword),
                CompletionItem(word: "OR", detail: "逻辑或", type: .keyword),
                CompletionItem(word: "NOT", detail: "逻辑非", type: .keyword),
                CompletionItem(word: "IN", detail: "在列表中", type: .keyword),
                CompletionItem(word: "LIKE", detail: "模糊匹配", type: .keyword),
                CompletionItem(word: "BETWEEN", detail: "范围", type: .keyword),
                CompletionItem(word: "IS NULL", detail: "空值", type: .keyword),
                CompletionItem(word: "EXISTS", detail: "存在", type: .keyword),
            ]
            results.append(contentsOf: conditionKeywords.filter { $0.word.lowercased().hasPrefix(lowerPartial) })

        case .groupBy, .afterGroupBy:
            results.append(contentsOf: keywords.filter { $0.word.lowercased().hasPrefix(lowerPartial) })

        case .orderBy, .afterOrderBy:
            results.append(contentsOf: [
                CompletionItem(word: "ASC", detail: "升序", type: .keyword),
                CompletionItem(word: "DESC", detail: "降序", type: .keyword),
            ].filter { $0.word.lowercased().hasPrefix(lowerPartial) })

        case .unknown:
            // 全局匹配
            results.append(contentsOf: keywords.filter { $0.word.lowercased().hasPrefix(lowerPartial) })
            results.append(contentsOf: tables.filter { $0.word.lowercased().hasPrefix(lowerPartial) })
            results.append(contentsOf: snippets.filter { $0.word.lowercased().hasPrefix(lowerPartial) })
        }

        // 去重并限制数量
        var seen = Set<String>()
        return results.filter { item in
            if seen.contains(item.word.lowercased()) { return false }
            seen.insert(item.word.lowercased())
            return true
        }.prefix(15).map { $0 }
    }
}

struct CompletionItem: Identifiable {
    let id = UUID()
    let word: String
    let detail: String
    let type: CompletionType

    enum CompletionType {
        case keyword
        case function
        case table
        case column
        case columnPK
        case snippet

        var icon: String {
            switch self {
            case .keyword: return "k"
            case .function: return "f"
            case .table: return "T"
            case .column, .columnPK: return "c"
            case .snippet: return "S"
            }
        }

        var color: String {
            switch self {
            case .keyword: return "blue"
            case .function: return "purple"
            case .table: return "green"
            case .column: return "orange"
            case .columnPK: return "red"
            case .snippet: return "teal"
            }
        }
    }
}
