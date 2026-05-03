import Foundation
import SQLite

typealias SQLiteConnection = SQLite.Connection

actor StorageService {
    static let shared = StorageService()

    private var db: SQLiteConnection?
    private let connectionsTable = Table("connections")
    private let queryHistoryTable = Table("query_history")
    private let llmProvidersTable = Table("llm_providers")
    private let settingsTable = Table("settings")

    // Connections columns
    private let id = Expression<String>("id")
    private let name = Expression<String>("name")
    private let host = Expression<String>("host")
    private let port = Expression<Int>("port")
    private let username = Expression<String>("username")
    private let password = Expression<String>("password")
    private let database = Expression<String?>("database")
    private let createdAt = Expression<String>("created_at")
    private let updatedAt = Expression<String>("updated_at")

    // Query history columns
    private let historyId = Expression<String>("id")
    private let connectionId = Expression<String?>("connection_id")
    private let sqlText = Expression<String>("sql")
    private let executedAt = Expression<String>("executed_at")

    // LLM Provider columns
    private let providerId = Expression<String>("id")
    private let providerName = Expression<String>("name")
    private let providerBaseUrl = Expression<String>("base_url")
    private let providerApiKey = Expression<String>("api_key")
    private let providerModel = Expression<String>("model")
    private let providerType = Expression<String>("provider_type")
    private let providerCreatedAt = Expression<String>("created_at")
    private let providerUpdatedAt = Expression<String>("updated_at")

    // Settings columns
    private let settingKey = Expression<String>("key")
    private let settingValue = Expression<String>("value")

    private let dateFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        return formatter
    }()

    private init() {
        setupDatabase()
    }

    private func setupDatabase() {
        do {
            let path = getDatabasePath()
            db = try SQLiteConnection(path)

            try db?.run(connectionsTable.create(ifNotExists: true) { t in
                t.column(id, primaryKey: true)
                t.column(name)
                t.column(host)
                t.column(port)
                t.column(username)
                t.column(password)
                t.column(database)
                t.column(createdAt)
                t.column(updatedAt)
            })

            try db?.run(queryHistoryTable.create(ifNotExists: true) { t in
                t.column(historyId, primaryKey: true)
                t.column(connectionId)
                t.column(sqlText)
                t.column(executedAt)
            })

            try db?.run(llmProvidersTable.create(ifNotExists: true) { t in
                t.column(providerId, primaryKey: true)
                t.column(providerName)
                t.column(providerBaseUrl)
                t.column(providerApiKey)
                t.column(providerModel)
                t.column(providerType)
                t.column(providerCreatedAt)
                t.column(providerUpdatedAt)
            })

            try db?.run(settingsTable.create(ifNotExists: true) { t in
                t.column(settingKey, primaryKey: true)
                t.column(settingValue)
            })
        } catch {
            print("Database setup error: \(error)")
        }
    }

    private func getDatabasePath() -> String {
        let fileManager = FileManager.default
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let appFolder = appSupport.appendingPathComponent("SQLServerKit", isDirectory: true)

        if !fileManager.fileExists(atPath: appFolder.path) {
            try? fileManager.createDirectory(at: appFolder, withIntermediateDirectories: true)
        }

        return appFolder.appendingPathComponent("storage.sqlite").path
    }

    // MARK: - Connection Operations

    func saveConnection(_ connection: Connection) throws {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        let existingConnection = connectionsTable.filter(id == connection.id)

        if try db.pluck(existingConnection) != nil {
            try db.run(existingConnection.update(
                name <- connection.name,
                host <- connection.host,
                port <- connection.port,
                username <- connection.username,
                password <- connection.password,
                database <- connection.database,
                updatedAt <- dateFormatter.string(from: Date())
            ))
        } else {
            try db.run(connectionsTable.insert(
                id <- connection.id,
                name <- connection.name,
                host <- connection.host,
                port <- connection.port,
                username <- connection.username,
                password <- connection.password,
                database <- connection.database,
                createdAt <- dateFormatter.string(from: connection.createdAt),
                updatedAt <- dateFormatter.string(from: Date())
            ))
        }
    }

    func getConnections() throws -> [Connection] {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        var connections: [Connection] = []

        for row in try db.prepare(connectionsTable.order(updatedAt.desc)) {
            let connection = Connection(
                id: row[id],
                name: row[name],
                host: row[host],
                port: row[port],
                username: row[username],
                password: row[password],
                database: row[database],
                createdAt: dateFormatter.date(from: row[createdAt]) ?? Date(),
                updatedAt: dateFormatter.date(from: row[updatedAt]) ?? Date()
            )
            connections.append(connection)
        }

        return connections
    }

    func deleteConnection(_ connectionId: String) throws {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        let connection = connectionsTable.filter(id == connectionId)
        try db.run(connection.delete())

        // Delete related query history
        let history = queryHistoryTable.filter(self.connectionId == connectionId)
        try db.run(history.delete())
    }

    // MARK: - Query History Operations

    func saveQueryHistory(connectionId connId: String?, sql: String) throws {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        try db.run(queryHistoryTable.insert(
            historyId <- UUID().uuidString,
            connectionId <- connId,
            sqlText <- sql,
            executedAt <- dateFormatter.string(from: Date())
        ))
    }

    func getQueryHistory(limit: Int = 100) throws -> [(id: String, connectionId: String?, sql: String, executedAt: Date)] {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        var history: [(id: String, connectionId: String?, sql: String, executedAt: Date)] = []

        let query = queryHistoryTable.order(executedAt.desc).limit(limit)
        for row in try db.prepare(query) {
            let executedAtDate = dateFormatter.date(from: row[executedAt]) ?? Date()
            history.append((
                id: row[historyId],
                connectionId: row[connectionId],
                sql: row[sqlText],
                executedAt: executedAtDate
            ))
        }

        return history
    }

    // MARK: - LLM Provider Operations

    func saveLLMProvider(_ provider: LLMProvider) throws {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        let existingProvider = llmProvidersTable.filter(providerId == provider.id)

        if try db.pluck(existingProvider) != nil {
            try db.run(existingProvider.update(
                providerName <- provider.name,
                providerBaseUrl <- provider.baseUrl,
                providerApiKey <- provider.apiKey,
                providerModel <- provider.model,
                providerType <- provider.providerType.rawValue,
                providerUpdatedAt <- dateFormatter.string(from: Date())
            ))
        } else {
            try db.run(llmProvidersTable.insert(
                providerId <- provider.id,
                providerName <- provider.name,
                providerBaseUrl <- provider.baseUrl,
                providerApiKey <- provider.apiKey,
                providerModel <- provider.model,
                providerType <- provider.providerType.rawValue,
                providerCreatedAt <- dateFormatter.string(from: provider.createdAt),
                providerUpdatedAt <- dateFormatter.string(from: Date())
            ))
        }
    }

    func getLLMProviders() throws -> [LLMProvider] {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        var providers: [LLMProvider] = []

        for row in try db.prepare(llmProvidersTable.order(providerUpdatedAt.desc)) {
            let provider = LLMProvider(
                id: row[providerId],
                name: row[providerName],
                baseUrl: row[providerBaseUrl],
                apiKey: row[providerApiKey],
                model: row[providerModel],
                providerType: LLMProvider.ProviderType(rawValue: row[providerType]) ?? .custom,
                createdAt: dateFormatter.date(from: row[providerCreatedAt]) ?? Date(),
                updatedAt: dateFormatter.date(from: row[providerUpdatedAt]) ?? Date()
            )
            providers.append(provider)
        }

        return providers
    }

    func deleteLLMProvider(_ id: String) throws {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        let provider = llmProvidersTable.filter(providerId == id)
        try db.run(provider.delete())
    }

    // MARK: - Default LLM Provider

    func setDefaultLLMProvider(_ providerId: String) throws {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        let existing = settingsTable.filter(settingKey == "default_llm_provider")
        if try db.pluck(existing) != nil {
            try db.run(existing.update(settingValue <- providerId))
        } else {
            try db.run(settingsTable.insert(
                settingKey <- "default_llm_provider",
                settingValue <- providerId
            ))
        }
    }

    func getDefaultLLMProvider() throws -> String? {
        guard let db = db else { throw StorageError.databaseNotInitialized }

        let query = settingsTable.filter(settingKey == "default_llm_provider")
        if let row = try db.pluck(query) {
            return row[settingValue]
        }
        return nil
    }
}

enum StorageError: LocalizedError {
    case databaseNotInitialized

    var errorDescription: String? {
        switch self {
        case .databaseNotInitialized:
            return "数据库未初始化"
        }
    }
}
