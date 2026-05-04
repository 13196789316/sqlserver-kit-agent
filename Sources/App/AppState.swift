import SwiftUI
import Combine

class AppState: ObservableObject {
    // Connections
    @Published var connections: [Connection] = []
    @Published var selectedConnection: Connection?

    // UI State
    @Published var showingNewConnection = false
    @Published var showingConnectionEditor = false
    @Published var editingConnection: Connection?

    // Database Explorer
    @Published var databases: [String] = []
    @Published var selectedDatabase: String?
    @Published var isLoadingDatabases = false
    @Published var isLoadingTables = false

    // Database Objects (grouped)
    @Published var databaseObjects: DatabaseObjects?
    @Published var expandedGroups: [String: Bool] = [:]

    // Connection Groups (each connection has its own group of tabs)
    @Published var connectionGroups: [ConnectionGroup] = []
    @Published var selectedConnectionGroupId: UUID?

    // Current active connection group (computed)
    var activeConnectionGroup: ConnectionGroup? {
        get {
            guard let id = selectedConnectionGroupId else { return nil }
            return connectionGroups.first { $0.id == id }
        }
        set {
            if let newValue = newValue, let index = connectionGroups.firstIndex(where: { $0.id == newValue.id }) {
                connectionGroups[index] = newValue
            }
        }
    }

    // DDL Editor
    @Published var showingDDLEditor = false
    @Published var currentDDLEditorObject: DatabaseObject?
    @Published var currentDDL: String = ""

    // Query
    @Published var queryHistory: [(id: String, connectionId: String?, sql: String, executedAt: Date)] = []

    // LLM Provider
    @Published var llmProviders: [LLMProvider] = []
    @Published var selectedLLMProvider: LLMProvider?

    // Settings
    @Published var showingSettings = false

    // Connection notifications
    @Published var connectionMessage: String?
    @Published var connectionMessageType: ConnectionMessageType = .info
    @Published var showConnectionMessage = false

    enum ConnectionMessageType {
        case success
        case error
        case info
    }

    private let storage = StorageService.shared

    init() {
        loadConnections()
        loadQueryHistory()
        loadLLMProviders()
    }

    // MARK: - LLM Providers

    func loadLLMProviders() {
        Task {
            do {
                llmProviders = try await storage.getLLMProviders()

                if let defaultId = try await storage.getDefaultLLMProvider(),
                   let defaultProvider = llmProviders.first(where: { $0.id == defaultId }) {
                    selectedLLMProvider = defaultProvider
                    await LLMService.shared.setProvider(defaultProvider)
                } else if let first = llmProviders.first {
                    selectedLLMProvider = first
                    await LLMService.shared.setProvider(first)
                }
            } catch {
                print("Failed to load LLM providers: \(error)")
            }
        }
    }

    // MARK: - Connections

    func loadConnections() {
        Task {
            do {
                connections = try await storage.getConnections()
            } catch {
                print("Failed to load connections: \(error)")
            }
        }
    }

    func loadQueryHistory() {
        Task {
            do {
                queryHistory = try await storage.getQueryHistory()
            } catch {
                print("Failed to load query history: \(error)")
            }
        }
    }

    func saveConnection(_ connection: Connection) {
        Task {
            do {
                try await storage.saveConnection(connection)
                loadConnections()
            } catch {
                print("Failed to save connection: \(error)")
            }
        }
    }

    func deleteConnection(_ connection: Connection) {
        Task {
            do {
                try await storage.deleteConnection(connection.id)
                loadConnections()

                // 移除该连接的分组
                connectionGroups.removeAll { $0.connection.id == connection.id }

                if selectedConnection?.id == connection.id {
                    if let lastGroup = connectionGroups.last {
                        selectedConnectionGroupId = lastGroup.id
                        selectedConnection = lastGroup.connection
                    } else {
                        selectedConnectionGroupId = nil
                        selectedConnection = nil
                        selectedDatabase = nil
                        databases = []
                        databaseObjects = nil
                    }
                }
            } catch {
                print("Failed to delete connection: \(error)")
            }
        }
    }

    func connect(_ connection: Connection) {
        // 检查是否已存在该连接的分组
        if let existingGroup = connectionGroups.first(where: { $0.connection.id == connection.id }) {
            selectedConnectionGroupId = existingGroup.id
            selectedConnection = connection
            loadDatabases(for: connection)
            return
        }

        // 创建新的连接分组
        let newGroup = ConnectionGroup(
            id: UUID(),
            connection: connection,
            selectedTab: 0,
            dataTabs: [],
            selectedDataTabId: nil,
            currentSQL: "",
            queryResult: nil,
            queryError: nil
        )

        connectionGroups.append(newGroup)
        selectedConnectionGroupId = newGroup.id
        selectedConnection = connection
        loadDatabases(for: connection)
    }

    func disconnect() {
        guard let groupId = selectedConnectionGroupId else { return }

        // 清除该分组的数据
        if let index = connectionGroups.firstIndex(where: { $0.id == groupId }) {
            connectionGroups[index].selectedDataTabId = nil
            connectionGroups[index].dataTabs = []
            connectionGroups[index].queryResult = nil
            connectionGroups[index].queryError = nil
            connectionGroups[index].currentSQL = ""
        }

        selectedConnectionGroupId = nil
        selectedConnection = nil
        selectedDatabase = nil
        databases = []
        databaseObjects = nil

        showConnectionNotification("已断开连接", type: .info)
    }

    func closeConnectionGroup(_ groupId: UUID) {
        connectionGroups.removeAll { $0.id == groupId }

        if selectedConnectionGroupId == groupId {
            selectedConnectionGroupId = connectionGroups.last?.id
            if let newGroupId = selectedConnectionGroupId {
                selectedConnection = connectionGroups.first { $0.id == newGroupId }?.connection
            } else {
                selectedConnection = nil
            }
        }
    }

    func loadDatabases(for connection: Connection) {
        isLoadingDatabases = true
        Task {
            do {
                databases = try await DatabaseService.shared.listDatabases(connection)
                isLoadingDatabases = false
                await MainActor.run {
                    showConnectionNotification("连接成功，已加载 \(self.databases.count) 个数据库", type: .success)
                }
            } catch {
                databases = []
                isLoadingDatabases = false
                await MainActor.run {
                    showConnectionNotification("加载数据库失败: \(error.localizedDescription)", type: .error)
                }
                print("Failed to load databases: \(error)")
            }
        }
    }

    func showConnectionNotification(_ message: String, type: ConnectionMessageType) {
        connectionMessage = message
        connectionMessageType = type
        showConnectionMessage = true

        // 3秒后自动隐藏
        Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            await MainActor.run {
                self.showConnectionMessage = false
            }
        }
    }

    func selectDatabase(_ databaseName: String) {
        guard var connection = selectedConnection else { return }
        connection.database = databaseName
        selectedConnection = connection
        selectedDatabase = databaseName
        loadDatabaseObjects(for: connection)
    }

    func loadDatabaseObjects(for connection: Connection) {
        isLoadingTables = true
        Task {
            do {
                databaseObjects = try await DatabaseService.shared.listDatabaseObjects(connection)
                // 默认展开表分组
                expandedGroups = ["tables": true]
                isLoadingTables = false
            } catch {
                databaseObjects = nil
                isLoadingTables = false
                print("Failed to load database objects: \(error)")
            }
        }
    }

    func toggleGroup(_ group: String) {
        expandedGroups[group] = !(expandedGroups[group] ?? false)
    }

    // MARK: - DDL Editor

    func showDDLEditor(_ object: DatabaseObject) {
        currentDDLEditorObject = object
        currentDDL = ""
        showingDDLEditor = true

        guard let connection = selectedConnection else { return }

        Task {
            do {
                let ddl = try await DatabaseService.shared.getDDL(connection, objectType: object.type.rawValue, objectName: object.name, schemaName: object.schema ?? "dbo")
                await MainActor.run {
                    self.currentDDL = ddl
                }
            } catch {
                await MainActor.run {
                    self.currentDDL = "-- 错误: \(error.localizedDescription)"
                }
            }
        }
    }

    // MARK: - Data Tabs (Connection Group based)

    var dataTabs: [DataTab] {
        get {
            guard let groupId = selectedConnectionGroupId,
                  let group = connectionGroups.first(where: { $0.id == groupId }) else {
                return []
            }
            return group.dataTabs
        }
    }

    var selectedDataTabId: UUID? {
        get {
            guard let groupId = selectedConnectionGroupId,
                  let group = connectionGroups.first(where: { $0.id == groupId }) else {
                return nil
            }
            return group.selectedDataTabId
        }
        set {
            guard let groupId = selectedConnectionGroupId,
                  let index = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
                return
            }
            connectionGroups[index].selectedDataTabId = newValue
        }
    }

    func openObjectInTab(_ object: DatabaseObject) {
        guard let groupId = selectedConnectionGroupId,
              let groupIndex = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
            return
        }

        // 检查是否已存在
        if let existingTab = connectionGroups[groupIndex].dataTabs.first(where: { $0.object.id == object.id }) {
            connectionGroups[groupIndex].selectedDataTabId = existingTab.id
            return
        }

        let newTab = DataTab(
            id: UUID(),
            object: object,
            result: nil,
            isLoading: true,
            error: nil,
            filterFields: "",
            sortField: "",
            sortAscending: true
        )

        connectionGroups[groupIndex].dataTabs.append(newTab)
        connectionGroups[groupIndex].selectedDataTabId = newTab.id

        loadDataForTab(newTab)
    }

    func loadDataForTab(_ tab: DataTab) {
        guard let connection = selectedConnection,
              let groupId = selectedConnectionGroupId,
              let groupIndex = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
            return
        }

        Task {
            do {
                var sql = tab.object.type == .table || tab.object.type == .view
                    ? "SELECT TOP 500 * FROM [\(tab.object.schema ?? "dbo")].[\(tab.object.name)] WITH (NOLOCK)"
                    : "SELECT TOP 500 * FROM [\(tab.object.schema ?? "dbo")].[\(tab.object.name)]"

                // 添加筛选
                if !tab.filterFields.isEmpty {
                    let firstField = tab.filterFields.components(separatedBy: ",").first ?? ""
                    if !firstField.isEmpty {
                        sql += " WHERE [\(firstField)] LIKE '%'"
                    }
                }

                // 添加排序
                if !tab.sortField.isEmpty {
                    sql += " ORDER BY [\(tab.sortField)] \(tab.sortAscending ? "ASC" : "DESC")"
                }

                let result = try await DatabaseService.shared.executeQuery(connection, sql: sql)

                await MainActor.run {
                    if let index = self.connectionGroups[groupIndex].dataTabs.firstIndex(where: { $0.id == tab.id }) {
                        self.connectionGroups[groupIndex].dataTabs[index].result = result
                        self.connectionGroups[groupIndex].dataTabs[index].isLoading = false
                    }
                }
            } catch {
                await MainActor.run {
                    if let index = self.connectionGroups[groupIndex].dataTabs.firstIndex(where: { $0.id == tab.id }) {
                        self.connectionGroups[groupIndex].dataTabs[index].error = error.localizedDescription
                        self.connectionGroups[groupIndex].dataTabs[index].isLoading = false
                    }
                }
            }
        }
    }

    func closeDataTab(_ tabId: UUID) {
        guard let groupId = selectedConnectionGroupId,
              let groupIndex = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
            return
        }

        connectionGroups[groupIndex].dataTabs.removeAll { $0.id == tabId }
        if connectionGroups[groupIndex].selectedDataTabId == tabId {
            connectionGroups[groupIndex].selectedDataTabId = connectionGroups[groupIndex].dataTabs.last?.id
        }
    }

    func updateDataTabFilter(_ tabId: UUID, filterFields: String) {
        guard let groupId = selectedConnectionGroupId,
              let groupIndex = connectionGroups.firstIndex(where: { $0.id == groupId }),
              let tabIndex = connectionGroups[groupIndex].dataTabs.firstIndex(where: { $0.id == tabId }) else {
            return
        }

        connectionGroups[groupIndex].dataTabs[tabIndex].filterFields = filterFields
        loadDataForTab(connectionGroups[groupIndex].dataTabs[tabIndex])
    }

    func updateDataTabSort(_ tabId: UUID, sortField: String, ascending: Bool) {
        guard let groupId = selectedConnectionGroupId,
              let groupIndex = connectionGroups.firstIndex(where: { $0.id == groupId }),
              let tabIndex = connectionGroups[groupIndex].dataTabs.firstIndex(where: { $0.id == tabId }) else {
            return
        }

        connectionGroups[groupIndex].dataTabs[tabIndex].sortField = sortField
        connectionGroups[groupIndex].dataTabs[tabIndex].sortAscending = ascending
        loadDataForTab(connectionGroups[groupIndex].dataTabs[tabIndex])
    }

    // MARK: - Query (Connection Group based)

    var currentSQL: String {
        get {
            guard let groupId = selectedConnectionGroupId,
                  let group = connectionGroups.first(where: { $0.id == groupId }) else {
                return ""
            }
            return group.currentSQL
        }
        set {
            guard let groupId = selectedConnectionGroupId,
                  let index = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
                return
            }
            connectionGroups[index].currentSQL = newValue
        }
    }

    var queryResult: QueryResult? {
        get {
            guard let groupId = selectedConnectionGroupId,
                  let group = connectionGroups.first(where: { $0.id == groupId }) else {
                return nil
            }
            return group.queryResult
        }
    }

    var queryError: String? {
        get {
            guard let groupId = selectedConnectionGroupId,
                  let group = connectionGroups.first(where: { $0.id == groupId }) else {
                return nil
            }
            return group.queryError
        }
    }

    var isExecutingQuery: Bool = false

    func executeQuery() {
        guard let connection = selectedConnection,
              !currentSQL.isEmpty,
              let groupId = selectedConnectionGroupId,
              let groupIndex = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
            return
        }

        isExecutingQuery = true
        connectionGroups[groupIndex].queryError = nil
        connectionGroups[groupIndex].queryResult = nil

        Task {
            do {
                let result = try await DatabaseService.shared.executeQuery(connection, sql: currentSQL)
                await MainActor.run {
                    self.connectionGroups[groupIndex].queryResult = result
                    self.connectionGroups[groupIndex].queryError = nil
                    self.loadQueryHistory()
                }
            } catch {
                await MainActor.run {
                    self.connectionGroups[groupIndex].queryError = error.localizedDescription
                    self.connectionGroups[groupIndex].queryResult = nil
                }
            }
            isExecutingQuery = false
        }
    }

    // MARK: - Tab selection for connection group

    func selectTab(_ tabIndex: Int) {
        guard let groupId = selectedConnectionGroupId,
              let index = connectionGroups.firstIndex(where: { $0.id == groupId }) else {
            return
        }
        connectionGroups[index].selectedTab = tabIndex
    }

    var selectedTab: Int {
        get {
            guard let groupId = selectedConnectionGroupId,
                  let group = connectionGroups.first(where: { $0.id == groupId }) else {
                return 0
            }
            return group.selectedTab
        }
    }
}

// MARK: - Data Tab Model

struct DataTab: Identifiable {
    let id: UUID
    let object: DatabaseObject
    var result: QueryResult?
    var isLoading: Bool
    var error: String?
    var filterFields: String  // 逗号分隔的字段名
    var sortField: String
    var sortAscending: Bool

    var title: String {
        object.name
    }
}

// MARK: - Connection Group Model

struct ConnectionGroup: Identifiable {
    let id: UUID
    var connection: Connection
    var selectedTab: Int = 0  // 0=Query, 1=AI, 2=Performance
    var dataTabs: [DataTab] = []
    var selectedDataTabId: UUID?
    var currentSQL: String = ""
    var queryResult: QueryResult?
    var queryError: String?

    var title: String {
        if let db = connection.database {
            return "\(connection.name)/\(db)"
        }
        return connection.name
    }
}
