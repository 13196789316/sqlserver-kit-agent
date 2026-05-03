import Foundation

actor DatabaseService {
    static let shared = DatabaseService()

    private let nodeBridge = NodeBridge.shared

    private init() {}

    func testConnection(_ connection: Connection) async throws -> Bool {
        try await nodeBridge.testConnection(connection)
    }

    func listDatabases(_ connection: Connection) async throws -> [String] {
        try await nodeBridge.listDatabases(connection)
    }

    func listTables(_ connection: Connection) async throws -> [TableInfo] {
        try await nodeBridge.listTables(connection)
    }

    func executeQuery(_ connection: Connection, sql: String) async throws -> QueryResult {
        // 保存查询历史
        Task {
            try? await StorageService.shared.saveQueryHistory(connectionId: connection.id, sql: sql)
        }

        return try await nodeBridge.executeQuery(connection, sql: sql)
    }

    func getTableStructure(_ connection: Connection, table: String) async throws -> TableStructure {
        try await nodeBridge.getTableStructure(connection, table: table)
    }

    func getTableStats(_ connection: Connection) async throws -> [TableStats] {
        try await nodeBridge.getTableStats(connection)
    }

    func getPerformanceStats(_ connection: Connection) async throws -> PerformanceData {
        try await nodeBridge.getPerformanceStats(connection)
    }

    func listDatabaseObjects(_ connection: Connection) async throws -> DatabaseObjects {
        try await nodeBridge.listDatabaseObjects(connection)
    }

    func getDDL(_ connection: Connection, objectType: String, objectName: String, schemaName: String) async throws -> String {
        try await nodeBridge.getDDL(connection, objectType: objectType, objectName: objectName, schemaName: schemaName)
    }

    // MARK: - SQL 模式方法

    func getMissingIndexes(_ connection: Connection) async throws -> [MissingIndex] {
        guard let database = connection.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let sql = """
        SELECT
            mid.statement AS table_name,
            mid.equality_columns,
            mid.inequality_columns,
            mid.included_columns,
            migs.avg_total_user_cost * migs.avg_user_impact / 100.0 AS improvement_score
        FROM sys.dm_db_missing_index_groups mig
        INNER JOIN sys.dm_db_missing_index_details mid ON mig.index_handle = mid.index_handle
        INNER JOIN sys.dm_db_missing_index_group_stats migs ON mig.group_handle = migs.group_handle
        ORDER BY improvement_score DESC
        """

        let result = try await executeQuery(connection, sql: sql)

        return result.rows.compactMap { row -> MissingIndex? in
            guard let tableName = row["table_name"]?.stringValue,
                  let equalityCols = row["equality_columns"]?.stringValue else {
                return nil
            }

            return MissingIndex(
                tableName: tableName,
                equalityColumns: equalityCols,
                inequalityColumns: row["inequality_columns"]?.stringValue ?? "",
                includedColumns: row["included_columns"]?.stringValue ?? "",
                improvementScore: Double(row["improvement_score"]?.stringValue ?? "0") ?? 0
            )
        }
    }

    func getExecutionStats(_ connection: Connection) async throws -> [ExecutionStats] {
        guard let database = connection.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let sql = """
        SELECT TOP 50
            qs.execution_count,
            qs.total_elapsed_time / 1000 AS total_ms,
            qs.total_elapsed_time / (qs.execution_count * 1000) AS avg_ms,
            qs.total_logical_reads,
            qs.total_logical_reads / (qs.execution_count + 1) AS avg_logical_reads,
            SUBSTRING(qt.text, qs.statement_start_offset / 2 + 1,
                (CASE WHEN qs.statement_end_offset = -1 THEN DATALENGTH(qt.text)
                ELSE qs.statement_end_offset END - qs.statement_start_offset) / 2 + 1) AS query_text,
            db_name(qt.dbid) AS database_name
        FROM sys.dm_exec_query_stats qs
        CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) qt
        WHERE qs.total_elapsed_time > 100000
        ORDER BY qs.total_elapsed_time DESC
        """

        let result = try await executeQuery(connection, sql: sql)

        return result.rows.compactMap { row -> ExecutionStats? in
            guard let queryText = row["query_text"]?.stringValue else { return nil }

            return ExecutionStats(
                executionCount: Int(row["execution_count"]?.stringValue ?? "0") ?? 0,
                totalMs: Double(row["total_ms"]?.stringValue ?? "0") ?? 0,
                avgMs: Double(row["avg_ms"]?.stringValue ?? "0") ?? 0,
                totalLogicalReads: Int(row["total_logical_reads"]?.stringValue ?? "0") ?? 0,
                avgLogicalReads: Double(row["avg_logical_reads"]?.stringValue ?? "0") ?? 0,
                queryText: queryText,
                databaseName: row["database_name"]?.stringValue ?? ""
            )
        }
    }
}

struct MissingIndex: Identifiable {
    let id = UUID()
    let tableName: String
    let equalityColumns: String
    let inequalityColumns: String
    let includedColumns: String
    let improvementScore: Double

    var createStatement: String {
        var stmt = "CREATE INDEX idx_\(equalityColumns) ON \(tableName) (\(equalityColumns)"
        if !inequalityColumns.isEmpty {
            stmt += ", \(inequalityColumns)"
        }
        stmt += ")"
        if !includedColumns.isEmpty {
            stmt += " INCLUDE (\(includedColumns))"
        }
        return stmt
    }
}

struct ExecutionStats: Identifiable {
    let id = UUID()
    let executionCount: Int
    let totalMs: Double
    let avgMs: Double
    let totalLogicalReads: Int
    let avgLogicalReads: Double
    let queryText: String
    let databaseName: String
}
