import Foundation

struct QueryResult: Codable {
    var columns: [String]
    var rows: [[String: AnyCodable]]
    var rowCount: Int
    var executionTime: Int

    struct AnyCodable: Codable {
        let value: Any

        init(_ value: Any) {
            self.value = value
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let string = try? container.decode(String.self) {
                value = string
            } else if let int = try? container.decode(Int.self) {
                value = int
            } else if let double = try? container.decode(Double.self) {
                value = double
            } else if let bool = try? container.decode(Bool.self) {
                value = bool
            } else if container.decodeNil() {
                value = NSNull()
            } else {
                value = ""
            }
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.singleValueContainer()
            if let string = value as? String {
                try container.encode(string)
            } else if let int = value as? Int {
                try container.encode(int)
            } else if let double = value as? Double {
                try container.encode(double)
            } else if let bool = value as? Bool {
                try container.encode(bool)
            } else if value is NSNull {
                try container.encodeNil()
            }
        }

        var stringValue: String {
            if value is NSNull || value == nil {
                return "NULL"
            }
            return String(describing: value)
        }
    }
}

struct QueryError: Codable {
    let error: String
    let code: String?
}

extension QueryResult {
    static let empty = QueryResult(columns: [], rows: [], rowCount: 0, executionTime: 0)
}
