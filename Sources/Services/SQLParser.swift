import Foundation

struct SQLContext {
    enum Clause {
        case start
        case selectClause
        case afterSelect
        case from
        case afterFrom
        case join
        case whereClause
        case afterWhere
        case groupBy
        case afterGroupBy
        case orderBy
        case afterOrderBy
        case unknown
    }

    let currentClause: Clause
    let partialWord: String
    let currentLine: String
    let cursorPosition: Int
}

class SQLParser {
    static let shared = SQLParser()

    private init() {}

    func parseContext(sql: String, cursorPosition: Int) -> SQLContext {
        let beforeCursor = String(sql.prefix(cursorPosition))
        let partialWord = extractCurrentWord(from: beforeCursor)
        let clause = determineClause(sql: beforeCursor)
        let currentLine = extractCurrentLine(from: beforeCursor)

        return SQLContext(
            currentClause: clause,
            partialWord: partialWord,
            currentLine: currentLine,
            cursorPosition: cursorPosition
        )
    }

    private func extractCurrentWord(from text: String) -> String {
        var word = ""
        for char in text.reversed() {
            if char.isLetter || char.isNumber || char == "_" || char == "." {
                word = String(char) + word
            } else {
                break
            }
        }
        return word
    }

    private func extractCurrentLine(from text: String) -> String {
        if let lastNewline = text.lastIndex(of: "\n") {
            return String(text[text.index(after: lastNewline)...])
        }
        return text
    }

    private func determineClause(sql: String) -> SQLContext.Clause {
        let upperSQL = sql.uppercased()
        let trimmed = sql.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()

        if trimmed.isEmpty {
            return .start
        }

        let withoutLineComments = removeLineComments(from: upperSQL)
        let withoutComments = removeBlockComments(from: withoutLineComments)

        if isInsideString(sql: sql) {
            return .unknown
        }

        let keywordPattern = "\\b(SELECT|FROM|WHERE|AND|OR|GROUP BY|HAVING|ORDER BY|JOIN|INNER|LEFT|RIGHT|FULL|CROSS|ON|AS|UNION|EXCEPT|INTERSECT|CASE|WHEN|THEN|ELSE|END|EXISTS|IN|LIKE|BETWEEN|IS NULL|NULL|TOP|LIMIT|OFFSET|DISTINCT|WITH)\\s*$"

        if let regex = try? NSRegularExpression(pattern: keywordPattern, options: []),
           let match = regex.firstMatch(in: withoutComments, options: [], range: NSRange(withoutComments.startIndex..., in: withoutComments)) {

            let matchedKeyword = String(withoutComments[Range(match.range, in: withoutComments)!]).trimmingCharacters(in: .whitespaces).uppercased()

            switch matchedKeyword {
            case "SELECT":
                return .selectClause

            case "FROM":
                return .from

            case "WHERE":
                return .whereClause

            case "AND", "OR", "NOT", "LIKE", "BETWEEN", "IN", "EXISTS", "IS NULL", "IS":
                return .afterWhere

            case "GROUP BY":
                return .groupBy

            case "HAVING":
                return .afterGroupBy

            case "ORDER BY":
                return .orderBy

            case "JOIN", "INNER", "LEFT", "RIGHT", "FULL", "CROSS":
                return .join

            case "UNION", "EXCEPT", "INTERSECT":
                return .afterSelect

            case "CASE":
                return .afterSelect

            case "WITH":
                return .selectClause

            default:
                return .unknown
            }
        }

        // FROM 后面
        let fromPattern = "\\bFROM\\s+(\\w+\\.)?\\w*$"
        if let regex = try? NSRegularExpression(pattern: fromPattern, options: []),
           regex.firstMatch(in: withoutComments, options: [], range: NSRange(withoutComments.startIndex..., in: withoutComments)) != nil {
            return .afterFrom
        }

        // WHERE 后面
        let wherePattern = "\\bWHERE\\s+.+$"
        if let regex = try? NSRegularExpression(pattern: wherePattern, options: []),
           regex.firstMatch(in: withoutComments, options: [], range: NSRange(withoutComments.startIndex..., in: withoutComments)) != nil {
            return .afterWhere
        }

        // GROUP BY 后面
        let groupByPattern = "\\bGROUP BY\\s+.+$"
        if let regex = try? NSRegularExpression(pattern: groupByPattern, options: []),
           regex.firstMatch(in: withoutComments, options: [], range: NSRange(withoutComments.startIndex..., in: withoutComments)) != nil {
            return .afterGroupBy
        }

        // ORDER BY 后面
        let orderByPattern = "\\bORDER BY\\s+.+$"
        if let regex = try? NSRegularExpression(pattern: orderByPattern, options: []),
           regex.firstMatch(in: withoutComments, options: [], range: NSRange(withoutComments.startIndex..., in: withoutComments)) != nil {
            return .afterOrderBy
        }

        // 简单字符串匹配后备
        if upperSQL.contains("SELECT") && !upperSQL.contains(" FROM ") {
            return .selectClause
        }

        return .unknown
    }

    private func removeLineComments(from sql: String) -> String {
        var result = sql
        while let range = result.range(of: "--") {
            let afterComment = result[range.upperBound...]
            if let newline = afterComment.firstIndex(of: "\n") {
                result = String(result[..<range.lowerBound]) + String(result[newline...])
            } else {
                result = String(result[..<range.lowerBound])
                break
            }
        }
        return result
    }

    private func removeBlockComments(from sql: String) -> String {
        var result = sql
        while let startRange = result.range(of: "/*") {
            if let endRange = result[startRange.upperBound...].range(of: "*/") {
                let endIndex = result.index(endRange.upperBound, offsetBy: 0, limitedBy: result.endIndex) ?? result.endIndex
                result = String(result[..<startRange.lowerBound]) + String(result[endIndex...])
            } else {
                break
            }
        }
        return result
    }

    private func isInsideString(sql: String) -> Bool {
        var singleQuotes = 0
        for char in sql {
            if char == "'" {
                singleQuotes += 1
            }
        }
        return singleQuotes % 2 == 1
    }
}
