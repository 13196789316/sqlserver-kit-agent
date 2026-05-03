import Foundation

struct DatabaseObject: Identifiable, Hashable {
    let id: String
    let name: String
    let type: ObjectType
    let schema: String?

    enum ObjectType: String, Hashable {
        case table = "BASE TABLE"
        case view = "VIEW"
        case storedProcedure = "PROCEDURE"
        case function = "FUNCTION"

        var icon: String {
            switch self {
            case .table: return "tablecells"
            case .view: return "eye"
            case .storedProcedure: return "function"
            case .function: return "function"
            }
        }
    }

    var fullName: String {
        if let schema = schema {
            return "\(schema).\(name)"
        }
        return name
    }
}

struct TableInfo: Codable, Hashable {
    let full_name: String
    let table_name: String
    let type: String

    var objectType: DatabaseObject.ObjectType {
        DatabaseObject.ObjectType(rawValue: type) ?? .table
    }

    var schema: String? {
        let parts = full_name.split(separator: ".")
        return parts.count > 1 ? String(parts[0]) : nil
    }
}

struct ColumnInfo: Codable, Hashable {
    let COLUMN_NAME: String
    let DATA_TYPE: String
    let CHARACTER_MAXIMUM_LENGTH: Int?
    let NUMERIC_PRECISION: Int?
    let NUMERIC_SCALE: Int?
    let IS_NULLABLE: String
    let COLUMN_DEFAULT: String?
    let is_primary_key: String

    var isPrimaryKey: Bool {
        is_primary_key == "YES"
    }

    var isNullable: Bool {
        IS_NULLABLE == "YES"
    }

    var formattedType: String {
        if let length = CHARACTER_MAXIMUM_LENGTH, length > 0 {
            return "\(DATA_TYPE)(\(length))"
        } else if let precision = NUMERIC_PRECISION, let scale = NUMERIC_SCALE {
            return "\(DATA_TYPE)(\(precision),\(scale))"
        }
        return DATA_TYPE
    }
}

struct IndexInfo: Codable, Hashable {
    let index_name: String
    let type_desc: String
    let is_primary_key: Bool
    let is_unique: Bool
    let columns: String
}

struct TableStructure: Codable {
    let columns: [ColumnInfo]
    let indexes: [IndexInfo]
}

struct TableStats: Codable, Hashable {
    let table_name: String
    let schema_name: String
    let row_count: Int

    var fullName: String {
        "\(schema_name).\(table_name)"
    }
}
