import Foundation

actor NodeBridge {
    static let shared = NodeBridge()

    private let nodePath: String
    private let scriptsPath: String

    private init() {
        // 优先使用项目内的 Node.js 脚本
        if let bundledPath = Bundle.main.path(forResource: "Scripts", ofType: nil) {
            self.scriptsPath = bundledPath
        } else {
            // 开发环境路径
            let bundlePath = Bundle.main.bundlePath
            let projectRoot = URL(fileURLWithPath: bundlePath).deletingLastPathComponent().path
            self.scriptsPath = "\(projectRoot)/Scripts"
        }

        // 查找 node 可执行文件
        self.nodePath = NodeBridge.findNodePath()
    }

    private static func findNodePath() -> String {
        let possiblePaths = [
            "/usr/local/bin/node",
            "/opt/homebrew/bin/node",
            "/usr/bin/node"
        ]

        for path in possiblePaths {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }

        return "node"
    }

    private func execute(script: String, args: [String], timeout: TimeInterval = 30) async throws -> Data {
        return try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let pipe = Pipe()

            process.executableURL = URL(fileURLWithPath: nodePath)
            process.arguments = [script] + args
            process.standardOutput = pipe
            process.standardError = pipe

            // 设置超时
            var timedOut = false
            let timeoutWorkItem = DispatchWorkItem {
                timedOut = true
                process.terminate()
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timeoutWorkItem)

            do {
                try process.run()
                process.waitUntilExit()
                timeoutWorkItem.cancel()

                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8) ?? ""

                if timedOut {
                    continuation.resume(throwing: DatabaseError.connectionTimeout)
                } else if process.terminationStatus == 0 {
                    continuation.resume(returning: data)
                } else {
                    // 尝试解析错误 JSON
                    if let errorData = output.data(using: .utf8),
                       let errorJson = try? JSONDecoder().decode(QueryError.self, from: errorData) {
                        continuation.resume(throwing: DatabaseError.queryFailed(errorJson.error))
                    } else if output.contains("ECONNREFUSED") {
                        continuation.resume(throwing: DatabaseError.connectionRefused)
                    } else if output.contains("ETIMEDOUT") || output.contains("timeout") {
                        continuation.resume(throwing: DatabaseError.connectionTimeout)
                    } else {
                        continuation.resume(throwing: DatabaseError.nodeExecutionFailed(output))
                    }
                }
            } catch {
                timeoutWorkItem.cancel()
                continuation.resume(throwing: DatabaseError.processStartFailed(error.localizedDescription))
            }
        }
    }

    func testConnection(_ config: Connection) async throws -> Bool {
        let args = [
            scriptsPath + "/test-connection.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            config.database ?? "master"
        ]

        let data = try await execute(script: nodePath, args: args)

        struct Response: Codable {
            let success: Bool
        }

        let response = try JSONDecoder().decode(Response.self, from: data)
        return response.success
    }

    func listDatabases(_ config: Connection) async throws -> [String] {
        let args = [
            scriptsPath + "/list-databases.js",
            config.host,
            String(config.port),
            config.username,
            config.password
        ]

        let data = try await execute(script: nodePath, args: args)

        struct Response: Codable {
            let databases: [DatabaseInfo]
            struct DatabaseInfo: Codable {
                let database_name: String
            }
        }

        let response = try JSONDecoder().decode(Response.self, from: data)
        return response.databases.map { $0.database_name }
    }

    func listTables(_ config: Connection) async throws -> [TableInfo] {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/list-tables.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database
        ]

        let data = try await execute(script: nodePath, args: args)

        struct Response: Codable {
            let tables: [TableInfo]
        }

        let response = try JSONDecoder().decode(Response.self, from: data)
        return response.tables
    }

    func executeQuery(_ config: Connection, sql: String) async throws -> QueryResult {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/execute-query.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database,
            sql
        ]

        let data = try await execute(script: nodePath, args: args)
        let result = try JSONDecoder().decode(QueryResult.self, from: data)
        return result
    }

    func getTableStructure(_ config: Connection, table: String) async throws -> TableStructure {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/get-table-structure.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database,
            table
        ]

        let data = try await execute(script: nodePath, args: args)
        let result = try JSONDecoder().decode(TableStructure.self, from: data)
        return result
    }

    func getTableStats(_ config: Connection) async throws -> [TableStats] {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/get-table-stats.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database
        ]

        let data = try await execute(script: nodePath, args: args)

        struct Response: Codable {
            let tables: [TableStats]
        }

        let response = try JSONDecoder().decode(Response.self, from: data)
        return response.tables
    }

    func getPerformanceStats(_ config: Connection) async throws -> PerformanceData {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/get-performance-stats.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database
        ]

        let data = try await execute(script: nodePath, args: args, timeout: 60)

        struct PerformanceResponse: Codable {
            let performance: [PerformanceCounter]
            let waitStats: [WaitStatRaw]
            let sysInfo: [SysInfoRaw]
            let connections: [ConnectionStatRaw]
            let activeQueries: [ActiveQueryRaw]
        }

        struct PerformanceCounter: Codable {
            let object_name: String
            let counter_name: String
            let cntr_value: Double
        }

        struct WaitStatRaw: Codable {
            let wait_type: String
            let waiting_tasks_count: Int
            let wait_time_ms: Double
            let signal_wait_time_ms: Double
        }

        struct SysInfoRaw: Codable {
            let cpu_count: Int
            let hyperthread_ratio: Int
            let physical_memory_mb: Int
            let committed_memory_mb: Int
            let target_memory_mb: Int
        }

        struct ConnectionStatRaw: Codable {
            let database_name: String
            let connection_count: Int
        }

        struct ActiveQueryRaw: Codable {
            let session_id: Int
            let status: String
            let cpu_ms: Int
            let elapsed_ms: Int
            let logical_reads: Int
            let query_text: String
        }

        let response = try JSONDecoder().decode(PerformanceResponse.self, from: data)

        var perfData = PerformanceData()

        // 解析性能计数器
        for counter in response.performance {
            switch counter.counter_name {
            case "Batch Requests/sec":
                perfData.batchRequests = counter.cntr_value
            case "User Connections":
                perfData.userConnections = counter.cntr_value
            case "Page life expectancy":
                perfData.pageLifeExpectancy = counter.cntr_value
            case "SQL Compilations/sec":
                perfData.sqlCompilations = counter.cntr_value
            case "Number of Deadlocks/sec":
                perfData.deadlocks = counter.cntr_value
            case "Buffer cache hit ratio":
                perfData.bufferCacheHitRatio = counter.cntr_value
            default:
                break
            }
        }

        // 解析等待统计
        perfData.waitStats = response.waitStats.map { stat in
            PerformanceData.WaitStat(
                wait_type: stat.wait_type,
                waiting_tasks_count: stat.waiting_tasks_count,
                wait_time_ms: stat.wait_time_ms,
                signal_wait_time_ms: stat.signal_wait_time_ms
            )
        }

        // 解析连接统计
        perfData.connections = response.connections.map { conn in
            PerformanceData.ConnectionStat(
                database_name: conn.database_name,
                connection_count: conn.connection_count
            )
        }

        // 解析活动查询
        perfData.activeQueries = response.activeQueries.map { query in
            PerformanceData.ActiveQuery(
                session_id: query.session_id,
                status: query.status,
                cpu_ms: query.cpu_ms,
                elapsed_ms: query.elapsed_ms,
                logical_reads: query.logical_reads,
                query_text: query.query_text
            )
        }

        return perfData
    }

    func listDatabaseObjects(_ config: Connection) async throws -> DatabaseObjects {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/list-db-objects.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database
        ]

        let data = try await execute(script: nodePath, args: args)

        struct ObjectsResponse: Codable {
            let tables: [DbObjectRaw]
            let views: [DbObjectRaw]
            let procedures: [DbObjectRaw]
            let functions: [DbObjectRaw]
        }

        struct DbObjectRaw: Codable {
            let schema_name: String
            let object_name: String
            let object_type: String
        }

        let response = try JSONDecoder().decode(ObjectsResponse.self, from: data)

        var result = DatabaseObjects()

        result.tables = response.tables.map { obj in
            DatabaseObject(id: "\(obj.schema_name).\(obj.object_name)", name: obj.object_name, type: .table, schema: obj.schema_name)
        }

        result.views = response.views.map { obj in
            DatabaseObject(id: "\(obj.schema_name).\(obj.object_name)", name: obj.object_name, type: .view, schema: obj.schema_name)
        }

        result.procedures = response.procedures.map { obj in
            DatabaseObject(id: "\(obj.schema_name).\(obj.object_name)", name: obj.object_name, type: .storedProcedure, schema: obj.schema_name)
        }

        result.functions = response.functions.map { obj in
            DatabaseObject(id: "\(obj.schema_name).\(obj.object_name)", name: obj.object_name, type: .function, schema: obj.schema_name)
        }

        return result
    }

    func getDDL(_ config: Connection, objectType: String, objectName: String, schemaName: String) async throws -> String {
        guard let database = config.database else {
            throw DatabaseError.noDatabaseSelected
        }

        let args = [
            scriptsPath + "/get-ddl.js",
            config.host,
            String(config.port),
            config.username,
            config.password,
            database,
            objectType,
            objectName,
            schemaName
        ]

        let data = try await execute(script: nodePath, args: args, timeout: 30)

        struct DDLResponse: Codable {
            let ddl: String
        }

        let response = try JSONDecoder().decode(DDLResponse.self, from: data)
        return response.ddl
    }

    func getTableData(_ config: Connection, tableName: String, schemaName: String, limit: Int = 500) async throws -> QueryResult {
        let sql = "SELECT TOP \(limit) * FROM [\(schemaName)].[\(tableName)] WITH (NOLOCK)"
        return try await executeQuery(config, sql: sql)
    }
}

struct DatabaseObjects {
    var tables: [DatabaseObject] = []
    var views: [DatabaseObject] = []
    var procedures: [DatabaseObject] = []
    var functions: [DatabaseObject] = []
}

enum DatabaseError: LocalizedError {
    case processStartFailed(String)
    case nodeExecutionFailed(String)
    case queryFailed(String)
    case noDatabaseSelected
    case securityViolation
    case connectionTimeout
    case connectionRefused

    var errorDescription: String? {
        switch self {
        case .processStartFailed(let msg):
            return "无法启动 Node.js 进程: \(msg)"
        case .nodeExecutionFailed(let msg):
            return "Node.js 执行失败: \(msg)"
        case .queryFailed(let msg):
            return "查询失败: \(msg)"
        case .noDatabaseSelected:
            return "未选择数据库"
        case .securityViolation:
            return "安全错误：禁止执行写操作"
        case .connectionTimeout:
            return "连接超时，请检查服务器地址和端口"
        case .connectionRefused:
            return "连接被拒绝，请检查服务器是否运行或防火墙设置"
        }
    }
}
